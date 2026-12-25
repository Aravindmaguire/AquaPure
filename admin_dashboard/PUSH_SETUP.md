# AquaPure Android push setup

## Firebase and Vercel

1. In [Google Cloud APIs](https://console.cloud.google.com/apis/library/fcm.googleapis.com?project=aquapure-3c9ed), confirm **Firebase Cloud Messaging API** is enabled for `aquapure-3c9ed`. Use the existing Android app `com.example.water_purifier_app` and its existing `android/app/google-services.json`. No new Firebase project, billing upgrade, Functions, legacy server key, web VAPID key or Razorpay configuration is required.
2. In [IAM](https://console.cloud.google.com/iam-admin/iam?project=aquapure-3c9ed), check the backend service account used by the dashboard's Vercel functions. It needs Firestore read/write, Firebase Auth user lookup for revoked-token checks, and FCM send permission. Where missing, grant Cloud Datastore User (`roles/datastore.user`), Firebase Authentication Viewer (`roles/firebaseauth.viewer`) and Firebase Cloud Messaging API Admin (`roles/firebasecloudmessaging.admin`). For least privilege a custom role with `cloudmessaging.messages.create` can replace the last role. Avoid Owner and Editor. See [Firebase IAM](https://firebase.google.com/docs/projects/iam/roles-predefined-product) and [Firestore IAM](https://firebase.google.com/docs/firestore/security/iam).
3. Reuse the server-only Admin credentials if present. Otherwise create a dedicated backend service account in [Service Accounts](https://console.cloud.google.com/iam-admin/serviceaccounts?project=aquapure-3c9ed), grant the permissions above and use **Keys → Add key → Create new key → JSON**. Store the downloaded file outside both projects. Never paste it in chat or commit it.
4. In Vercel select the existing admin dashboard project → Settings → Environment Variables. In Production set `FIREBASE_ADMIN_CLIENT_EMAIL` to the JSON `client_email` and `FIREBASE_ADMIN_PRIVATE_KEY` to `private_key` without surrounding JSON quotes. Actual line breaks and literal backslash-n escapes are supported. Mark sensitive. Never prefix these with VITE_ or pass them to Flutter. Preserve existing web configuration.
5. Deploy the updated `admin_dashboard` directory including `api` and `server` to production. The dashboard and API must share the production origin. Use the production dashboard for updates. Vite alone does not run Vercel functions. A signed-out POST should return HTTP 401 with sign_in_required. A Vercel HTML login page means deployment protection is intercepting the API.

## Install on Android

Replace the domain below with the HTTPS production origin. Do not include a path or /api. Use only a deployment you control because the app sends Firebase ID tokens to it.

```powershell
Set-Location D:\Califnco\mobile_app
$origin = 'https://YOUR-PROJECT.vercel.app'
curl.exe -i -X POST "$origin/api/push" -H "Content-Type: application/json" -d "{}"
flutter pub get
flutter build apk --debug --dart-define="PUSH_API_ORIGIN=$origin"
adb install -r build\app\outputs\flutter-apk\app-debug.apk
```

The default build omits this origin and skips notification registration. Keep the payment origin unset while using simulated checkout. Open the installed app on an Android device with Google Play services, sign in and allow notifications. If denied, use Android Settings → Apps → AquaPure → Notifications, enable notifications and restart the app.

## Verify actual delivery

- In Firestore confirm a private device document appears under `pushUsers/{uid}/devices`. Do not share tokens or session values. Existing default-deny rules cover this collection and `pushEvents`. No new rules or indexes are needed.
- Place a simulated customer order in the foreground. Check the Android notification shade for **We received your order**. Repeat with an approved dealer.
- Press Home and advance the order in the deployed admin dashboard. Check the device for the corresponding status. Advance a service booking too. Approve and reject separate pending applications and check each applicant's device.
- Keep a second account signed in on another device and confirm it gets none of the first account's updates. Sign out on the first device, confirm its device entry disappears and existing notifications clear, then advance another status. Repeat after signing into a different account on that phone.
- Record the actual notification received, account, app state and time. An HTTP 200, event record or mock test alone does not verify Android delivery. The Firebase console composer does not exercise the authenticated data-only path.

## Delivery limits

Updates are best effort. Only the updated Flutter checkout, payment verification endpoint and dashboard call the sender. Direct console writes do not trigger sends. If the client closes before dispatch or a request fails, the saved update remains valid. There is no durable retry worker. Android can delay or suppress background delivery, particularly after force-stop. Messages expire after one hour. Up to eight current sessions per account are retained. Offline logout clears the local binding so stale messages are ignored, but remote cleanup can be delayed until re-registration or invalid-token cleanup. Monitor Firestore reads, writes and event storage against Spark quotas. See [FCM reception](https://firebase.google.com/docs/cloud-messaging/flutter/receive) and [FCM tokens](https://firebase.google.com/docs/cloud-messaging/manage-tokens).
