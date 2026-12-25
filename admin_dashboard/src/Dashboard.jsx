import { useEffect, useState } from "react";
import {
  LayoutGrid,
  ShoppingBag,
  Store,
  Wrench,
  Package,
  UsersRound,
  IndianRupee,
  LogOut,
  Menu,
  ArrowRight,
  ChevronRight,
  CalendarDays,
  Inbox,
  ShieldCheck,
  CheckCircle2,
} from "lucide-react";
import { Brand, Loading } from "./Common";
import { listen } from "./firebase";
import { money, stats, timeline, date } from "./domain";
import { Records, Details } from "./Records";
const nav = {
  overview: ["Overview", LayoutGrid],
  orders: ["Orders", ShoppingBag],
  dealers: ["Dealers", Store],
  bookings: ["Service bookings", Wrench],
  products: ["Products", Package],
};
const metrics = [
  ["orders", "Orders", ShoppingBag],
  ["customers", "Customers", UsersRound],
  ["dealers", "Approved dealers", Store],
  ["revenue", "Simulated revenue", IndianRupee],
  ["bookings", "Service requests", Wrench],
];
function Trend({ orders }) {
  const [range, setRange] = useState(14);
  const days = timeline(orders, range),
    max = Math.ceil(Math.max(4, ...days.map((d) => d.value)) / 4) * 4;
  const pos = (i) => 30 + (i * 570) / (range - 1),
    y = (n) => 176 - (158 * n) / max;
  const line = days
    .map((d, i) => (i ? "L" : "M") + pos(i) + " " + y(d.value))
    .join(" ");
  const sum = days.reduce((n, d) => n + d.value, 0);
  return (
    <section className="panel trend">
      <div className="row">
        <h2>Order volume</h2>
        <select
          aria-label="Chart date range"
          value={range}
          onChange={(e) => setRange(+e.target.value)}
        >
          {[7, 14, 30].map((n) => (
            <option key={n} value={n}>
              Last {n} days
            </option>
          ))}
        </select>
      </div>
      <p>
        <b>{sum.toLocaleString("en-IN")}</b> {sum === 1 ? "order" : "orders"} in
        this period
      </p>
      <svg
        role="img"
        aria-label={sum + " orders in the last " + range + " days"}
        viewBox="0 0 625 207"
      >
        <defs>
          <linearGradient id="area" x1="0" x2="0" y1="0" y2="1">
            <stop stopColor="#09a5db" stopOpacity=".33" />
            <stop offset="1" stopColor="#09a5db" stopOpacity=".01" />
          </linearGradient>
        </defs>
        {[0, 1, 2, 3, 4].map((n) => (
          <g key={n}>
            <path
              d={"M30 " + y((n * max) / 4) + "h570"}
              stroke="#dde7f0"
              strokeDasharray="4 4"
            />
            <text x="1" y={y((n * max) / 4) + 4}>
              {(n * max) / 4}
            </text>
          </g>
        ))}
        <path d={line + " L600 176 L30 176Z"} fill="url(#area)" />
        <path
          d={line}
          fill="none"
          stroke="#028bce"
          strokeWidth="3"
          strokeLinejoin="round"
        />
        {days.map((d, i) => (
          <g key={i}>
            {(range < 30 || d.value > 0) && (
              <circle
                cx={pos(i)}
                cy={y(d.value)}
                r="4"
                fill="white"
                stroke="#028bce"
                strokeWidth="2"
              >
                <title>
                  {d.day} · {d.value} orders
                </title>
              </circle>
            )}
            {((i % (range === 7 ? 2 : range === 14 ? 3 : 6) === 0 &&
              i < range - (range === 7 ? 1 : 3)) ||
              i === range - 1) && (
              <text x={pos(i)} y="201" textAnchor="middle">
                {d.day}
              </text>
            )}
          </g>
        ))}
      </svg>
    </section>
  );
}
function Overview({ data, go, open }) {
  const totals = stats(data);
  const tasks = [
    [
      "orders",
      "Orders to confirm",
      data.orders.filter((o) => o.status === "requested").length,
    ],
    [
      "dealers",
      "Dealer applications",
      data.users.filter((u) => u.dealerStatus === "pending").length,
    ],
    [
      "bookings",
      "Visits to schedule",
      data.bookings.filter((b) => b.status === "requested").length,
    ],
  ];
  return (
    <>
      <div className="metrics">
        {metrics.map(([key, title, Icon], i) => (
          <article key={key} className={"panel tone" + i}>
            <div className="row">
              <span className="tile">
                <Icon />
              </span>
            </div>
            <strong>
              {key === "revenue"
                ? money(totals[key])
                : totals[key].toLocaleString("en-IN")}
            </strong>
            <span>{title}</span>
          </article>
        ))}
      </div>
      <p className="caption">
        All-time totals · Simulated revenue includes delivered merchandise only,
        excluding GST and delivery.
      </p>
      <div className="summary">
        <Trend orders={data.orders} />
        <section className="panel queue">
          <div className="row">
            <h2>Needs attention</h2>
            <span className="count">{tasks.reduce((n, t) => n + t[2], 0)}</span>
          </div>
          {tasks.map(([id, title, n], i) => {
            const Icon = nav[id][1];
            return (
              <button
                key={id}
                onClick={() =>
                  go(id, id === "dealers" ? "pending" : "requested")
                }
              >
                <span className={"tile tone" + [0, 2, 4][i]}>
                  <Icon />
                </span>
                {title}
                <b>{n}</b>
                <ChevronRight />
              </button>
            );
          })}
        </section>
      </div>
      <section className="panel records">
        <div className="row sectionTitle">
          <h2>Recent orders</h2>
          <button className="link" onClick={() => go("orders")}>
            All orders <ArrowRight />
          </button>
        </div>
        <Records type="orders" data={data} open={open} compact />
      </section>
    </>
  );
}
export default function Dashboard({ user, logout }) {
  const [page, setPage] = useState("overview"),
    [filter, setFilter] = useState("all"),
    [menu, setMenu] = useState(false),
    [selected, setSelected] = useState(null);
  const [data, setData] = useState({}),
    [failed, setFailed] = useState(false),
    [attempt, setAttempt] = useState(0),
    [toast, setToast] = useState(""),
    [online, setOnline] = useState(navigator.onLine);
  const catalog = page === "products";
  useEffect(() => {
    let current = true;
    const stops = ["users", "orders", "bookings"].map((key) =>
      listen(
        key,
        (rows) => {
          if (current) setData((d) => ({ ...d, [key]: rows }));
        },
        () => {
          if (current) setFailed(true);
        },
      ),
    );
    return () => {
      current = false;
      stops.forEach((stop) => stop());
    };
  }, [attempt]);
  useEffect(() => {
    if (!catalog) return;
    return listen(
      "products",
      (rows) => setData((d) => ({ ...d, products: rows })),
      () => setFailed(true),
    );
  }, [catalog, attempt]);
  useEffect(() => {
    const update = () => setOnline(navigator.onLine);
    window.addEventListener("online", update);
    window.addEventListener("offline", update);
    return () => {
      window.removeEventListener("online", update);
      window.removeEventListener("offline", update);
    };
  }, []);
  useEffect(() => {
    if (!toast) return;
    const id = setTimeout(() => setToast(""), 4000);
    return () => clearTimeout(id);
  }, [toast]);
  function go(key, value = "all") {
    setToast("");
    setPage(key);
    setFilter(value);
    setMenu(false);
    setSelected(null);
    window.scrollTo(0, 0);
  }
  const ready =
    data.users && data.orders && data.bookings && (!catalog || data.products);
  const pending = data.users?.filter(
    (u) => u.dealerStatus === "pending",
  ).length;
  const detail =
    selected &&
    data[selected.type === "dealers" ? "users" : selected.type]?.find(
      (r) => r.path === selected.path,
    );
  function open(type, row) {
    setSelected({ type, path: row.path });
  }
  const initials = (user.email || "A")[0].toUpperCase();
  return (
    <div className="app">
      {menu && (
        <button
          className="scrim"
          aria-label="Close navigation"
          onClick={() => setMenu(false)}
        />
      )}
      <aside className={menu ? "show" : ""}>
        <Brand />
        <div className="kicker">WORKSPACE</div>
        <nav>
          {Object.entries(nav).map(([id, [title, Icon]]) => (
            <button
              key={id}
              aria-current={page === id ? "page" : undefined}
              onClick={() => go(id)}
            >
              <Icon />
              {title}
              {id === "dealers" && pending > 0 && <small>{pending}</small>}
            </button>
          ))}
        </nav>
        <div className="account">
          <div className="row">
            <span className="avatar">{initials}</span>
            <div>
              <b>Administrator</b>
              <small title={user.email}>{user.email}</small>
            </div>
          </div>
          <button
            onClick={() =>
              logout().catch(() => setToast("Unable to sign out. Retry."))
            }
          >
            <LogOut />
            Sign out
          </button>
        </div>
      </aside>
      <main className="workspace">
        <header>
          <button
            className="icon menu"
            aria-label="Open navigation"
            onClick={() => setMenu(true)}
          >
            <Menu />
          </button>
          <ShieldCheck className="shield" />
          <b>Admin console</b>
          <span className={"live " + (!online || failed ? "off" : "")}>
            <i />
            {!online
              ? "Offline"
              : failed
                ? "Sync error"
                : ready
                  ? "Live"
                  : "Connecting"}
          </span>
          <span className="today">
            <CalendarDays />
            {date(Date.now())}
          </span>
        </header>
        <div className="content">
          <h1>{nav[page][0]}</h1>
          {!online || failed ? (
            <section className="panel empty" role="alert">
              <Inbox />
              <h2>{online ? "Data unavailable" : "You’re offline"}</h2>
              <p>
                {online
                  ? "Verify administrator access and the published Firestore rules."
                  : "Reconnect to load the latest records."}
              </p>
              <button
                className="secondary"
                onClick={() => {
                  setSelected(null);
                  setData({});
                  setFailed(false);
                  setAttempt(attempt + 1);
                }}
              >
                Retry
              </button>
            </section>
          ) : !ready ? (
            <Loading>Loading records…</Loading>
          ) : page === "overview" ? (
            <Overview data={data} go={go} open={open} />
          ) : (
            <section className="panel records">
              <Records
                key={page + filter}
                type={page}
                data={data}
                open={open}
                initialFilter={filter}
              />
            </section>
          )}
        </div>
      </main>
      {detail && online && !failed && (
        <Details
          key={detail.path}
          type={selected.type}
          row={detail}
          data={data}
          close={() => setSelected(null)}
          saved={(msg) => {
            setToast(msg);
            setSelected(null);
          }}
        />
      )}
      {toast && (
        <div role="status" className="toast">
          <CheckCircle2 />
          {toast}
        </div>
      )}
    </div>
  );
}
