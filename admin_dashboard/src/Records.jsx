import { validPin } from "./domain.js";
import { useEffect, useRef, useState } from "react";
import {
  Search,
  ChevronRight,
  ChevronLeft,
  Inbox,
  X,
  ArrowRight,
  Check,
} from "lucide-react";
import { advance, review, editProduct } from "./firebase";
import {
  money,
  amounts,
  paymentLabel,
  label,
  date,
  stages,
  serviceNames,
  categories,
  nextStage,
} from "./domain";
const titles = {
  orders: "Order details",
  bookings: "Service request",
  dealers: "Dealer application",
  products: "Edit product",
};
const columns = {
  orders: ["Order", "Customer", "Placed", "Total", "Status"],
  bookings: ["Service", "Customer", "Visit date", "Time slot", "Status"],
  dealers: ["Business", "Applicant", "City", "GST number", "Decision"],
  products: ["Product", "Category", "Retail", "Wholesale", "In stock"],
};
const statuses = {
  ...stages,
  dealers: ["pending", "approved", "rejected"],
  products: Object.keys(categories),
};
const time = (v) => v?.toMillis();
const picture = (path) =>
  /^assets\/images\/products\/[\w-]+\.(png|jpg)$/.test(path)
    ? "/" + path
    : "/drop.svg";
