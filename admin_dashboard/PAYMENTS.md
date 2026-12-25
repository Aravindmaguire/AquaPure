# AquaPure Phase 4A · Razorpay test mode

Use the existing Firebase project `aquapure-3c9ed`, the existing dashboard deployment and a Razorpay **test** key pair. No Firebase Functions, Blaze upgrade, paid add-on or production payment is required. Use [Vercel Hobby](https://vercel.com/legal/terms) only for eligible personal or non-commercial demonstrations. Stop if a service requires billing.

The default build has no payment host until you build with the URL in step 4. It keeps the legacy simulated choices available and shows Razorpay disabled. The Android app needs only the trusted HTTPS origin. Never put credentials in Flutter, the Vite client, Git, screenshots, chat or a URL.

## 1. Generate Razorpay test keys

1. Sign in to the [Razorpay Dashboard](https://dashboard.razorpay.com/) with permission to manage API keys. Select **Test Mode** and confirm the test indicator before continuing.
2. Open **Account & Settings → API Keys**. Use **Generate Key** for a test pair, or reuse a valid existing test pair from your secure store. Avoid regenerating a shared key. Save the Key ID and Key Secret securely when shown. The ID must start with `rzp_test_`. Live keys are rejected by the server and app.
3. Under **Account & Settings → Payment Capture**, confirm automatic capture for test payments. Leave live settings unchanged. A payment that is merely authorized will not create an AquaPure order. If this option is unavailable, check the payment's test status in the dashboard. After a test payment reaches Captured, use **Retry verification** in the app.
4. Use only the official [Flutter checkout test instructions](https://razorpay.com/docs/payments/payment-gateway/flutter-integration/standard/integration-steps/) and test payment details. Do not use a real card, PIN or bank account.

## 2. Provision a server identity

1. Open [Google Cloud IAM → Service accounts](https://console.cloud.google.com/iam-admin/serviceaccounts?project=aquapure-3c9ed). Verify the project ID. Create a dedicated service account such as `aquapure-payments`.
2. On the project grant the service account **Cloud Datastore User** (`roles/datastore.user`) for Firestore transactions and **Firebase Authentication Viewer** (`roles/firebaseauth.viewer`) for checking revoked tokens and disabled accounts. Do not grant Owner or Editor. These server permissions are sensitive and bypass client rules. See [Firestore IAM](https://docs.cloud.google.com/iam/docs/roles-permissions/firestore) and [Firebase Auth IAM](https://firebase.google.com/docs/projects/iam/roles-predefined-product).
3. Select the service account → **Keys → Add key → Create new key → JSON**. Keep this file outside both repositories. Use only its `client_email` and `private_key` in Vercel. If your organization prohibits keys, follow its approved credential process instead of relaxing the policy. Rotate any exposed credential immediately.

## 3. Configure the existing Vercel project

1. Deploy the updated **admin_dashboard** directory as the project root using Node.js 22 or 24. Keep the existing Vite variables. Include `api/`, `server/`, `src/`, package files and vercel.json in the deployment source. Uploading only `dist/` would omit both functions.
2. Open **Project → Settings → Environment Variables**. Add the four values below to the target deployment environment. For an assignment running on the stable Vercel URL, select **Production** in Vercel while keeping Razorpay in **Test Mode**. Mark private values sensitive. Do not prefix any of these names with VITE_.

| Variable | Exact value |
| --- | --- |
| RAZORPAY_KEY_ID | Razorpay test Key ID starting with rzp_test_ |
| RAZORPAY_KEY_SECRET | Secret from that same pair |
| FIREBASE_ADMIN_CLIENT_EMAIL | client_email from the dedicated service account JSON |
| FIREBASE_ADMIN_PRIVATE_KEY | private_key including the BEGIN and END PRIVATE KEY lines. Real line breaks or literal backslash-n escapes work. Omit JSON quotes. |

3. **Redeploy** the project. Confirm the deployment lists the Node functions `/api/create-order` and `/api/verify-payment`. Use the stable deployment origin you control. Do not point the APK at a third-party URL because requests carry Firebase ID tokens.
4. Test without signing in from PowerShell. Substitute the real origin without a trailing slash.

```powershell
$origin = 'https://YOUR-PROJECT.vercel.app'
curl.exe -i -X POST "$origin/api/create-order" -H "Content-Type: application/json" --data "{}"
curl.exe -i -X POST "$origin/api/verify-payment" -H "Content-Type: application/json" --data "{}"
```

Both should return HTTP 401 and JSON containing `sign_in_required`. This checks routing and the authentication boundary only. An HTML page, redirect or 404 indicates a routing or deployment access issue. Never embed a Vercel bypass token in the app.

## 4. Build and run Android

Use the same PowerShell session as step 3 with the actual stable HTTPS origin. Do not append /api or a route.

```powershell
Set-Location D:\Califnco\mobile_app
flutter pub get
flutter build apk --debug --dart-define="PAYMENT_API_ORIGIN=$origin"
flutter run -d emulator-5554 --dart-define="PAYMENT_API_ORIGIN=$origin"
```

The APK is `build/app/outputs/flutter-apk/app-debug.apk`. Rebuild if the origin changes. Rotating server credentials alone does not require a new APK. Finish outstanding test payments before rotating keys.

## 5. Verify end to end

- Sign in as a customer. Add one product, review the amount and select **Razorpay (test mode)**. Complete a successful sandbox transaction. Verify **Captured** in Razorpay and **Verified · test** on the admin Orders screen. Open details and match both provider references.
- Repeat with an approved dealer using a bulk quantity. Check the wholesale amount, 18% GST and delivery threshold. The server uses the signed-in UID, approved profile and stored product data. The app sends quantities and an expected amount to detect stale pricing.
- Cancel checkout or simulate failure. The cart should remain intact. No paid order should appear. If verification is interrupted, stay signed in and tap **Retry verification** instead of paying again. A verified retry returns the same order.
- Check `users/{uid}/orders/{orderId}`. A server-created order has a `payment` map with status verified, mode test, provider razorpay, orderId, paymentId, amountPaise, currency and verifiedAt. It is distinct from a legacy simulated order. A verified test payment is never real revenue.

## Security and scope

The shared [rules](../mobile_app/firestore.rules) already deny direct writes to payment records and permit only allowlisted simulated order creation. No rule change or product migration is needed if those exact protections are published. The server validates [Firebase ID tokens](https://firebase.google.com/docs/auth/admin/verify-id-tokens), checks the signature using the stored Razorpay order ID, and fetches the payment from Razorpay before committing the order. It checks the payment ID, capture state, INR amount, order association and refunds. It never saves the checkout signature.

A server-only attempt record under `paymentIntents/{uid}/attempts/{attempt}` protects repeated submissions. A Firestore transaction writes one order and a unique `verifiedPayments/{paymentId}` receipt. Keep these receipts. Failed and cancelled attempts do not create storefront orders. Pending attempt records may remain. The implementation does not reserve inventory or process refunds, webhooks or settlement reconciliation. The signed callback is retained in memory for retries. If the app process is lost before verification, compare Razorpay test records and Firestore history before trying again. A completed provider payment without a verified order requires manual investigation.

## Local verification

```powershell
Set-Location D:\Califnco\admin_dashboard
npm test
npm run build
npm run test:browser
Set-Location D:\Califnco\mobile_app
flutter analyze
flutter test
```

The browser suite includes the existing Firestore rules tests and the server payment tests, with a local Firestore emulator and a stub gateway. SDK callbacks are tested using Flutter's mock platform channel. No test credentials or cloud writes are needed for these suites.
