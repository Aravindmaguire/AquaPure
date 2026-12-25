import { createHmac, timingSafeEqual } from "node:crypto";
import { FieldValue } from "firebase-admin/firestore";
import { amounts, dealer, validPin } from "../src/domain.js";

export class CheckoutError extends Error {
  constructor(status, code) {
    super(code);
    this.status = status;
  }
}
function check(ok, status = 400, code = "invalid_request") {
  if (!ok) throw new CheckoutError(status, code);
}
export function testCredentials(keyId, secret) {
  check(
    /^rzp_test_[A-Za-z0-9]+$/.test(keyId) &&
      typeof secret === "string" &&
      secret.trim().length > 0,
    503,
    "not_configured",
  );
  return { keyId, secret };
}
export function gateway({ keyId, secret }) {
  testCredentials(keyId, secret);
  const authorization =
    "Basic " + Buffer.from(keyId + ":" + secret).toString("base64");
  async function request(path, body) {
    const response = await fetch("https://api.razorpay.com/v1/" + path, {
      method: body ? "POST" : "GET",
      headers: {
        Authorization: authorization,
        "Content-Type": "application/json",
      },
      body: body ? JSON.stringify(body) : undefined,
      redirect: "error",
      signal: AbortSignal.timeout(9000),
    });
    check(response.ok, 502, "gateway_error");
    return response.json();
  }
  return {
    create: (fields) => request("orders", fields),
    fetchPayment: (id) => request("payments/" + id),
  };
}
function intentRef(db, uid, attempt) {
  check(typeof attempt === "string" && /^[a-f0-9]{32}$/.test(attempt));
  return db
    .collection("paymentIntents")
    .doc(uid)
    .collection("attempts")
    .doc(attempt);
}
function checkoutPin(data) {
  if (!("latitude" in data || "longitude" in data)) return null;
  check(validPin(data));
  return { latitude: data.latitude, longitude: data.longitude };
}

