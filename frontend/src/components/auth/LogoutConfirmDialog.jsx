import { useId, useRef, useState } from "react";
import { LogOut } from "lucide-react";
import "../../styles/components/logout-confirm.css";

export default function LogoutConfirmDialog({ ref, onConfirm }) {
  const title = useId();
  const description = useId();
  const pending = useRef(false);
  const [status, setStatus] = useState("idle");
  const busy = status === "pending";

  function cancel() {
    if (!pending.current) ref.current?.close();
  }

  async function confirm() {
    if (pending.current) return;
    pending.current = true;
    setStatus("pending");
    try {
      if (await onConfirm()) {
        ref.current?.close();
        setStatus("idle");
      } else {
        setStatus("failed");
      }
    } catch {
      setStatus("failed");
    } finally {
      pending.current = false;
    }
  }

  return (
    <dialog ref={ref} className="logout-confirm" aria-labelledby={title} aria-describedby={description}
      onCancel={event => { if (pending.current) event.preventDefault(); }}
      onClose={() => setStatus("idle")}
      onClick={event => { if (event.target === event.currentTarget) cancel(); }}>
      <div>
        <LogOut aria-hidden="true" size={26} />
        <h2 id={title}>Are you sure you want to log out?</h2>
        <p id={description}>You’ll need to sign in again to access your workspace.</p>
        {status === "failed" && <p role="alert">Logout couldn’t be confirmed. Check your connection and try again.</p>}
        <footer>
          <button type="button" disabled={busy} onClick={cancel}>Cancel</button>
          <button type="button" disabled={busy} onClick={confirm}>
            {busy ? "Logging out…" : "Log Out"}
          </button>
        </footer>
      </div>
    </dialog>
  );
}
