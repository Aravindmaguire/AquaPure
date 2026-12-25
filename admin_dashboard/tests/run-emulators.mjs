import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import { existsSync } from "node:fs";
import { delimiter } from "node:path";
const cwd = fileURLToPath(new URL("../../mobile_app/", import.meta.url));
const jbr = "C:/Program Files/Android/Android Studio/jbr/bin";
if (existsSync(jbr)) process.env.PATH = jbr + delimiter + process.env.PATH;
const browser = process.argv.includes("--browser");
const script =
  "node tools/seed.mjs --emulator && node tools/rules.test.mjs && node tools/admin.rules.mjs && node ../admin_dashboard/tests/payments.mjs && node ../admin_dashboard/tests/push.mjs && node ../admin_dashboard/tests/confirmations.mjs" +
  (browser ? " && node ../admin_dashboard/tests/browser.mjs" : "");
const result = spawnSync(
  process.execPath,
  [
    "tools/node_modules/firebase-tools/lib/bin/firebase.js",
    "emulators:exec",
    "--only",
    browser ? "firestore,auth" : "firestore",
    "--project",
    "demo-aquapure",
    script,
  ],
  { cwd, stdio: "inherit" },
);
if (result.error) throw result.error;
process.exitCode = result.status ?? 1;
