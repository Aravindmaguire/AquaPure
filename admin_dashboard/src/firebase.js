import { initializeApp } from "firebase/app";
import {
  initializeAuth,
  browserSessionPersistence,
  connectAuthEmulator,
} from "firebase/auth";
import {
  getFirestore,
  connectFirestoreEmulator,
  collection,
  collectionGroup,
  doc,
  onSnapshot,
  updateDoc,
  runTransaction,
} from "firebase/firestore";
import { productPatch, nextStage } from "./domain";

const env = import.meta.env;
const local =
  env.DEV &&
  env.VITE_LOCAL_TEST === "true" &&
  location.hostname === "127.0.0.1";
const config = local
  ? { apiKey: "demo-only", projectId: "demo-aquapure", appId: "demo-only" }
  : {
      apiKey: env.VITE_FIREBASE_API_KEY,
      projectId: env.VITE_FIREBASE_PROJECT_ID,
      appId: env.VITE_FIREBASE_APP_ID,
      authDomain: env.VITE_FIREBASE_AUTH_DOMAIN,
      messagingSenderId: env.VITE_FIREBASE_MESSAGING_SENDER_ID,
    };
export const configured =
  local ||
  Boolean(
    config.projectId === "aquapure-3c9ed" &&
    config.apiKey &&
    config.authDomain &&
    config.appId?.includes(":web:"),
  );
const app = configured ? initializeApp(config) : null;
export const auth =
  app && initializeAuth(app, { persistence: browserSessionPersistence });
const db = app && getFirestore(app);
if (local) {
  connectAuthEmulator(auth, "http://127.0.0.1:9099", { disableWarnings: true });
  connectFirestoreEmulator(db, "127.0.0.1", 8181);
}
export function watchAccess(uid, success, error) {
  const timer = setTimeout(error, 15000);
  const unsubscribe = onSnapshot(
    doc(db, "admins", uid),
    { includeMetadataChanges: true },
    (s) => {
      if (!s.metadata.fromCache && !s.metadata.hasPendingWrites) {
        clearTimeout(timer);
        success(s.data()?.active === true);
      }
    },
    error,
  );
  return () => {
    clearTimeout(timer);
    unsubscribe();
  };
}
export function listen(type, success, error) {
  const source =
    type === "orders" || type === "bookings"
      ? collectionGroup(db, type)
      : collection(db, type === "products" ? "dealerProducts" : "users");
  return onSnapshot(
    source,
    { includeMetadataChanges: true },
    (s) => {
      if (s.metadata.fromCache || s.metadata.hasPendingWrites) return;
      const rows = s.docs.map((d) => ({
        ...d.data(),
        id: d.id,
        path: d.ref.path,
        created: d.data().createdAt?.toMillis() || 0,
      }));
      rows.sort((a, b) =>
        type === "products" ? a.position - b.position : b.created - a.created,
      );
      success(rows);
    },
    error,
  );
}
async function notify(action, path) {
  if (local || !auth.currentUser) return;
  try {
    const token = await auth.currentUser.getIdToken();
    const response = await fetch("/api/push", {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Authorization: "Bearer " + token,
      },
      body: JSON.stringify({ action, path }),
    });
    if (
      !response.ok ||
      !response.headers.get("content-type")?.includes("application/json")
    )
      throw Error();
  } catch {
    console.warn("Update saved. Push dispatch unavailable.");
  }
}
export async function advance(type, row) {
  const status = nextStage(type, row.status);
  if (!status) throw Error("No further step is available.");
  await updateDoc(doc(db, row.path), { status });
  void notify("status", row.path);
}
export async function review(row, accept) {
  await updateDoc(doc(db, "users", row.id), {
    role: accept ? "dealer" : "customer",
    dealerStatus: accept ? "approved" : "rejected",
  });
  void notify("decision", "users/" + row.id);
}
export function editProduct(row, fields) {
  const patch = productPatch(fields);
  const retail = doc(db, "products", row.id),
    wholesale = doc(db, "dealerProducts", row.id);
  return runTransaction(db, async (tx) => {
    const [a, b] = await Promise.all([tx.get(retail), tx.get(wholesale)]);
    if (
      !a.exists() ||
      !b.exists() ||
      Object.keys(patch.wholesale).some((k) => b.data()[k] !== row[k]) ||
      Object.keys(patch.retail).some((k) => a.data()[k] !== row[k])
    )
      throw Error(
        "Catalog changed or copies disagree. Close and reopen the product before trying again.",
      );
    tx.update(retail, patch.retail);
    tx.update(wholesale, patch.wholesale);
  });
}
