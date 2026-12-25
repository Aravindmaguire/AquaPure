# AquaPure Android storefront

Flutter Android storefront for Firebase project `aquapure-3c9ed`, package `com.example.water_purifier_app`. Uses Authentication (email/password) and the default Firestore database. Keep the Spark plan. The app uses bundled images and the separate admin dashboard. See [Razorpay test setup](../admin_dashboard/PAYMENTS.md) to configure the optional payment server and rebuild the APK.

## Firebase setup for authorized project operators

For local review, start with the [repository setup](../README.md). The commands below assume the mobile_app working directory. Skip deployment and seeding if the project is already configured.

### 1. Publish the rules first

Open [AquaPure Firestore](https://console.firebase.google.com/project/aquapure-3c9ed/firestore) and select the **(default)** database and **Rules** tab. Review existing rules. If this database has unrelated collections, merge the rules carefully first. For a fresh production-mode database, replace the default deny-all template with the complete [firestore.rules](firestore.rules) file and click **Publish**. Do not enable test mode. No composite indexes are required.

Alternatively run these commands from the Flutter project in PowerShell after installing Node.js 22 or 24.

```powershell
npm ci --prefix tools --ignore-scripts
.\tools\node_modules\.bin\firebase.cmd login
.\tools\node_modules\.bin\firebase.cmd deploy --only firestore:rules --project aquapure-3c9ed
```

### 2. Seed the catalog once

Use a trusted project operator with permission to create Firestore documents. The Android config and Firebase CLI login do not grant the Admin SDK access. Do not embed service account keys in the app or share them in chat.

Use the [Google Cloud CLI](https://cloud.google.com/sdk/docs/install) with [Application Default Credentials](https://cloud.google.com/docs/authentication/set-up-adc-local-dev-environment) on a trusted machine. The final command writes to the assignment project. Only run it for initial provisioning.

```powershell
npm ci --prefix tools --ignore-scripts
gcloud auth application-default login
node tools/seed.mjs
node tools/seed.mjs --apply=aquapure-3c9ed
```

The first Node command validates the export without writing. The second submits a single create-only batch. It aborts if any target document exists. Never delete existing data to force a rerun. Verify 52 records under `products` and 52 under `dealerProducts`. These are two views of the same 52 SKUs. The retail view must never contain wholesale prices. Keep common product fields and stock consistent in both collections when editing. Images are APK asset paths.

### 3. Test accounts and approvals

1. Register a new customer in the app. Verify the Authentication UID matches the document under `users/{uid}`. Old demo credentials are test fixtures only. No demo users, orders or addresses are uploaded.
2. Register another email with **Dealer** selected. Its initial fields are `role = customer` and `dealerStatus = pending`. It can shop at retail while under review.
3. Verify the application and use **Dealers** in the [admin console](../admin_dashboard/README.md) to approve or reject it. Approval requires both `role = dealer` and `dealerStatus = approved`.
4. The active profile listener reloads the catalog and clears the cart on a pricing-role change. Sign out and back in if disconnected. Verify the customer cannot see dealer prices.
5. Submit a simulated checkout and a service request. Verify the user's `orders` and `bookings` subcollections. Use the admin console to advance an order or booking and observe the changes in the app. No charge, inventory reservation or technician dispatch occurs.

## Implementation notes

- Firebase initializes through Android Google Services resources. Keep `android/app/google-services.json` local. Java targets remain 17, AGP remains 9.3.1 and the Firebase plugins use NDK 28.2.13676358. Kotlin incremental compilation is disabled for the Windows cross-drive cache issue.
- Providers consume injected services. Test accounts live in `test/fixtures.dart`. The catalog fixture is used for export and tests only. If profile creation was interrupted after Authentication succeeded, retry registration with the same credentials.
- Order requests allow eight distinct products with bulk quantities up to listed stock. This bounds [Firestore rule access calls](https://firebase.google.com/docs/firestore/security/rules-conditions#access_call_limits). Rules validate each price, quantity, unique ID, name and asset path against the authorized catalog. Amounts are calculated from accepted line snapshots. No client may approve requests or set financial totals.
- The app uses server reads for profiles and catalog, account-scoped live history and memory-only Firestore cache. Internet access is required. Watch Spark usage as the catalog and history grow.
- Never expose Admin SDK credentials. [Firebase Admin setup](https://firebase.google.com/docs/admin/setup) and [rules deployment](https://firebase.google.com/docs/firestore/security/get-started).

## Reproduce verification

```powershell
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
flutter test tools/export_test.dart
node tools/seed.mjs
$env:Path = "C:\Program Files\Android\Android Studio\jbr\bin;$env:Path"
node tools/node_modules/firebase-tools/lib/bin/firebase.js emulators:exec --only firestore --project demo-aquapure "node tools/seed.mjs --emulator && node tools/rules.test.mjs"
```

The export test regenerates `tools/products.json`. The emulator command uses a separate demo project and loopback port 8181. It checks access isolation, role escalation, approval, revocation, product protection, valid and forged orders, and service requests. Flutter tests use injected fixtures. Production sign-in and data writes require the deployment steps above.