function Badge({ value }) {
  return <span className={"badge " + value}>{label(value)}</span>;
}
function person(row, people) {
  return (
    people.get(row.userId) || { name: "Unknown account", email: row.userId }
  );
}
function cells(type, row, people) {
  const user = person(row, people);
  const identity = (
    <>
      <b>{user.name}</b>
      <small>{user.email}</small>
    </>
  );
  switch (type) {
    case "orders":
      return [
        <b className="orderid">#{row.id.slice(-8)}</b>,
        identity,
        date(row.created),
        <>
          <b>{money(amounts(row).total)}</b>
          <small
            className={
              paymentLabel(row) === "Verified · test" ? "verified" : ""
            }
          >
            {paymentLabel(row)}
          </small>
        </>,
        <Badge value={row.status} />,
      ];
    case "dealers":
      return [
        <b>{row.businessName}</b>,
        <>
          <b>{row.name}</b>
          <small>{row.email}</small>
        </>,
        row.city,
        row.gstNumber || "—",
        <Badge value={row.dealerStatus} />,
      ];
    case "bookings":
      return [
        <>
          <b>{serviceNames[row.serviceType]}</b>
          <small>{row.productModel}</small>
        </>,
        identity,
        date(time(row.preferredDate)),
        row.timeSlot,
        <Badge value={row.status} />,
      ];
    case "products":
      return [
        <div className="item">
          <img src={picture(row.imagePath)} alt="" />
          <div>
            <b>{row.name}</b>
            <small>{row.sku}</small>
          </div>
        </div>,
        categories[row.category],
        money(row.retailPriceInr),
        money(row.wholesalePriceInr),
        <span className={row.stockQuantity <= 10 ? "low" : ""}>
          {row.stockQuantity} units
        </span>,
      ];
  }
}
export function Records({
  type,
  data,
  open,
  compact = false,
  initialFilter = "all",
}) {
  const [query, setQuery] = useState(""),
    [filter, setFilter] = useState(initialFilter),
    [page, setPage] = useState(0);
  const people = new Map(data.users.map((u) => [u.id, u]));
  const source =
    type === "dealers"
      ? data.users
          .filter((u) => statuses.dealers.includes(u.dealerStatus))
          .sort(
            (a, b) =>
              statuses.dealers.indexOf(a.dealerStatus) -
              statuses.dealers.indexOf(b.dealerStatus),
          )
      : data[type];
  const term = query.trim().toLowerCase();
  const result = source.filter((r) => {
    const status =
      type === "products"
        ? r.category
        : type === "dealers"
          ? r.dealerStatus
          : r.status;
    if (filter !== "all" && status !== filter) return false;
    if (!term) return true;
    const user = person(r, people);
    return [
      r.id,
      "#" + r.id.slice(-8),
      r.name,
      r.email,
      r.sku,
      r.businessName,
      r.phone,
      r.city,
      r.gstNumber,
      r.payment?.paymentId,
      r.payment?.orderId,
      r.productModel,
      r.userId,
      user.name,
      user.email,
      serviceNames[r.serviceType],
      categories[r.category],
      ...(r.items?.map((i) => i.productName) ?? []),
    ]
      .join(" ")
      .toLowerCase()
      .includes(term);
  });
  const size = compact ? 5 : 10;
  const index = Math.min(
      page,
      Math.max(0, Math.ceil(result.length / size) - 1),
    ),
    start = index * size;
  return (
    <>
      {!compact && (
        <div className="filters">
          <div className="input">
            <Search />
            <input
              type="search"
              aria-label="Search records"
              placeholder={
                type === "products"
                  ? "Search name, SKU or product ID"
                  : type === "orders"
                    ? "Search order, product or customer"
                    : "Search name, email or reference"
              }
              value={query}
              onChange={(e) => {
                setQuery(e.target.value);
                setPage(0);
              }}
            />
          </div>
          <select
            aria-label="Filter records"
            value={filter}
            onChange={(e) => {
              setFilter(e.target.value);
              setPage(0);
            }}
          >
            <option value="all">
              {type === "products" ? "All categories" : "All statuses"}
            </option>
            {statuses[type].map((s) => (
              <option key={s} value={s}>
                {categories[s] || label(s)}
              </option>
            ))}
          </select>
        </div>
      )}
      {result.length ? (
        <>
          <div className="scroll">
            <table>
              <thead>
                <tr>
                  {columns[type].map((col) => (
                    <th key={col}>{col}</th>
                  ))}
                  <th aria-label="Open" />
                </tr>
              </thead>
              <tbody>
                {result.slice(start, start + size).map((row) => (
                  <tr key={row.path} onClick={() => open(type, row)}>
                    {cells(type, row, people).map((cell, i) => (
                      <td data-label={columns[type][i]} key={i}>
                        {cell}
                      </td>
                    ))}
                    <td>
                      <button
                        className="icon"
                        aria-label={titles[type] + " " + row.id}
                      >
                        <ChevronRight />
                      </button>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
          {!compact && (
            <div className="pager">
              <span>
                {start + 1}–{Math.min(start + size, result.length)} of{" "}
                {result.length}
              </span>
              <button
                className="icon"
                aria-label="Previous page"
                onClick={() => setPage(index - 1)}
                disabled={!index}
              >
                <ChevronLeft />
              </button>
              <button
                className="icon"
                aria-label="Next page"
                onClick={() => setPage(index + 1)}
                disabled={start + size >= result.length}
              >
                <ChevronRight />
              </button>
            </div>
          )}
        </>
      ) : (
        <div className="empty">
          <Inbox />
          <h3>
            {term || filter !== "all"
              ? "No matching records"
              : "No records yet"}
          </h3>
          {(term || filter !== "all") && (
            <button
              className="link"
              onClick={() => {
                setQuery("");
                setFilter("all");
                setPage(0);
              }}
            >
              Clear filters
            </button>
          )}
        </div>
      )}
    </>
  );
}
function Fields({ values }) {
  return (
    <dl>
      {Object.entries(values).map(([k, v]) => (
        <div key={k}>
          <dt>{k}</dt>
          <dd>{v || "—"}</dd>
        </div>
      ))}
    </dl>
  );
}
function ProductForm({ row }) {
  return (
    <>
      <div className="item large">
        <img src={picture(row.imagePath)} alt="" />
        <div>
          <b>{row.sku}</b>
          <small>
            {categories[row.category]} · {row.id}
          </small>
        </div>
      </div>
      <label>
        Product name
        <input name="name" defaultValue={row.name} required maxLength={180} />
      </label>
      <label>
        Description
        <textarea
          name="description"
          defaultValue={row.description}
          required
          maxLength={3000}
          rows={4}
        />
      </label>
      <div className="prices">
        {[
          ["retailPriceInr", "Retail (₹)"],
          ["wholesalePriceInr", "Wholesale (₹)"],
          ["stockQuantity", "Stock"],
        ].map(([key, title]) => (
          <label key={key}>
            {title}
            <input
              name={key}
              required
              type="number"
              step={key === "stockQuantity" ? 1 : "any"}
              min={key === "stockQuantity" ? 0 : 0.01}
              defaultValue={row[key]}
            />
          </label>
        ))}
      </div>
      <p>Saving updates both retail and dealer catalogs.</p>
    </>
  );
}
function Order({ row }) {
  const totals = amounts(row);
  return (
    <>
      <h3>Order items</h3>
      {row.items.map((i) => (
        <div className="item orderline" key={i.productId}>
          <img src={picture(i.imagePath)} alt="" />
          <div>
            <b>{i.productName}</b>
            <small>
              {i.quantity} × {money(i.unitPriceInr)}
            </small>
          </div>
          <strong>{money(i.quantity * i.unitPriceInr)}</strong>
        </div>
      ))}
      <div className="sum">
        {Object.entries(totals).map(([key, n]) => (
          <div className="row" key={key}>
            <span>{key === "gst" ? "GST (18%)" : label(key)}</span>
            <b>{money(n)}</b>
          </div>
        ))}
      </div>
      <Fields
        values={{
          "Order type": label(row.roleAtOrder),
          Payment: row.paymentMethod,
          "Payment status": paymentLabel(row),
          ...(row.payment?.provider === "razorpay"
            ? {
                "Payment ID": row.payment.paymentId,
                "Razorpay order": row.payment.orderId,
                "Verified on": date(time(row.payment.verifiedAt)),
              }
            : {}),
          Delivery: row.deliveryAddress,
          ...(validPin(row)
            ? { Coordinates: [row.latitude, row.longitude].join(", ") }
            : {}),
          ...(validPin(row) || row.deliveryAddress
            ? {
                "Delivery map": (
                  <a
                    target="_blank"
                    rel="noopener noreferrer"
                    href={
                      "https://www.google.com/maps/search/?api=1&query=" +
                      encodeURIComponent(
                        validPin(row)
                          ? [row.latitude, row.longitude].join(",")
                          : row.deliveryAddress,
                      )
                    }
                  >
                    Open in Maps
                  </a>
                ),
              }
            : {}),
        }}
      />
    </>
  );
}
export function Details({ type, row, data, close, saved }) {
  const dialog = useRef(null),
    initial = useRef(row).current;
  const [busy, setBusy] = useState(false),
    [error, setError] = useState("");
  useEffect(() => {
    const el = dialog.current;
    el.showModal();
    return () => el.close();
  }, []);
  const user = data.users.find((u) => u.id === row.userId);
  const next = stages[type] && nextStage(type, row.status);
  async function save(e) {
    e.preventDefault();
    if (busy) return;
    const fields = Object.fromEntries(new FormData(e.currentTarget));
    const approve = e.nativeEvent.submitter?.value === "approve";
    setError("");
    setBusy(true);
    try {
      if (type === "products") await editProduct(initial, fields);
      else if (type === "dealers") await review(row, approve);
      else await advance(type, row);
      saved(
        type === "products"
          ? "Catalog saved"
          : type === "dealers"
            ? "Application " + (approve ? "approved" : "rejected")
            : "Status updated",
      );
    } catch (err) {
      setError(
        err.code
          ? "Update failed. Check your access and the latest record before retrying."
          : err.message,
      );
    } finally {
      setBusy(false);
    }
  }
  return (
    <dialog
      ref={dialog}
      aria-labelledby="detail-title"
      onCancel={(e) => {
        e.preventDefault();
        if (!busy) close();
      }}
    >
      <form onSubmit={save}>
        <div className="row sectionTitle">
          <h2 id="detail-title">{titles[type]}</h2>
          <button
            aria-label="Close"
            className="icon"
            type="button"
            disabled={busy}
            onClick={close}
          >
            <X />
          </button>
        </div>
        <div className="inside">
          {type === "products" ? (
            <ProductForm row={initial} />
          ) : (
            <>
              <div className="row reference">
                <small>#{row.id}</small>
                <Badge value={row.status || row.dealerStatus} />
              </div>
              {type === "dealers" ? (
                <>
                  <h3>{row.businessName}</h3>
                  <Fields
                    values={{
                      Applicant: row.name,
                      Email: row.email,
                      Phone: row.phone,
                      "GST number": row.gstNumber,
                      Address: row.address,
                      City: row.city,
                    }}
                  />
                  {row.dealerStatus === "pending" && (
                    <p>
                      Verify the business and applicant before granting
                      wholesale access.
                    </p>
                  )}
                </>
              ) : (
                <>
                  <Fields
                    values={{
                      Customer: user?.name,
                      Email: user?.email,
                      Phone: row.phone || user?.phone,
                      Submitted: date(row.created),
                    }}
                  />
                  {type === "orders" ? (
                    <Order row={row} />
                  ) : (
                    <Fields
                      values={{
                        Service: serviceNames[row.serviceType],
                        Product: row.productModel,
                        "Preferred date": date(time(row.preferredDate)),
                        Slot: row.timeSlot,
                        Address: row.address,
                        Notes: row.notes,
                      }}
                    />
                  )}
                </>
              )}
            </>
          )}
        </div>
        {error && (
          <div role="alert" className="warning">
            {error}
          </div>
        )}
        <div className="actions">
          <button
            type="button"
            className="secondary"
            disabled={busy}
            onClick={close}
          >
            Close
          </button>
          {type === "products" ? (
            <button className="primary" disabled={busy}>
              <Check />
              Save changes
            </button>
          ) : type === "dealers" && row.dealerStatus === "pending" ? (
            <>
              <button
                className="secondary danger"
                value="reject"
                disabled={busy}
              >
                Reject
              </button>
              <button className="primary" value="approve" disabled={busy}>
                Approve
              </button>
            </>
          ) : (
            next && (
              <button className="primary" disabled={busy}>
                Mark {label(next).toLowerCase()}
                <ArrowRight />
              </button>
            )
          )}
        </div>
      </form>
    </dialog>
  );
}
