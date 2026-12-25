import { useEffect, useState } from "react";
import { createRoot } from "react-dom/client";
import {
  onAuthStateChanged,
  signInWithEmailAndPassword,
  signOut,
} from "firebase/auth";
import {
  ArrowRight,
  Eye,
  EyeOff,
  LockKeyhole,
  Mail,
  ShieldCheck,
} from "lucide-react";
import { auth, configured, watchAccess } from "./firebase";
import Dashboard from "./Dashboard";
import "./style.css";
import { Brand, Loading } from "./Common";

function Login({ notice, clear }) {
  const [visible, setVisible] = useState(false),
    [busy, setBusy] = useState(false),
    [error, setError] = useState("");
  async function submit(e) {
    e.preventDefault();
    const form = new FormData(e.currentTarget);
    clear();
    setBusy(true);
    setError("");
    try {
      await signInWithEmailAndPassword(
        auth,
        form.get("email").trim(),
        form.get("password"),
      );
    } catch (err) {
      setError(
        err.code === "auth/too-many-requests"
          ? "Too many attempts. Try again later."
          : err.code === "auth/network-request-failed"
            ? "Check your internet connection and retry."
            : "Sign-in failed. Check your email and password.",
      );
    } finally {
      setBusy(false);
    }
  }
  return (
    <main className="login">
      <section className="splash">
        <Brand />
        <div className="intro">
          <span className="kicker">AQUAPURE OPERATIONS</span>
          <h1>
            From first order
            <br />
            to <em>fresh water.</em>
          </h1>
          <p>
            Manage your catalog, review dealers and coordinate service visits in
            one place.
          </p>
        </div>
        <svg
          className="waves"
          viewBox="0 0 800 500"
          preserveAspectRatio="none"
          aria-hidden="true"
        >
          {Array.from({ length: 35 }, (_, i) => (
            <path
              key={i}
              d={
                "M -10 " +
                (165 + i * 7) +
                " C 240 " +
                (520 - i * 4) +
                " 540 " +
                (-170 + i * 11) +
                " 840 " +
                (114 + i * 10)
              }
              stroke="currentColor"
              strokeOpacity={0.65 - i * 0.014}
              fill="none"
            />
          ))}
        </svg>
        <small>
          <ShieldCheck size={17} /> Authorized staff only
        </small>
      </section>
      <section className="auth">
        <form onSubmit={submit}>
          <div className="mobilebrand">
            <Brand />
          </div>
          <div className="signinIcon">
            <LockKeyhole />
          </div>
          <h2>Admin sign in</h2>
          <p>Use your authorized AquaPure account.</p>
          {!configured ? (
            <div className="warning" role="alert">
              Firebase web configuration is missing or invalid. Follow the setup
              in the dashboard README and restart Vite.
            </div>
          ) : (
            <>
              <label>
                Email address
                <div className="input">
                  <Mail />
                  <input
                    type="email"
                    name="email"
                    placeholder="you@company.com"
                    autoComplete="username"
                    required
                  />
                </div>
              </label>
              <label>
                Password
                <div className="input">
                  <LockKeyhole />
                  <input
                    name="password"
                    type={visible ? "text" : "password"}
                    placeholder="Enter your password"
                    autoComplete="current-password"
                    required
                  />
                  <button
                    type="button"
                    className="icon"
                    aria-label={visible ? "Hide password" : "Show password"}
                    onClick={() => setVisible(!visible)}
                  >
                    {visible ? <EyeOff /> : <Eye />}
                  </button>
                </div>
              </label>
              {(notice || error) && (
                <div role="alert" className="warning">
                  {notice || error}
                </div>
              )}
              <button className="primary" disabled={busy}>
                {busy ? "Signing in…" : "Sign in"}
                <ArrowRight />
              </button>
            </>
          )}
          <footer>Need access? Contact your project administrator.</footer>
        </form>
      </section>
    </main>
  );
}
function App() {
  const [session, setSession] = useState(configured ? "checking" : null),
    [notice, setNotice] = useState("");
  useEffect(() => {
    if (!configured) return;
    let stop,
      version = 0;
    const off = onAuthStateChanged(auth, (user) => {
      stop?.();
      const current = ++version;
      if (!user) {
        setSession(null);
        return;
      }
      setSession("checking");
      function deny(message) {
        if (current !== version) return;
        setSession(null);
        setNotice(message);
        signOut(auth).catch(() =>
          setNotice("Session error. Close this tab and retry."),
        );
      }
      stop = watchAccess(
        user.uid,
        (ok) => {
          if (current !== version) return;
          if (ok) setSession(user);
          else
            deny(
              "Administrator access is required. Contact your project administrator.",
            );
        },
        () =>
          deny(
            "Could not verify access. Check your connection and published rules.",
          ),
      );
    });
    return () => {
      version++;
      off();
      stop?.();
    };
  }, []);
  if (session === "checking")
    return <Loading>Verifying administrator access…</Loading>;
  return session ? (
    <Dashboard key={session.uid} user={session} logout={() => signOut(auth)} />
  ) : (
    <Login notice={notice} clear={() => setNotice("")} />
  );
}
createRoot(document.getElementById("root")).render(<App />);
