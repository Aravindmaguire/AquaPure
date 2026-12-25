import { createHash } from "node:crypto";
import { getMessaging } from "firebase-admin/messaging";
import { FieldValue } from "firebase-admin/firestore";
import { CheckoutError } from "./payments.js";

const hash = (value) => createHash("sha256").update(value).digest("hex");
const validId = (value) =>
  typeof value === "string" && /^[A-Za-z0-9_-]{1,128}$/.test(value);
const reject = () => {
  throw new CheckoutError(403, "forbidden");
};
const devices = (db, uid) =>
  db.collection("pushUsers").doc(uid).collection("devices");

async function device({ db }, uid, { action, session, token }) {
  if (typeof session !== "string" || !/^[a-f0-9]{64}$/.test(session)) reject();
  const list = devices(db, uid),
    ref = list.doc(hash(session));
  if (action === "remove") {
    await ref.delete();
    return { ok: true };
  }
  if (typeof token !== "string" || !/^[A-Za-z0-9_:-]{40,4096}$/.test(token))
    reject();
  await db.runTransaction(async (tx) => {
    if (!(await tx.get(db.doc("users/" + uid))).exists) reject();
    const existing = await tx.get(list.orderBy("updated", "desc").limit(10));
    let kept = 0;
    for (const d of existing.docs) {
      if (d.id === ref.id) continue;
      if (d.get("token") === token || ++kept >= 8) tx.delete(d.ref);
    }
    tx.set(ref, { session, token, updated: FieldValue.serverTimestamp() });
  });
  return { ok: true };
}

const messages = {
  orders: {
    confirmed: "Order confirmed",
    processing: "Your order is being processed",
    dispatched: "Your order has been dispatched",
    delivered: "Order delivered",
  },
  bookings: {
    scheduled: "Service appointment scheduled",
    technicianAssigned: "Service technician assigned",
    completed: "Service completed",
  },
  dealer: {
    approved: "Dealer application approved",
    rejected: "Dealer application rejected",
  },
};

export const confirm = (deps, uid, id) =>
  push(deps, uid, { action: "placed", id });

export async function push(deps, actor, input) {
  const { db } = deps;
  if (!validId(actor)) reject();
  const { action, path, id } = input;
  if (action === "register" || action === "remove")
    return device(deps, actor, input);
  let ref, uid, kind;
  if (action === "placed" && validId(id)) {
    uid = actor;
    kind = "placed";
    ref = db.doc("users/" + uid + "/orders/" + id);
  } else {
    const parts = typeof path === "string" ? path.split("/") : [];
    if (parts[0] !== "users" || !parts.every(validId)) reject();
    uid = parts[1];
    if (action === "decision" && parts.length === 2) kind = "dealer";
    else if (
      action === "status" &&
      parts.length === 4 &&
      ["orders", "bookings"].includes(parts[2])
    )
      kind = parts[2];
    else reject();
    ref = db.doc(path);
  }
  // Only committed transitions produce messages. Reserve once across retries.
  const job = await db.runTransaction(async (tx) => {
    if (
      kind !== "placed" &&
      (await tx.get(db.doc("admins/" + actor))).get("active") !== true
    )
      reject();
    const row = (await tx.get(ref)).data();
    if (!row || (kind !== "dealer" && row.userId !== uid)) reject();
    const status = kind === "dealer" ? row.dealerStatus : row.status;
    if (kind === "placed" && status !== "requested") return;
    const body =
      kind === "placed" ? "We received your order" : messages[kind][status];
    if (typeof body !== "string") reject();
    const event = db
      .collection("pushEvents")
      .doc(hash(JSON.stringify([ref.path, kind, status])));
    if ((await tx.get(event)).exists) return;
    tx.create(event, { createdAt: FieldValue.serverTimestamp() });
    return { body, event };
  });
  if (!job) return { ok: true };
  const list = await devices(db, uid).limit(8).get();
  const results = await Promise.allSettled(
    list.docs.map(async (d) => {
      const { token, session } = d.data();
      try {
        await (deps.messaging ?? getMessaging(deps.app)).send({
          token,
          android: { priority: "high", ttl: 3600000 },
          data: { session, body: job.body, event: job.event.id },
        });
      } catch (e) {
        if (
          [
            "messaging/registration-token-not-registered",
            "messaging/invalid-registration-token",
          ].includes(e.code)
        ) {
          await d.ref.delete({ lastUpdateTime: d.updateTime });
          return;
        }
        throw e;
      }
    }),
  );
  if (results.some((r) => r.status === "rejected")) {
    if (results.every((r) => r.status === "rejected")) await job.event.delete();
    throw new CheckoutError(503, "dispatch_failed");
  }
  return { ok: true };
}
