import {
  initializeTestEnvironment,
  assertSucceeds as ok,
  assertFails as denied,
} from "@firebase/rules-unit-testing";
import {
  doc,
  getDoc,
  getDocs,
  setDoc,
  collection,
  collectionGroup,
  updateDoc,
  deleteDoc,
  writeBatch,
  setLogLevel,
} from "firebase/firestore";
import assert from "node:assert/strict";
assert.equal(process.env.FIRESTORE_EMULATOR_HOST, "127.0.0.1:8181");
setLogLevel("silent");
const env = await initializeTestEnvironment({
  projectId: "demo-aquapure",
  firestore: { host: "127.0.0.1", port: 8181 },
});
try {
  const staff = env.authenticatedContext("operator").firestore();
  const customer = env.authenticatedContext("bob").firestore();
  const guest = env.unauthenticatedContext().firestore();
  const pending = {
    name: "Test Dealer",
    email: "pending@example.com",
    phone: "9876543210",
    role: "customer",
    dealerStatus: "pending",
    city: "Chennai",
    address: "Demo Street",
    businessName: "Water Systems",
    gstNumber: "",
    isSimulated: false,
  };
  const approve = { role: "dealer", dealerStatus: "approved" };
  const grant = (active) =>
    env.withSecurityRulesDisabled((ctx) =>
      setDoc(doc(ctx.firestore(), "admins/operator"), { active }),
    );
  await grant(true);
  await env.withSecurityRulesDisabled(async (ctx) => {
    for (const id of ["applicant", "second", "operator"])
      await setDoc(doc(ctx.firestore(), "users/" + id), { ...pending, id });
  });
  for (const db of [guest, customer, staff]) {
    await denied(setDoc(doc(db, "admins/bob"), { active: true }));
    await denied(deleteDoc(doc(db, "admins/operator")));
  }
  await denied(updateDoc(doc(staff, "admins/operator"), { active: false }));
  for (const db of [guest, customer]) {
    await denied(getDocs(collection(db, "users")));
    await denied(getDocs(collectionGroup(db, "orders")));
    await denied(getDocs(collectionGroup(db, "bookings")));
    await denied(updateDoc(doc(db, "users/applicant"), approve));
    await denied(
      updateDoc(doc(db, "users/alice/orders/first"), { status: "confirmed" }),
    );
    await denied(
      updateDoc(doc(db, "users/alice/bookings/visit"), { status: "scheduled" }),
    );
  }
  await ok(getDocs(collection(staff, "users")));
  await ok(getDocs(collectionGroup(staff, "orders")));
  await ok(getDocs(collectionGroup(staff, "bookings")));
  await ok(getDocs(collection(staff, "dealerProducts")));
  await denied(updateDoc(doc(staff, "users/operator"), approve));
  const applicant = doc(staff, "users/applicant");
  await denied(updateDoc(applicant, { ...approve, role: "admin" }));
  await denied(
    updateDoc(applicant, { ...approve, email: "changed@example.com" }),
  );
  await ok(updateDoc(applicant, approve));
  await denied(
    updateDoc(applicant, { dealerStatus: "rejected", role: "customer" }),
  );
  await ok(updateDoc(doc(staff, "users/second"), { dealerStatus: "rejected" }));
  await ok(
    getDocs(
      collection(
        env.authenticatedContext("applicant").firestore(),
        "dealerProducts",
      ),
    ),
  );
  for (const [path, states] of [
    [
      "users/alice/orders/first",
      ["confirmed", "processing", "dispatched", "delivered"],
    ],
    [
      "users/alice/bookings/visit",
      ["scheduled", "technicianAssigned", "completed"],
    ],
  ]) {
    const ref = doc(staff, path);
    await denied(updateDoc(ref, { status: states.at(-1) }));
    await denied(updateDoc(ref, { status: states[0], userId: "operator" }));
    await denied(deleteDoc(ref));
    for (const status of states) await ok(updateDoc(ref, { status }));
    await denied(updateDoc(ref, { status: "requested" }));
  }
  const pair = (db, retail, dealer) => {
    const b = writeBatch(db);
    b.update(doc(db, "products/AQ-PUR-001"), retail);
    b.update(doc(db, "dealerProducts/AQ-PUR-001"), dealer);
    return b.commit();
  };
  const stock = { stockQuantity: 44 };
  await denied(pair(customer, stock, stock));
  await denied(updateDoc(doc(staff, "products/AQ-PUR-001"), stock));
  await denied(pair(staff, stock, { stockQuantity: 43 }));
  await denied(pair(staff, { ...stock, wholesalePriceInr: 9000 }, stock));
  await denied(pair(staff, stock, { ...stock, wholesalePriceInr: 9999999 }));
  await denied(pair(staff, { stockQuantity: -1 }, { stockQuantity: -1 }));
  await denied(pair(staff, { sku: "bad" }, { sku: "bad" }));
  await ok(pair(staff, stock, { ...stock, wholesalePriceInr: 12000 }));
  assert.equal(
    (await getDoc(doc(staff, "products/AQ-PUR-001"))).data().stockQuantity,
    44,
  );
  await grant(false);
  await denied(getDocs(collectionGroup(staff, "orders")));
  await denied(pair(staff, stock, stock));
  console.log(
    "Admin rules passed: access, revocation, dealer decisions, status transitions and atomic catalog changes.",
  );
} finally {
  await env.cleanup();
}
