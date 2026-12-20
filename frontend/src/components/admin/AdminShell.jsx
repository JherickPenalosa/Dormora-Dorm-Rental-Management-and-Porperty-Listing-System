import { useRef } from "react";
import { Link } from "react-router-dom";
import { House, LayoutDashboard, Activity, History, Flag, Users, Building2, Menu, X,
  ShieldCheck, KeyRound, LogOut, RefreshCw, Moon, Sun, Timer } from "lucide-react";
import "../../styles/components/admin-shell.css";

const groups = [
  ["Overview", [["dashboard", "Dashboard", LayoutDashboard]]],
  ["Security", [["security", "Security monitoring", Activity], ["history", "Event history", History], ["findings", "Monitoring findings", Flag]]],
  ["Management", [["users", "User directory", Users], ["properties", "Dorm listings", Building2]]],
];

export default function AdminShell({ account, remaining, busy, message, section, onSelect,
  darkMode, onToggleTheme, checkSession, refreshSession, signOut, passwordOpen, onPassword, children }) {
  const drawer = useRef(null);
  const title = groups.flatMap(([, links]) => links).find(([key]) => key === section)[1];
  const time = Math.floor(remaining / 60) + ":" + String(remaining % 60).padStart(2, "0");
  const urgency = remaining <= 60 ? "urgent" : remaining <= 180 ? "soon" : "";

  function run(action) {
    drawer.current.close();
    action();
    window.scrollTo(0, 0);
  }

  const navigation = (
    <div className="as-nav">
      <Link className="as-logo" to="/"><House size={25}/> Dormora</Link>
      <nav aria-label="Administration">
        {groups.map(([label, links]) => <div key={label}>
          <h2>{label}</h2>
          {links.map(([key, text, Icon]) => <button key={key}
            aria-current={section === key ? "page" : undefined}
            onClick={() => run(() => onSelect(key))}><Icon size={17}/>{text}</button>)}
        </div>)}
      </nav>
      <div className="as-account">
        <div className="as-session">
          <strong><Timer size={16}/> Idle time <span className={urgency} role="timer">{time}</span></strong>
          <small>Expires at {new Date(account.expires_at).toLocaleTimeString()}. Only Refresh session extends this deadline.</small>
          <button disabled={busy} onClick={() => run(refreshSession)}><RefreshCw size={16}/> Refresh session</button>
        </div>
        <button disabled={busy} onClick={() => run(checkSession)}><ShieldCheck size={17}/> Check session</button>
        <button disabled={busy} aria-expanded={passwordOpen} onClick={() => run(onPassword)}>
          <KeyRound size={17}/>{passwordOpen ? "Close password form" : "Change password"}
        </button>
        <button disabled={busy} onClick={() => run(signOut)}><LogOut size={17}/> Sign out</button>
      </div>
    </div>
  );

  return <div className="as-shell">
    <aside>{navigation}</aside>
    <dialog ref={drawer} aria-label="Admin menu" onClick={e => { if (e.target === drawer.current) drawer.current.close(); }}>
      <button className="as-close" aria-label="Close menu" onClick={() => drawer.current.close()}><X size={18}/></button>
      {navigation}
    </dialog>
    <div className="as-body">
      <header className="as-top">
        <button className="as-menu" aria-label="Open admin menu" onClick={() => drawer.current.showModal()}><Menu size={19}/></button>
        <h1>{section === "dashboard" ? "Security dashboard" : title}</h1>
        <span className={"as-clock " + urgency}><Timer size={15}/>{time}</span>
        <button aria-label={darkMode ? "Switch to light mode" : "Switch to dark mode"} onClick={onToggleTheme}>{darkMode ? <Sun size={18}/> : <Moon size={18}/>}</button>
        <div className="as-identity"><ShieldCheck size={22}/><div>{account.username}<small>Verified admin</small></div></div>
      </header>
      <main>
        {message && <p className="as-feedback" role={message.kind === "error" ? "alert" : "status"}>{message.text}</p>}
        {children}
      </main>
    </div>
  </div>;
}
