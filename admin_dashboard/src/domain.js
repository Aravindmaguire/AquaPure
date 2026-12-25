export function validPin({ latitude, longitude }) {
  return (
    Number.isFinite(latitude) &&
    Math.abs(latitude) <= 90 &&
    Number.isFinite(longitude) &&
    Math.abs(longitude) <= 180
  );
}

export const stages = {
  orders: ["requested", "confirmed", "processing", "dispatched", "delivered"],
  bookings: ["requested", "scheduled", "technicianAssigned", "completed"],
};
export const categories = {
  waterPurifiers: "Water purifiers",
  waterDispensers: "Water dispensers",
  waterPumps: "Water pumps",
  filters: "Filters",
  spareParts: "Spare parts",
};
export const serviceNames = {
  roService: "RO service",
  installation: "Installation",
  filterReplacement: "Filter replacement",
  repair: "Repair",
  amcRenewal: "AMC renewal",
};
export const label = (s) =>
  s
    ? s[0].toUpperCase() +
      s.slice(1).replace(/[A-Z]/g, (c) => " " + c.toLowerCase())
    : "—";
export const money = (n) =>
  new Intl.NumberFormat("en-IN", {
    style: "currency",
    currency: "INR",
    maximumFractionDigits: 2,
    minimumFractionDigits: 0,
  }).format(n);
export const date = (ms, year = true) =>
  ms
    ? new Date(ms).toLocaleDateString("en-IN", {
        day: "numeric",
        month: "short",
        year: year ? "numeric" : undefined,
        timeZone: "Asia/Kolkata",
      })
    : "—";
export const dayKey = (ms) => Math.floor((ms + 19800000) / 86400000);
export const dealer = (u) =>
  u.role === "dealer" && u.dealerStatus === "approved";
export const nextStage = (type, status) => {
  const i = stages[type].indexOf(status);
  return i < 0 ? null : stages[type][i + 1];
};
export function amounts(order) {
  const subtotal = order.items.reduce(
    (n, p) => n + p.quantity * p.unitPriceInr,
    0,
  );
  const gst = Math.round(subtotal * 0.18);
  const shipping =
    subtotal >= (order.roleAtOrder === "dealer" ? 15000 : 2500) ? 0 : 149;
  return { subtotal, gst, shipping, total: subtotal + gst + shipping };
}
export function stats({ orders, users, bookings }) {
  const dealers = users.filter(dealer).length;
  return {
    orders: orders.length,
    customers: users.length - dealers,
    dealers,
    bookings: bookings.length,
    revenue: orders
      .filter((o) => o.status === "delivered")
      .reduce((n, o) => n + amounts(o).subtotal, 0),
  };
}
export function timeline(orders, count, now = Date.now()) {
  const start = dayKey(now) - count + 1;
  const days = Array.from({ length: count }, (_, i) => ({
    day: date((start + i) * 86400000, false),
    value: 0,
  }));
  for (const order of orders) {
    const i = dayKey(order.created) - start;
    if (days[i]) days[i].value++;
  }
  return days;
}
export function productPatch(fields) {
  const name = fields.name.trim(),
    description = fields.description.trim();
  const retailPriceInr = Number(fields.retailPriceInr),
    wholesalePriceInr = Number(fields.wholesalePriceInr),
    stockQuantity = Number(fields.stockQuantity);
  if (!name || name.length > 180 || !description || description.length > 3000)
    throw Error(
      "Enter a product name and description within the character limits.",
    );
  if (!(
    wholesalePriceInr > 0 &&
    retailPriceInr > wholesalePriceInr &&
    retailPriceInr <= 1e8
  ))
    throw Error("Retail price must exceed a positive wholesale price.");
  if (
    String(fields.stockQuantity).trim() === "" ||
    !Number.isInteger(stockQuantity) ||
    stockQuantity < 0 ||
    stockQuantity > 1e6
  )
    throw Error("Enter a whole stock count between 0 and 1,000,000.");
  const retail = { name, description, retailPriceInr, stockQuantity };
  return { retail, wholesale: { ...retail, wholesalePriceInr } };
}

export function paymentLabel(order) {
  const p = order.payment;
  if (order.isSimulated === true) return "Simulated";
  if (
    p?.provider === "razorpay" &&
    p.mode === "test" &&
    p.status === "verified" &&
    p.currency === "INR" &&
    p.paymentId &&
    p.orderId &&
    p.amountPaise === Math.round(amounts(order).total * 100)
  )
    return "Verified · test";
  return "Unverified";
}
