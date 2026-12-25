import assert from "node:assert/strict";
import { initializeApp, deleteApp } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";
import { push } from "../server/push.js";
import handler from "../api/push.js";
assert.equal(process.env.FIRESTORE_EMULATOR_HOST, "127.0.0.1:8181");
const app = initializeApp({ projectId: "demo-aquapure" });
const db = getFirestore(app),
  sent = [];
const call = (uid, input) =>
  push(
    {
      db,
      messaging: {
        async send(m) {
          sent.push(m);
        },
      },
    },
    uid,
    input,
  );
try {
  await handler(
    { method: "POST", headers: {} },
    {
      setHeader() {},
      status(code) {
        assert.equal(code, 401);
        return this;
      },
      json() {},
    },
  );
  const uid = "pushCustomer",
    path = "users/" + uid,
    order = path + "/orders/abc",
    booking = path + "/bookings/demo";
  const register = {
    action: "register",
    token: "x".repeat(90),
    session: "a".repeat(64),
  };
  for (const id of [uid, "pushOther"]) {
    await db.doc("users/" + id).set({ dealerStatus: "pending" });
    await call(id, { ...register, token: id.repeat(10) });
  }
  await call(uid, register);
  await db.doc(order).set({ userId: uid, status: "requested" });
  const placed = { action: "placed", id: "abc", uid, body: "injected" };
  await assert.rejects(call("pushOther", placed), /forbidden/);
  await Promise.all([call(uid, placed), call(uid, placed)]);
  assert.equal(sent.length, 1);
  assert.equal(sent[0].token, register.token);
  assert.equal(sent[0].data.body, "We received your order");
  assert.equal(sent[0].notification, undefined);
  await db.doc("admins/pushAdmin").set({ active: true });
  const status = { action: "status", path: order };
  await db.doc(order).update({ status: "confirmed" });
  await assert.rejects(call(uid, status), /forbidden/);
  await call("pushAdmin", status);
  await db.doc(booking).set({ userId: uid, status: "technicianAssigned" });
  await call("pushAdmin", { ...status, path: booking });
  for (const dealerStatus of ["approved", "rejected"]) {
    await db.doc(path).update({ dealerStatus });
    await call("pushAdmin", { action: "decision", path });
  }
  assert.equal(sent.length, 5);
  assert(sent.every((m) => m.token === register.token));
  await call("pushOther", { ...register, action: "remove" });
  await call(uid, { ...register, action: "remove" });
  await db.doc(order).update({ status: "processing" });
  await call("pushAdmin", status);
  assert.equal(sent.length, 5);
  console.log("Push checks passed with mock FCM transport.");
} finally {
  await deleteApp(app);
}
