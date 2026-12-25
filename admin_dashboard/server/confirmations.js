import { createHash } from "node:crypto";
import { FieldValue } from "firebase-admin/firestore";
import { CheckoutError } from "./payments.js";

const hash = (value) => createHash("sha256").update(value).digest("hex");
const present = (...values) =>
  values.every((v) => typeof v === "string" && v.trim().length > 0);

function providers(env) {
  return {
    email:
      env.EMAILJS_ENABLED === "true" &&
      present(
        env.EMAILJS_SERVICE_ID,
        env.EMAILJS_TEMPLATE_ID,
        env.EMAILJS_PUBLIC_KEY,
        env.EMAILJS_PRIVATE_KEY,
      ),
    sms:
      env.TEXTBEE_ENABLED === "true" &&
      present(env.TEXTBEE_API_KEY, env.TEXTBEE_DEVICE_ID),
  };
}

// Claim each channel before network I/O. A timeout may mean the provider
// already accepted the message, so never automatically release a claim.
async function reserve(db, channel, path, uid, now) {
  const ref = db
    .collection("confirmationEvents")
    .doc(hash(channel + ":" + path));
  const day = now.toISOString().slice(0, 10);
  const counters = [
    [channel + "-" + hash(uid) + "-" + day, 5],
    [channel + "-" + day.slice(0, 7), channel === "email" ? 200 : 300],
  ];
  if (channel === "sms") counters.push(["sms-" + day, 50]);
  const refs = counters.map(([id]) =>
    db.collection("confirmationLimits").doc(id),
  );
  return db.runTransaction(async (tx) => {
    if ((await tx.get(ref)).exists) return null;
    const counts = await tx.getAll(...refs);
    if (counts.some((d, i) => (d.get("attempts") ?? 0) >= counters[i][1]))
      return null;
    tx.create(ref, {
      channel,
      state: "reserved",
      createdAt: FieldValue.serverTimestamp(),
    });
    for (const key of refs)
      tx.set(key, { attempts: FieldValue.increment(1) }, { merge: true });
    return ref;
  });
}

async function dispatch(
  deps,
  env,
  uid,
  path,
  channel,
  destination,
  message,
  now,
) {
  const ref = await reserve(deps.db, channel, path, uid, now);
  if (!ref) return;
  const email = channel === "email";
  const url = email
    ? "https://api.emailjs.com/api/v1.0/email/send"
    : "https://api.textbee.dev/api/v1/gateway/send-sms";
  const payload = email
    ? {
        service_id: env.EMAILJS_SERVICE_ID,
        template_id: env.EMAILJS_TEMPLATE_ID,
        user_id: env.EMAILJS_PUBLIC_KEY,
        accessToken: env.EMAILJS_PRIVATE_KEY,
        template_params: { to_email: destination, message },
      }
    : { deviceId: env.TEXTBEE_DEVICE_ID, recipients: [destination], message };
  let state = "unknown";
  try {
    const response = await (deps.transport ?? fetch)(url, {
      method: "POST",
      redirect: "error",
      signal: AbortSignal.timeout(5000),
      headers: {
        "Content-Type": "application/json",
        ...(!email
          ? { "x-api-key": env.TEXTBEE_API_KEY, "Idempotency-Key": ref.id }
          : {}),
      },
      body: JSON.stringify(payload),
    });
    if (!response.ok) state = "rejected";
    else if (
      email
        ? (await response.text()).trim() === "OK"
        : (await response.json())?.data?.smsBatchId
    )
      state = "accepted";
  } catch {
    // Keep uncertain attempts reserved. Never log contacts or provider responses.
  }
  await ref.update({ state });
  if (state !== "accepted")
    console.warn("Confirmation not acknowledged", channel, state);
}

export async function confirmations(deps, uid, input) {
  const { kind, id } = input;
  if (
    Object.keys(input).length !== 2 ||
    !["orders", "bookings"].includes(kind) ||
    typeof id !== "string" ||
    !/^[a-zA-Z0-9]{20}$/.test(id) ||
    !/^[a-zA-Z0-9_-]{1,128}$/.test(uid)
  ) {
    throw new CheckoutError(400, "invalid_request");
  }
  const env = deps.env ?? process.env,
    enabled = providers(env);
  const result = { ok: true };
  if (!enabled.email && !enabled.sms) return result;
  const path = "users/" + uid + "/" + kind + "/" + id;
  const snapshot = await deps.db.doc(path).get();
  const row = snapshot.data();
  if (!row || row.userId !== uid || row.id !== id)
    throw new CheckoutError(403, "forbidden");
  const now = new Date(),
    created = row.createdAt?.toMillis?.();
  if (
    !Number.isFinite(created) ||
    created > now.getTime() + 60000 ||
    now.getTime() - created > 900000
  )
    return result;
  const account = await deps.auth.getUser(uid);
  if (account.disabled || account.uid !== uid)
    throw new CheckoutError(403, "forbidden");
  const message =
    "AquaPure: We received your " +
    (kind === "orders" ? "order" : "service booking request") +
    " (" +
    id +
    "). Check the app for updates.";
  const jobs = [];
  if (
    enabled.email &&
    account.emailVerified &&
    typeof account.email === "string" &&
    /^[^\s,;<>@]+@[^\s,;<>@]+$/.test(account.email)
  ) {
    jobs.push(
      dispatch(deps, env, uid, path, "email", account.email, message, now),
    );
  }
  if (enabled.sms) {
    jobs.push(
      (async () => {
        // The account and booking phone fields are user input, not proof of consent.
        const contact = (
          await deps.db.doc("notificationContacts/" + uid).get()
        ).data();
        if (
          contact?.smsOptIn === true &&
          contact.phoneVerified === true &&
          typeof contact.phone === "string" &&
          /^\+[1-9]\d{7,14}$/.test(contact.phone)
        ) {
          await dispatch(
            deps,
            env,
            uid,
            path,
            "sms",
            contact.phone,
            message,
            now,
          );
        }
      })(),
    );
  }
  const outcomes = await Promise.allSettled(jobs);
  if (outcomes.some((o) => o.status === "rejected"))
    console.warn("Confirmation processing incomplete");
  return result;
}
