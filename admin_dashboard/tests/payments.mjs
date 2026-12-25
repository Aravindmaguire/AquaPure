import assert from "node:assert/strict";
import { createHmac } from "node:crypto";
import { initializeApp, deleteApp } from "firebase-admin/app";
import { getFirestore } from "firebase-admin/firestore";
import {
  createCheckout,
  verifyCheckout,
  testCredentials,
} from "../server/payments.js";
import { endpoint } from "../server/handler.js";
import createHandler from "../api/create-order.js";
import verifyHandler from "../api/verify-payment.js";
import { paymentLabel } from "../src/domain.js";

assert.equal(process.env.FIRESTORE_EMULATOR_HOST, "127.0.0.1:8181");
const app = initializeApp({ projectId: "demo-aquapure" });
const db = getFirestore(app);
try {
  const uid = "checkoutTest",
    user = db.doc("users/" + uid);
  await user.set({
    id: uid,
    role: "customer",
    dealerStatus: "pending",
    name: "Payment test",
  });
  const secret = "emulator-only",
    keyId = "rzp_test_emulator";
  assert.throws(
    () => testCredentials("rzp_live_fake", secret),
    /not_configured/,
  );
  assert.throws(() => testCredentials(keyId, ""), /not_configured/);
  let created = 0,
    overrides = {};
  const provider = {
    async create(order) {
      assert.equal(order.currency, "INR");
      assert.equal(order.partial_payment, false);
      created++;
      return { ...order, id: "order_demo" + created };
    },
    async fetchPayment(id) {
      return {
        id,
        order_id: "order_demo1",
        amount: 2181800,
        currency: "INR",
        captured: true,
        status: "captured",
        amount_refunded: 0,
        ...overrides,
      };
    },
  };
  const deps = {
    provider,
    keyId,
    secret,
    db,
    auth: {
      verifyIdToken: async (token, revoked) => {
        assert.equal(revoked, true);
        if (token !== "valid") throw Error();
        return { uid };
      },
    },
  };
  async function post(handler, body, token) {
    const response = {
      setHeader() {},
      status(code) {
        this.code = code;
        return this;
      },
      json(value) {
        this.body = value;
      },
    };
    await handler(
      {
        method: "POST",
        headers: {
          authorization: token ? "Bearer " + token : "",
          "content-type": "application/json",
        },
        body,
      },
      response,
    );
    return response;
  }
  for (const handler of [createHandler, verifyHandler])
    assert.equal((await post(handler, {})).code, 401);
  const start = endpoint(createCheckout, () => deps);
  const args = {
    attempt: "a".repeat(32),
    items: [{ productId: "AQ-PUR-001", quantity: 1, unitPriceInr: 1 }],
    deliveryAddress: "Test address",
    latitude: 13.08,
    longitude: 80.27,
    expectedPaise: 2181800,
    roleAtOrder: "dealer",
    userId: "someone-else",
  };
  assert.equal((await post(start, args, "invalid")).code, 401);
  const create = (body) => createCheckout(deps, uid, { ...args, ...body });
  await assert.rejects(create({ expectedPaise: 100 }), /price_changed/);
  await assert.rejects(
    create({ items: [...args.items, ...args.items] }),
    /invalid_request/,
  );
  await assert.rejects(
    create({ items: [{ ...args.items[0], quantity: 9999 }] }),
    /stock_changed/,
  );
  await assert.rejects(
    create({ items: [{ ...args.items[0], quantity: 1.5 }] }),
    /invalid_request/,
  );
  await assert.rejects(create({ latitude: 91 }), /invalid_request/);
  assert.equal(created, 0);
  const { body: remote } = await post(start, args, "valid");
  assert.equal(remote.amount, 2181800);
  assert.deepEqual(await create({}), remote);
  await assert.rejects(create({ longitude: 0 }), /cart_changed/);
  assert.equal(created, 1);
  assert.equal(JSON.stringify(remote).includes(secret), false);
  await assert.rejects(
    create({ deliveryAddress: "Another address" }),
    /cart_changed/,
  );
  const proof = (attempt, orderId, paymentId) => ({
    attempt,
    orderId,
    paymentId,
    signature: createHmac("sha256", secret)
      .update(orderId + "|" + paymentId)
      .digest("hex"),
  });
  const input = proof(args.attempt, remote.orderId, "pay_customer");
  const verify = (body) => verifyCheckout(deps, uid, { ...input, ...body });
  await assert.rejects(
    verifyCheckout(deps, "wrongUser", input),
    /invalid_order/,
  );
  await assert.rejects(
    verify({ signature: "0".repeat(64) }),
    /invalid_signature/,
  );
  await assert.rejects(verify({ orderId: "order_bad" }), /invalid_order/);
  for (overrides of [
    { amount: 1 },
    { currency: "USD" },
    { order_id: "order_bad" },
    { id: "pay_bad" },
    { status: "authorized", captured: false },
    { amount_refunded: 100 },
    { status: "failed" },
  ]) {
    await assert.rejects(verify({}), /payment_mismatch|not_captured/);
  }
  assert.equal((await user.collection("orders").get()).size, 0);
  overrides = {};
  const [a, b] = await Promise.all([verify({}), verify({})]);
  assert.deepEqual(a, b);
  assert.deepEqual(await verify({}), a);
  await assert.rejects(create({}), /already_verified/);
  const docs = await user.collection("orders").get();
  assert.equal(docs.size, 1);
  const saved = docs.docs[0].data();
  assert.equal(saved.roleAtOrder, "customer");
  assert.equal(saved.userId, uid);
  assert.equal(saved.latitude, 13.08);
  assert.equal(saved.longitude, 80.27);
  assert.equal(saved.payment.paymentId, "pay_customer");
  assert.equal(saved.payment.amountPaise, 2181800);
  assert.equal(saved.items[0].unitPriceInr, 18490);
  assert.equal(paymentLabel(saved), "Verified · test");
  assert(!JSON.stringify(saved).includes(input.signature));
  await user.update({ role: "dealer", dealerStatus: "approved" });
  const attempt = "b".repeat(32);
  // Admin rules suite sets this product's wholesale price to 12,000.
  const dealerArgs = { attempt, expectedPaise: 1416000 + 14900 };
  const outcomes = await Promise.allSettled([
    create(dealerArgs),
    create(dealerArgs),
  ]);
  assert.equal(
    outcomes.filter((r) => r.status === "fulfilled").length >= 1,
    true,
  );
  assert.equal(created, 2);
  const dealer = await create(dealerArgs);
  assert.equal(dealer.amount, dealerArgs.expectedPaise);
  overrides = { order_id: dealer.orderId, amount: dealer.amount };
  await assert.rejects(
    verify(proof(attempt, dealer.orderId, "pay_customer")),
    /payment_conflict/,
  );
  const payment = await verify(proof(attempt, dealer.orderId, "pay_dealer"));
  const record = (await user.collection("orders").doc(payment.id).get()).data();
  assert.equal(record.roleAtOrder, "dealer");
  assert.equal(record.items[0].unitPriceInr, 12000);
  assert.equal((await user.collection("orders").get()).size, 2);
  console.log(
    "Payment tests passed: auth, test keys, server pricing, stock, signatures, capture, amount, ownership, retries, concurrent writes and replay.",
  );
} finally {
  await deleteApp(app);
}
