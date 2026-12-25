# AquaPure admin console

Standalone React + Vite client for the existing `aquapure-3c9ed` Firebase project. The Flutter application remains in the sibling `mobile_app` directory. Dashboard sign-in and management use Email/Password Authentication and Cloud Firestore. See [the project guide](../README.md) for optional Vercel integrations. Commands below assume each example starts at the repository root.

## 1. Register the web app

1. Open [AquaPure project settings](https://console.firebase.google.com/project/aquapure-3c9ed/settings/general). Under **Your apps**, choose **Add app → Web (</>)**. Use an existing AquaPure web registration if one is already available.
2. Enter **AquaPure Admin**. Leave Firebase Hosting unchecked and choose **Register app**.
3. Select the SDK configuration snippet. Copy the web values below. The Android application ID cannot substitute for the web app ID.
4. In PowerShell, create your local file once.

```powershell
Set-Location .\admin_dashboard
Copy-Item .env.example .env.local
```

Edit `.env.local` using the web registration. The corresponding names are:

| Vite variable | Web configuration field |
| --- | --- |
| VITE_FIREBASE_API_KEY | apiKey |
| VITE_FIREBASE_AUTH_DOMAIN | authDomain |
| VITE_FIREBASE_PROJECT_ID | projectId, exactly aquapure-3c9ed |
| VITE_FIREBASE_APP_ID | appId, containing :web: |
| VITE_FIREBASE_MESSAGING_SENDER_ID | messagingSenderId |

Vite embeds these browser settings in the public bundle. Never add an administrator password, service account JSON or private key to these settings. Restart Vite after changes. Missing configuration shows a setup notice and blocks login. See [Firebase web setup](https://firebase.google.com/docs/web/setup).

## 2. Publish the shared rules

Open [Cloud Firestore](https://console.firebase.google.com/project/aquapure-3c9ed/firestore), select the **(default)** database, then **Rules**. Compare the published rules with [the full updated file](../mobile_app/firestore.rules). Preserve any unrelated live edits, then paste the complete updated rules and click **Publish**. Do not switch to test mode. No second rules file is needed. Do not re-seed the catalog.

Alternatively, from the existing Flutter project with its Node tools installed:

```powershell
Set-Location .\mobile_app
.\tools\node_modules\.bin\firebase.cmd login
.\tools\node_modules\.bin\firebase.cmd deploy --only firestore:rules --project aquapure-3c9ed
```

These rules retain customer ownership, registration, dealer pricing and order validation. Admin [collection group queries](https://firebase.google.com/docs/firestore/security/rules-query#collection_group_queries_and_security_rules) read all collections named orders and bookings, so reserve those names for the AquaPure records. No additional composite indexes are used.

## 3. Provision the first administrator

1. In [Authentication → Users](https://console.firebase.google.com/project/aquapure-3c9ed/authentication/users), create a dedicated staff account with **Add user**, a controlled email address and a strong unique password. Email/Password must remain enabled. If the address is already registered, verify ownership before granting any access.
2. Copy the Authentication **UID** exactly. In Firestore **Data**, create a top-level collection named `admins`.
3. Create a document with the UID as the **document ID**. Use the field `active`, type **boolean**, value **true**. Save. No customer profile or role edit is needed.
4. To revoke access set `active` to boolean **false** or remove that document. Disable the Auth user too if appropriate. The dashboard listens for removal and signs out. Only a trusted Firebase project operator can change this allowlist. No client, including a signed-in admin, has write access to it.

A public signup, email pattern, browser flag or `users.role` value cannot grant console access. The UI checks the allowlist against the server before starting listeners. Firestore rules separately enforce authorization on each request. Admin sign-in persists for the browser tab session. Use Sign out on shared devices.

## 4. Run locally

Use Node.js 24 and npm. Install dependencies with `npm ci` in the dashboard directory before the first run.

```powershell
Set-Location .\admin_dashboard
npm run dev
```

Open the address Vite prints, usually http://localhost:5173. In Authentication → Settings → Authorized domains, add `localhost` for local development if needed. If the web API key has referrer restrictions, allow the precise local and deployed origins. Use a dedicated test account for any live checks. Changes made after real sign-in use production data.

## 5. Vercel

For a permitted personal/non-commercial demo, import the repository, choose `admin_dashboard` as the root directory and Vite as the framework. If the dashboard is its own repository, use the repository root. Vercel should use `npm run build` and `dist`. The included vercel.json sets these defaults and security headers. Add the same five web variables to the deployment environment and redeploy. Add the final hostname to Firebase Authentication authorized domains. Use the default Firebase auth domain specified in the template or adjust the frame allowlist if you use a custom auth domain.

[Vercel Hobby terms](https://vercel.com/legal/terms) restrict use to personal or non-commercial purposes. Do not assume a commercial store qualifies. The assignment dashboard is available at [AquaPure Admin](https://aquapure-admin-pi.vercel.app).

## Operating model

- Orders advance from requested to confirmed, processing, dispatched and delivered. Service requests advance from requested to scheduled, technicianAssigned and completed. Only the next status may be written. Owner, pricing, timestamps and other details are protected.
- Dealers lists applications. Review pending applications before approving or rejecting. Approval writes role dealer and dealerStatus approved together. Rejection retains customer access. Reversing a decision requires a trusted operator. No self-approval.
- Products edits existing names, descriptions, stock, retail prices and wholesale prices. A transaction checks both copies for changes. Rules use [getAfter](https://firebase.google.com/docs/firestore/manage-data/transactions#data_validation_for_atomic_operations) to validate the committed pair. Product identifiers, image paths and categories remain fixed for Flutter compatibility. Reopen the mobile catalog after changes. Existing carts may have stale prices. No automatic inventory deduction.
- Customers counts retail profiles, including pending and rejected dealers. Approved dealers are counted separately. Service requests and orders include all statuses. Simulated revenue sums delivered merchandise at the saved unit prices, excluding GST and shipping. It is not money collected. Order details match Flutter rounding, 18% GST and shipping thresholds. The chart groups order creation dates in India time.
- Orders, service bookings and profiles use live listeners. Catalog records load when Products opens. Statistics and pagination are computed in the browser from the full collections. Monitor Firestore usage on Spark as history grows.

## Validation

```powershell
npm test
npm run build
npm run test:rules
npm run test:browser
```

The last two commands run isolated local Firebase emulators using the existing tools in `../mobile_app/tools`. For a fresh workspace install them with `npm ci --prefix ../mobile_app/tools --ignore-scripts`. A Java runtime is needed. The runner recognizes the Android Studio JBR on this machine. The browser test also needs installed Chrome, or set BROWSER_CHANNEL to msedge. Local ports 8181, 9099 and 5187 must be available. The browser suite includes the rules suite, creates disposable emulator-only data, tests administrator and non-admin access, and checks desktop and mobile layouts. The demo project ID is a local emulator namespace. No cloud project is created.
