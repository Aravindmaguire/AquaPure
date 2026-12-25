import { createRequire } from "node:module";
import { fileURLToPath } from "node:url";
import { mkdirSync } from "node:fs";
import assert from "node:assert/strict";
import { chromium } from "playwright-core";
import { createServer } from "vite";
assert.equal(process.env.FIRESTORE_EMULATOR_HOST, "127.0.0.1:8181");
assert.equal(process.env.FIREBASE_AUTH_EMULATOR_HOST, "127.0.0.1:9099");
const root = fileURLToPath(new URL("../", import.meta.url));
process.chdir(root);
mkdirSync(".local-tests", { recursive: true });
const require = createRequire(
  new URL("../../mobile_app/tools/package.json", import.meta.url),
);
const { initializeApp, deleteApp } = require("firebase-admin/app");
const { getAuth } = require("firebase-admin/auth");
const { getFirestore, Timestamp } = require("firebase-admin/firestore");
const app = initializeApp({ projectId: "demo-aquapure" });
const db = getFirestore(app);
process.env.VITE_LOCAL_TEST = "true";
const server = await createServer({
  root,
  server: { host: "127.0.0.1", port: 5187, strictPort: true },
});
let browser, page;
try {
  await server.listen();
  const password = "test-only-123";
  for (const uid of ["staff", "outsider"])
    await getAuth(app).createUser({
      uid,
      email: uid + "@example.com",
      password,
    });
  const grant = db.doc("admins/staff");
  await grant.set({ active: true });
  const user = await db.doc("users/applicant").get();
  const order = (await db.doc("users/alice/orders/first").get()).data();
  const booking = (await db.doc("users/alice/bookings/visit").get()).data();
  const put = (id, fields) =>
    db
      .doc("users/alice/orders/" + id)
      .set({ ...order, id, createdAt: Timestamp.now(), ...fields });
  await db.doc("users/alice").update({
    name: "Ananya Rao",
    email: "ananya@example.com",
    role: "customer",
  });
  await db.doc("users/bob").update({ name: "Kabir Shah" });
  for (const id of ["review1", "review2"])
    await db.doc("users/" + id).set({
      ...user.data(),
      id,
      role: "customer",
      dealerStatus: "pending",
      name: "Kiran Patel",
      businessName: "Aqua Supply " + id,
    });
  await db
    .doc("users/alice/bookings/upcoming")
    .set({ ...booking, id: "upcoming", status: "requested" });
  for (let i = 0; i < 14; i++) {
    if (i === 4 || i === 9) continue;
    for (let j = 0; j < ((i * 7) % 5) + 1; j++) {
      const id = "AP" + (620000 + i * 10 + j);
      await put(id, {
        createdAt: Timestamp.fromMillis(
          Date.now() - (13 - i) * 86400000 - j * 60000,
        ),
        items: order.items.slice(0, 1),
        productIds: order.productIds.slice(0, 1),
        status: [
          "requested",
          "dispatched",
          "confirmed",
          "processing",
          "delivered",
        ][j],
      });
    }
  }
  browser = await chromium.launch({
    channel: process.env.BROWSER_CHANNEL || "chrome",
    headless: true,
  });
  page = await browser.newPage({ viewport: { width: 1440, height: 1000 } });
  page.setDefaultTimeout(12000);
  const errors = [];
  page.on("pageerror", (err) => {
    errors.push(err.message);
    console.error("page error", err.message);
  });
  page.on("console", (msg) => {
    if (msg.type() === "error") console.log(msg.text().slice(0, 200));
  });
  const click = (name) =>
    page.getByRole("button", { name, exact: true }).click();
  const shot = (name) =>
    page.screenshot({ path: ".local-tests/" + name + ".png", fullPage: true });
  const see = (text) => page.getByText(text, { exact: true }).first().waitFor();
  async function login(email) {
    await page.locator("input[name=email]").fill(email + "@example.com");
    await page.locator("input[name=password]").fill(password);
    await click("Sign in");
  }
  await page.goto("http://127.0.0.1:5187");
  await see("Admin sign in");
  await page.evaluate(() => document.fonts.ready);
  await shot("login");
  await login("outsider");
  await page.getByRole("alert").waitFor();
  assert.match(
    await page.getByRole("alert").innerText(),
    /Administrator access/,
  );
  await login("staff");
  await see("Recent orders");
  await put("AP999999", {
    latitude: 13.08,
    longitude: 80.27,
    status: "requested",
  });
  await see("#AP999999");
  await shot("dashboard");
  await click("Order details AP999999");
  assert.equal(
    await page.getByRole("link", { name: "Open in Maps" }).getAttribute("href"),
    "https://www.google.com/maps/search/?api=1&query=13.08%2C80.27",
  );
  await click("Mark confirmed");
  await see("Status updated");
  assert.equal(
    (await db.doc("users/alice/orders/AP999999").get()).data().status,
    "confirmed",
  );
  await click("Orders");
  await page.getByRole("searchbox").fill("pay_customer");
  await see("Verified · test");
  await page.locator("tbody tr").first().click();
  await see("pay_customer");
  await see("order_demo1");
  await page.locator("dialog .icon").click();
  await page.getByRole("searchbox").fill("AP999999");
  await page.getByLabel("Filter records").selectOption("confirmed");
  await see("1–1 of 1");
  await page.locator("nav button").filter({ hasText: "Dealers" }).click();
  await click("Dealer application review1");
  await click("Approve");
  await see("Application approved");
  assert.equal((await db.doc("users/review1").get()).data().role, "dealer");
  await click("Dealer application review2");
  await click("Reject");
  await see("Application rejected");
  await click("Service bookings");
  await click("Service request upcoming");
  await click("Mark scheduled");
  await see("Status updated");
  assert.equal(
    (await db.doc("users/alice/bookings/upcoming").get()).data().status,
    "scheduled",
  );
  await click("Products");
  await click("Edit product AQ-PUR-001");
  await page.locator("[name=stockQuantity]").fill("39");
  await click("Save changes");
  await see("Catalog saved");
  for (const col of ["products", "dealerProducts"])
    assert.equal(
      (await db.doc(col + "/AQ-PUR-001").get()).data().stockQuantity,
      39,
    );
  await page.getByRole("searchbox").fill("AQ-PUR-001");
  await see("1–1 of 1");
  await page.getByLabel("Filter records").selectOption("filters");
  await see("No matching records");
  await click("Clear filters");
  await page.setViewportSize({ width: 390, height: 844 });
  assert(
    await page.evaluate(
      () => document.documentElement.scrollWidth <= innerWidth,
    ),
  );
  await click("Open navigation");
  await click("Overview");
  await see("Recent orders");
  await shot("mobile");
  assert(
    await page.evaluate(
      () => document.documentElement.scrollWidth <= innerWidth,
    ),
  );
  await click("Open navigation");
  await click("Sign out");
  await see("Admin sign in");
  await login("staff");
  await see("Recent orders");
  await grant.update({ active: false });
  await see("Admin sign in");
  assert.equal(await page.locator("table").count(), 0);
  assert.deepEqual(errors, []);
  console.log(
    "Browser tests passed: non-admin denial, login, realtime order, status writes, approve/reject, catalog, search, filters, mobile navigation, access revocation.",
  );
} catch (err) {
  if (page) {
    console.error((await page.locator("body").innerText()).slice(0, 500));
    await page.screenshot({ path: ".local-tests/error.png" });
  }
  throw err;
} finally {
  await browser?.close();
  await server.close();
  await deleteApp(app);
}
