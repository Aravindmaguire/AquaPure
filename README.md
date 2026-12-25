# AquaPure

AquaPure is an Android storefront and a web administration console for a water equipment retailer. Customers shop at retail prices and request service. Approved dealers can place bulk orders at wholesale prices. Staff review dealer applications, maintain the catalog and update fulfillment from the same Firestore database.

**[Open the live admin dashboard](https://aquapure-admin-pi.vercel.app)** · [Android setup](mobile_app/README.md) · [Administrator setup](admin_dashboard/README.md) · [Security rules](mobile_app/firestore.rules)

The dashboard requires an authorized administrator account. Public registration grants customer access only. Reviewers can run the automated browser demo against local Firebase emulators without production credentials.

## What works

| Area | Capabilities |
| --- | --- |
| Shopping | Browse 52 sample products across five categories, search and filter, inspect product details, adjust quantities and review GST and shipping. |
| Checkout | Type an address or add an optional OpenStreetMap pin using GPS or manual selection. Submit a simulated order and follow its status in order history. |
| Dealer access | Apply at registration, shop at retail while pending, then receive wholesale pricing and bulk quantity controls after staff approval. |
| Service | Request a service type, date and time slot and see status updates. |
| Administration | Review live orders, open delivery locations in Maps, advance order and booking statuses, decide dealer applications, edit catalog entries and inspect summary statistics. |

## Architecture

```text
mobile_app/                         Flutter Android client
  lib/screens, widgets, theme       Presentation and shared UI
  lib/providers                     Provider state and session lifecycle
  lib/models, services              Domain objects, Firebase access and optional integrations
  tools/                            Sample catalog, seeding and emulator tests
  firestore.rules                   Shared authorization and validation

admin_dashboard/                    React and Vite web app
  src/                              Admin views, Firebase listeners and business logic
  api/                              Vercel HTTP entry points
  server/                           Firebase Admin SDK, payment and messaging services
  tests/                            Domain, emulator, provider and browser tests
```

Both clients sign in through Firebase Authentication. Firestore rules scope orders and bookings to their owner and authorize staff through `admins/{uid}.active`. The retail catalog lives in `products`. The restricted `dealerProducts` collection contains the corresponding wholesale records. The sample prices in this repository are fictional and public. Replace them before using any confidential business data.

Order and service history use listeners on `users/{uid}/orders` and `users/{uid}/bookings`. Staff access the same documents through collection group queries. Rules validate simulated orders against the catalog and restrict status transitions. Optional Vercel functions verify Firebase ID tokens and perform privileged operations using server-only credentials.

## Run the project

Use Node.js 24 with npm, Flutter with Dart 3.14.4 or a compatible 3.x release, and Android Studio with SDK 37 and NDK 28.2.13676358. The Android build targets Java 17 bytecode. Use an Android emulator or USB-connected device. Commands below use PowerShell from the repository root.

### 1. Review locally without live credentials

Use a current Android Studio JBR or JDK 21+ for the Firebase emulators and Chrome for browser automation. Keep local ports 8181, 9099 and 5187 available.

```powershell
npm ci --prefix mobile_app/tools --ignore-scripts
npm ci --prefix admin_dashboard
node mobile_app/tools/seed.mjs
npm test --prefix admin_dashboard
npm run build --prefix admin_dashboard
npm run test:browser --prefix admin_dashboard
```

The seed command above validates the sample catalog without writing. The browser suite starts a disposable `demo-aquapure` environment, seeds its emulator, exercises security rules and admin workflows, and tests integrations with mocked providers. First use may download emulator binaries. Use `npm run test:rules --prefix admin_dashboard` for the suite without Chrome.

### 2. Connect an authorized Firebase environment

The assignment configuration targets `aquapure-3c9ed`. Obtain client registrations from the project owner. For a separate environment, review the project ID checks in the dashboard, server and seed tool, plus the Firebase domains in `vercel.json`, before connecting. Do not deploy rules or seed an existing database just to review the project.

- Enable Email/Password Authentication and provision the default Firestore database. A trusted operator should review [the rules and catalog instructions](mobile_app/README.md) before first use.
- Download the Android registration for `com.example.water_purifier_app` to `mobile_app/android/app/google-services.json`.
- Copy the example below once. Fill in the five `VITE_FIREBASE_*` fields from the Firebase web registration. Follow [administrator provisioning](admin_dashboard/README.md#3-provision-the-first-administrator) for staff access.

```powershell
Copy-Item admin_dashboard/.env.example admin_dashboard/.env.local
# After filling in the local web settings
npm run dev --prefix admin_dashboard
```

Vite runs the web client. Deploy `admin_dashboard` as the Vercel project root to run the API routes. Never put service account keys, passwords or provider secrets in Vite variables or Flutter build arguments.

### 3. Run Android

```powershell
Set-Location mobile_app
flutter doctor
flutter pub get
flutter analyze
flutter test
flutter run
# To build an installable demo APK
flutter build apk --release
```

The APK is written to `build/app/outputs/flutter-apk/app-release.apk` under the mobile project. The assignment uses debug signing for release builds. Configure private release signing before distributing through an app store.

## Optional integrations and limitations

Copy [defines.example.json](mobile_app/defines.example.json) to `mobile_app/defines.json` and use `flutter run --dart-define-from-file=defines.json` from the mobile directory. Supply only trusted HTTPS origins and feature flags. Server variables are listed in [the environment example](admin_dashboard/.env.example). Leave unused integrations disabled.

| Integration | Status |
| --- | --- |
| [Razorpay](admin_dashboard/PAYMENTS.md) | Test-mode implementation. Activation is pending PAN verification. Simulated checkout does not charge a card or collect money. |
| [Firebase Cloud Messaging](admin_dashboard/PUSH_SETUP.md) | Registration, token cleanup and dispatch paths are implemented. Actual device delivery remains unverified. |
| [EmailJS and TextBee](admin_dashboard/CONFIRMATIONS_SETUP.md) | Optional confirmations require provider configuration. Email requires a verified address. SMS requires a verified opt-in and an Android SIM gateway. Live delivery is unverified and carrier charges may apply. |
| Instagram automation | Intentionally omitted. |

- Internet access is required for Firebase. The map is optional and address-only checkout remains available.
- An order can contain up to eight distinct products. Stock is checked when ordering. No inventory reservation, automatic deduction or technician dispatch occurs.
- The dashboard revenue metric sums delivered merchandise subtotals. It does not measure settled funds.
- Notifications are best effort. The application has no durable retry queue. Summary statistics and pagination run in the browser, which limits scalability.
- The project is designed around Firebase Spark. Monitor resource usage and third-party limits. No billing upgrade is required for the local emulator suite.
