# AquaPure order and service confirmations

The application uses a separate HTTPS request after the mobile app saves a simulated order or booking, or receives a verified test order ID. This works independently of push and Razorpay. No Firebase Functions, billing upgrade, new indexes or rule publication are required with the current default-deny rules. No provider is enabled by default.

## 1. Set up the existing backend

Use the existing Vercel project with `admin_dashboard` as its root. In **Settings → Environment Variables**, choose Production. Keep all values below server-only, with sensitive values marked sensitive. Never prefix them with VITE_, use them in Dart defines, put them in the repository or send them through chat.

Reuse `FIREBASE_ADMIN_CLIENT_EMAIL` and `FIREBASE_ADMIN_PRIVATE_KEY` for project `aquapure-3c9ed`. If absent, follow steps 2–4 of [the backend setup](PUSH_SETUP.md). This endpoint needs Cloud Datastore User and Firebase Authentication Viewer or equivalent access. It does not require a messaging permission. Preserve the existing push variables. Leave the Razorpay settings unchanged.

## 2. EmailJS

1. Open the [EmailJS dashboard](https://dashboard.emailjs.com/) and verify your account. Choose the [free tier](https://www.emailjs.com/pricing/). Check the current limits before testing.
2. Under **Email Services → Add New Service**, connect an authorized sender mailbox. Complete provider authorization. Save the Service ID as `EMAILJS_SERVICE_ID`.
3. Under **Email Templates → Create New Template**, use the following values. Keep the sender fixed to the connected account, with no CC, BCC, auto-reply or attachments. Do not enable a browser CAPTCHA for this server template.
   - To Email — `{{to_email}}`
   - From Name — `AquaPure`
   - Subject — `AquaPure | Request received`
   - Content — `{{message}}`
4. Save the template. Set `EMAILJS_TEMPLATE_ID` to its template ID. Under **Account → General**, copy the public and private keys into `EMAILJS_PUBLIC_KEY` and `EMAILJS_PRIVATE_KEY`.
5. Under **Account → Security**, allow API requests from non-browser applications and enable private-key authorization. This implementation requires both keys. If these options require payment or mandatory business verification for your account, leave the channel off. See [EmailJS Node setup](https://github.com/emailjs-com/emailjs-nodejs) and [REST send](https://www.emailjs.com/docs/rest-api/send/).
6. Set `EMAILJS_ENABLED=true` only when ready. In the configured Android app, open Profile → Verify email. Follow the Firebase link before placing the order or booking. Sign back in if the verification link changes your session. Already verified accounts need no further action. Only the verified Firebase Authentication email is used.

## 3. TextBee

1. Check the [free tier](https://textbee.dev/pricing), your SIM plan, recipient consent and applicable messaging requirements. The gateway uses your Android SIM, so the recipient sees the SIM number and your carrier may charge. Leave SMS disabled if payment or unresolved verification is required.
2. Sign up at [TextBee](https://app.textbee.dev/), verify your email and install the TextBee Android gateway app on an authorized phone with a working SIM. Follow [device registration](https://textbee.dev/docs/) to pair the phone, grant SMS access to TextBee and ensure the device is enabled and online. The AquaPure app itself does not require SMS permissions.
3. In Devices, copy the chosen device ID to `TEXTBEE_DEVICE_ID`. Create an API key for sending and store it as `TEXTBEE_API_KEY`. The backend explicitly selects that device. See the [send API](https://textbee.dev/docs/sending-sms/sending-sms).
4. For each consenting recipient, verify the phone number independently with the account holder and keep a consent record. In Firebase Console → Authentication → Users copy their UID. In Firestore → Data create collection `notificationContacts`, document ID **exactly the UID**, with these fields.

| Field | Firestore type | Value |
|---|---|---|
| phone | string | Verified international number including + and country code, digits only after + |
| phoneVerified | boolean | true only after checking ownership |
| smsOptIn | boolean | true only with explicit consent |

Only a trusted operator may provision contacts. Do not copy unverified booking or profile numbers. Set smsOptIn to false promptly on withdrawal or STOP. Recheck ownership before changing a number. There is no automated OTP or STOP processor.

5. Set `TEXTBEE_ENABLED=true` when ready. For a disabled channel omit its enabled flag or set it to false.

## 4. Deploy and install

Deploy the updated dashboard including `api` and `server` to Vercel Production. Redeploy after changing variables. Use only your trusted production origin since the app sends Firebase ID tokens there. Replace the placeholder in PowerShell.

```powershell
Set-Location D:\Califnco\mobile_app
$origin = 'https://YOUR-PROJECT.vercel.app'
curl.exe -i -X POST "$origin/api/confirmations" -H "Content-Type: application/json" -d "{}"
```

Expect HTTP 401 with sign_in_required. A web login page or 404 means the function is unavailable to the app. Vite alone does not run the API.

```powershell
flutter pub get
flutter build apk --debug --dart-define="CONFIRMATION_API_ORIGIN=$origin" --dart-define=ENABLE_EMAIL_VERIFICATION=true --dart-define="PUSH_API_ORIGIN=$origin"
adb install -r build\app\outputs\flutter-apk\app-debug.apk
```

Omit the push define if push is not configured, or retain your existing push origin. For SMS only omit ENABLE_EMAIL_VERIFICATION. Leave the payment origin unset while using simulated checkout. You can disable either provider via its Vercel flag and redeploy without rebuilding Android.

## 5. Verify and troubleshoot

Use a consenting test account and create one simulated order and one service booking a few seconds apart. Repeat with a dealer as needed. Check order and booking history, the actual inbox and phone, EmailJS history and TextBee delivery status. Check a different account receives nothing. Test SMS opt-out. Do not use real orders for repeated test sends.

Firestore `confirmationEvents` holds one hashed record per channel per source document. `reserved` means claimed, `accepted` means provider acknowledgment, `rejected` means HTTP failure, and `unknown` includes ambiguous timeouts. No state proves actual delivery. Never delete a reservation just to retry a timeout. An HTTP 200 is also returned for disabled, unverified, expired, quota-limited and duplicate requests. No event appears for skipped sends.

The server accepts existing owned records up to 15 minutes old. Limits are five attempts per user per channel per UTC day, 200 email attempts per UTC month, 50 SMS attempts per UTC day and 300 SMS attempts per UTC month. These counters in `confirmationLimits` cannot account for other applications, provider billing periods or SIM charges. EmailJS limits sends to one per second. Bursts can fail. Notifications are best effort with no background retry queue. Closing the app before dispatch, network failures or direct Firestore edits can omit notifications. The checkout and booking remain saved.
