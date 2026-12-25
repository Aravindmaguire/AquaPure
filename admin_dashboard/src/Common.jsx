import { LoaderCircle } from "lucide-react";
export function Brand() {
  return (
    <div className="brand">
      <img src="/drop.svg" alt="" />
      <span>
        Aqua<span>Pure</span>
      </span>
    </div>
  );
}
export function Loading({ children }) {
  return (
    <div className="loading" role="status">
      <LoaderCircle className="spin" />
      {children}
    </div>
  );
}
