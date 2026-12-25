import test from "node:test";
import assert from "node:assert/strict";
import {
  amounts,
  stats,
  timeline,
  productPatch,
  nextStage,
} from "../src/domain.js";
function order(price, roleAtOrder = "customer") {
  return {
    roleAtOrder,
    items: [{ unitPriceInr: price, quantity: 1 }],
    status: "delivered",
  };
}
test("Flutter GST rounding and shipping thresholds", () => {
  assert.equal(amounts(order(18490)).total, 21818);
  assert.equal(amounts(order(25)).gst, 5);
  assert.equal(amounts(order(2499)).shipping, 149);
  assert.equal(amounts(order(2500)).shipping, 0);
  assert.equal(amounts(order(14999, "dealer")).shipping, 149);
  assert.equal(amounts(order(15000, "dealer")).shipping, 0);
});
test("delivered simulated merchandise only, pending applicants counted once", () => {
  assert.deepEqual(
    stats({
      orders: [order(900), { ...order(500), status: "requested" }],
      users: [
        { role: "dealer", dealerStatus: "approved" },
        { role: "customer", dealerStatus: "pending" },
      ],
      bookings: [{}],
    }),
    { orders: 2, revenue: 900, customers: 1, dealers: 1, bookings: 1 },
  );
});
test("chart boundaries use Indian calendar days", () => {
  const now = Date.parse("2026-01-01T18:30:00Z");
  assert.deepEqual(
    timeline([{ created: now }, { created: now - 1 }], 2, now).map(
      (d) => d.value,
    ),
    [1, 1],
  );
});
test("catalog patch preserves protected fields and excludes wholesale from retail", () => {
  const p = {
    name: "Filter",
    description: "RO",
    stockQuantity: "5",
    retailPriceInr: 199,
    wholesalePriceInr: 109,
    id: "changed",
  };
  const pair = productPatch(p);
  assert.equal(pair.retail.stockQuantity, 5);
  assert.equal(pair.retail.wholesalePriceInr, undefined);
  assert.equal(pair.wholesale.id, undefined);
  assert.throws(() => productPatch({ ...p, stockQuantity: "2.1" }));
  assert.throws(() => productPatch({ ...p, wholesalePriceInr: 199 }));
});
test("only valid status successors are offered", () => {
  assert.equal(nextStage("orders", "requested"), "confirmed");
  assert.equal(nextStage("bookings", "scheduled"), "technicianAssigned");
  assert.equal(nextStage("orders", "delivered"), undefined);
  assert.equal(nextStage("orders", "invalid"), null);
});
