import assert from "node:assert/strict";
import { initializeApp, deleteApp } from "firebase-admin/app";
import { getFirestore, Timestamp } from "firebase-admin/firestore";
import { confirmations } from "../server/confirmations.js";
import handler from "../api/confirmations.js";
assert.equal(process.env.FIRESTORE_EMULATOR_HOST, "127.0.0.1:8181");
const app = initializeApp({ projectId: "demo-aquapure" });
const db = getFirestore(app),
  uid = "confirmationTester",
  sent = [];
const env = { EMAILJS_ENABLED: "true", TEXTBEE_ENABLED: "true" };
for (const key of [
  "EMAILJS_SERVICE_ID",
  "EMAILJS_TEMPLATE_ID",
  "EMAILJS_PUBLIC_KEY",
  "EMAILJS_PRIVATE_KEY",
  "TEXTBEE_API_KEY",
  "TEXTBEE_DEVICE_ID",
])
  env[key] = "fixture-only";
const account = { uid, email: "owner@example.invalid", emailVerified: true };
let fail = false;
const deps = {
  db,
  env,
  auth: { getUser: async () => account },
  transport: async (url, options) => {
    const body = JSON.parse(options.body);
    sent.push({ url, body, headers: options.headers });
    if (fail && url.includes("emailjs")) throw Error("timeout");
    return {
      ok: true,
      text: async () => "OK",
      json: async () => ({ data: { success: true, smsBatchId: "mock" } }),
    };
  },
};
const fixtures = [];
async function save(kind, n, age = 0) {
  const id = String(n).padStart(20, "0");
  const doc = db.doc("users/" + uid + "/" + kind + "/" + id);
  fixtures.push(doc);
  await doc.set({
    id,
    userId: uid,
    createdAt: Timestamp.fromMillis(Date.now() - age),
    phone: "+12025550199",
    notes: "untrusted",
  });
  return { kind, id };
}
const call = (body) => confirmations(deps, uid, body);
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
  const order = await save("orders", 1);
  await confirmations({ ...deps, env: {} }, uid, order);
  await assert.rejects(confirmations(deps, "anotherUser", order), /forbidden/);
  await assert.rejects(
    call({ ...order, recipient: "other" }),
    /invalid_request/,
  );
  await assert.rejects(
    call({ ...order, id: "../escaping" }),
    /invalid_request/,
  );
  await call(await save("orders", 2, 3600000));
  account.emailVerified = false;
  await call(order);
  assert.equal(sent.length, 0);
  account.emailVerified = true;
  const contact = db.doc("notificationContacts/" + uid);
  await contact.set({
    smsOptIn: true,
    phoneVerified: true,
    phone: "+12025550111",
  });
  await Promise.all([call(order), call(order), call(order)]);
  assert.equal(sent.length, 2);
  const email = sent.find((s) => s.url.includes("emailjs")),
    sms = sent.find((s) => s.url.includes("textbee"));
  assert.equal(email.body.template_params.to_email, account.email);
  assert.deepEqual(sms.body.recipients, ["+12025550111"]);
  assert.equal(sms.headers["Idempotency-Key"].length, 64);
  assert(!JSON.stringify(sent).includes("untrusted"));
  fail = true;
  const booking = await save("bookings", 3);
  assert.deepEqual(await call(booking), { ok: true });
  await call(booking);
  assert.equal(sent.length, 4);
  assert(sent.some((s) => s.body.message?.includes("service booking request")));
  const events = await db.collection("confirmationEvents").get();
  assert.equal(
    events.docs.filter((d) => d.get("state") === "unknown").length,
    1,
  );
  assert.equal(
    events.docs.filter((d) => d.get("state") === "accepted").length,
    3,
  );
  fail = false;
  await contact.update({ smsOptIn: false });
  for (let n = 4; n < 9; n++) await call(await save("orders", n));
  assert.equal(sent.length, 7);
  console.log("Confirmation checks passed with mocked EmailJS and TextBee.");
} finally {
  // Keep minimal emulator records out of the dashboard collection-group tests.
  await Promise.all(fixtures.map((doc) => doc.delete()));
  await deleteApp(app);
}