function parseCart(input) {
  const { items, deliveryAddress, expectedPaise } = input;
  check(
    typeof deliveryAddress === "string" &&
      deliveryAddress.trim().length > 0 &&
      deliveryAddress.length <= 500,
  );
  check(Number.isSafeInteger(expectedPaise) && expectedPaise > 0);
  check(Array.isArray(items) && items.length > 0 && items.length <= 8);
  const lines = items.map((line) => {
    check(
      typeof line?.productId === "string" &&
        /^AQ-[A-Z]{3}-[0-9]{3}$/.test(line.productId),
    );
    check(Number.isSafeInteger(line.quantity) && line.quantity > 0);
    return { productId: line.productId, quantity: line.quantity };
  });
  check(new Set(lines.map((l) => l.productId)).size === lines.length);
  return { lines, address: deliveryAddress.trim(), expectedPaise };
}
export async function createCheckout({ db, provider, keyId }, uid, input) {
  const ref = intentRef(db, uid, input.attempt);
  const { lines, address, expectedPaise } = parseCart(input);
  const user = db.collection("users").doc(uid);
  const pin = checkoutPin(input);
  const requestKey = JSON.stringify([
    lines,
    address,
    expectedPaise,
    ...(pin ? [pin] : []),
  ]);
  const orderId = user.collection("orders").doc().id;
  // Reserve the request before contacting Razorpay. Firestore may rerun transactions.
  const snapshot = await db.runTransaction(async (tx) => {
    const existing = (await tx.get(ref)).data();
    if (existing) {
      check(existing.requestKey === requestKey, 409, "cart_changed");
      check(existing.state !== "creating", 409, "creation_pending");
      check(existing.state !== "paid", 409, "already_verified");
    }
    const profile = (await tx.get(user)).data();
    check(profile?.id === uid, 403, "profile_required");
    const wholesale = dealer(profile);
    const roleAtOrder = wholesale ? "dealer" : "customer";
    const catalog = db.collection(wholesale ? "dealerProducts" : "products");
    const docs = await tx.getAll(
      ...lines.map((line) => catalog.doc(line.productId)),
    );
    const items = docs.map((doc, i) => {
      const p = doc.data(),
        { productId, quantity } = lines[i];
      check(
        p?.id === productId &&
          Number.isInteger(p.stockQuantity) &&
          quantity <= p.stockQuantity,
        409,
        "stock_changed",
      );
      const unitPriceInr = wholesale ? p.wholesalePriceInr : p.retailPriceInr;
      check(
        Number.isFinite(unitPriceInr) &&
          unitPriceInr > 0 &&
          Number.isFinite(p.retailPriceInr) &&
          p.retailPriceInr >= unitPriceInr,
        409,
        "price_changed",
      );
      return {
        productId,
        productName: p.name,
        imagePath: p.imagePath,
        quantity,
        unitPriceInr,
        retailPriceInr: p.retailPriceInr,
      };
    });
    const amount = Math.round(amounts({ items, roleAtOrder }).total * 100);
    check(
      Number.isSafeInteger(amount) && amount === expectedPaise,
      409,
      "price_changed",
    );
    if (existing) {
      check(
        existing.roleAtOrder === roleAtOrder &&
          existing.amount === amount &&
          existing.keyId === keyId &&
          existing.items.every(
            (p, i) => p.unitPriceInr === items[i].unitPriceInr,
          ),
        409,
        "cart_changed",
      );
      return existing;
    }
    const fresh = {
      uid,
      orderId,
      requestKey,
      keyId,
      items,
      roleAtOrder,
      amount,
      deliveryAddress: address,
      ...pin,
      state: "creating",
    };
    tx.create(ref, { ...fresh, createdAt: FieldValue.serverTimestamp() });
    return fresh;
  });
  if (snapshot.gatewayOrderId)
    return { keyId, orderId: snapshot.gatewayOrderId, amount: snapshot.amount };
  // A failed provider call cannot have opened Checkout. No other request is
  // allowed to use the reservation until the provider ID is saved.
  let remote;
  try {
    remote = await provider.create({
      amount: snapshot.amount,
      currency: "INR",
      receipt: snapshot.orderId,
      partial_payment: false,
    });
    check(
      typeof remote.id === "string" &&
        /^order_[A-Za-z0-9]+$/.test(remote.id) &&
        remote.amount === snapshot.amount &&
        remote.currency === "INR",
      502,
      "gateway_error",
    );
  } catch (error) {
    await ref.delete();
    throw error;
  }
  await ref.update({ state: "ready", gatewayOrderId: remote.id });
  return { keyId, orderId: remote.id, amount: snapshot.amount };
}
export async function verifyCheckout(
  { db, provider, keyId, secret },
  uid,
  input,
) {
  const ref = intentRef(db, uid, input.attempt);
  const { paymentId, signature } = input;
  check(
    typeof paymentId === "string" && /^pay_[A-Za-z0-9]{1,80}$/.test(paymentId),
  );
  check(typeof signature === "string" && /^[a-f0-9]{64}$/i.test(signature));
  const intent = (await ref.get()).data();
  check(
    intent?.uid === uid &&
      intent.keyId === keyId &&
      intent.gatewayOrderId &&
      intent.gatewayOrderId === input.orderId,
    403,
    "invalid_order",
  );
  const digest = createHmac("sha256", secret)
    .update(intent.gatewayOrderId + "|" + paymentId)
    .digest();
  check(
    timingSafeEqual(digest, Buffer.from(signature, "hex")),
    403,
    "invalid_signature",
  );
  const result = { status: "verified", id: intent.orderId };
  if (intent.state === "paid") {
    check(intent.paymentId === paymentId, 409, "payment_conflict");
    return result;
  }
  const payment = await provider.fetchPayment(paymentId);
  check(
    payment.id === paymentId &&
      payment.order_id === intent.gatewayOrderId &&
      payment.currency === "INR" &&
      payment.amount === intent.amount,
    409,
    "payment_mismatch",
  );
  check(
    payment.status === "captured" &&
      payment.captured === true &&
      !payment.amount_refunded,
    409,
    "not_captured",
  );
  const order = db
    .collection("users")
    .doc(uid)
    .collection("orders")
    .doc(intent.orderId);
  const receipt = db.collection("verifiedPayments").doc(paymentId);
  await db.runTransaction(async (tx) => {
    const current = (await tx.get(ref)).data();
    check(
      current?.gatewayOrderId === intent.gatewayOrderId,
      409,
      "payment_conflict",
    );
    if (current.state === "paid") {
      check(current.paymentId === paymentId, 409, "payment_conflict");
      return;
    }
    check(
      current.state === "ready" && !(await tx.get(receipt)).exists,
      409,
      "payment_conflict",
    );
    const verifiedAt = FieldValue.serverTimestamp();
    tx.create(receipt, { uid, orderId: intent.orderId, verifiedAt });
    tx.create(order, {
      id: intent.orderId,
      userId: uid,
      roleAtOrder: intent.roleAtOrder,
      items: intent.items,
      productIds: intent.items.map((p) => p.productId),
      deliveryAddress: intent.deliveryAddress,
      ...checkoutPin(intent),
      paymentMethod: "Razorpay (test)",
      status: "requested",
      createdAt: verifiedAt,
      isSimulated: false,
      payment: {
        mode: "test",
        status: "verified",
        provider: "razorpay",
        orderId: intent.gatewayOrderId,
        paymentId,
        amountPaise: intent.amount,
        currency: "INR",
        verifiedAt,
      },
    });
    tx.update(ref, { state: "paid", paymentId, verifiedAt });
  });
  return result;
}
