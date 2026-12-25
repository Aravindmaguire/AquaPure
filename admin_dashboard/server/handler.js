import { cert, getApps, initializeApp } from "firebase-admin/app";
import { getAuth } from "firebase-admin/auth";
import { getFirestore } from "firebase-admin/firestore";
import { CheckoutError, gateway, testCredentials } from "./payments.js";

export function firebaseServices() {
  const env = process.env;
  const projectId = "aquapure-3c9ed";
  if (
    !env.FIREBASE_ADMIN_CLIENT_EMAIL?.endsWith(
      "@" + projectId + ".iam.gserviceaccount.com",
    ) ||
    !env.FIREBASE_ADMIN_PRIVATE_KEY
  )
    throw new CheckoutError(503, "not_configured");
  const app =
    getApps()[0] ??
    initializeApp({
      projectId,
      credential: cert({
        projectId,
        clientEmail: env.FIREBASE_ADMIN_CLIENT_EMAIL,
        privateKey: env.FIREBASE_ADMIN_PRIVATE_KEY.replace(/\\n/g, "\n"),
      }),
    });
  return {
    app,
    db: getFirestore(app),
    auth: getAuth(app),
  };
}
function services() {
  const keys = testCredentials(
    process.env.RAZORPAY_KEY_ID,
    process.env.RAZORPAY_KEY_SECRET,
  );
  return { ...firebaseServices(), ...keys, provider: gateway(keys) };
}
export function endpoint(action, init = services) {
  return async (req, res) => {
    res.setHeader("Cache-Control", "no-store");
    try {
      if (req.method !== "POST") throw new CheckoutError(405, "post_required");
      const token = /^Bearer ([^\s]+)$/.exec(
        req.headers.authorization ?? "",
      )?.[1];
      if (!token) throw new CheckoutError(401, "sign_in_required");
      if (
        !req.headers["content-type"]?.startsWith("application/json") ||
        !req.body ||
        typeof req.body !== "object" ||
        JSON.stringify(req.body).length > 8192
      )
        throw new CheckoutError(400, "invalid_request");
      const deps = init();
      let user;
      try {
        user = await deps.auth.verifyIdToken(token, true);
      } catch {
        throw new CheckoutError(401, "sign_in_required");
      }
      const result = await action(deps, user.uid, req.body);
      return res.status(200).json(result);
    } catch (e) {
      if (e instanceof CheckoutError)
        return res.status(e.status).json({ error: e.message });
      console.error("Checkout request failed", action.name, e.name);
      return res.status(503).json({ error: "temporarily_unavailable" });
    }
  };
}
