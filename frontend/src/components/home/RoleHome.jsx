/**
 * DORMORA — SYSTEM FUNCTIONALITY, FILE 58
 * REPLACE: frontend/src/components/home/RoleHome.jsx
 *
 * Adds a working renter/owner notification bell using existing authenticated
 * inquiry, private conversation, and rent APIs. Read flags are local to this
 * browser/account, not persisted in PostgreSQL or delivered as push alerts.
 * Preserves File 54 dashboard statistics, all role pages, theme and logout.
 */
import { DORMORA_API_BASE_URL } from "../../services/dormoraApi.js";
import { Fragment, useEffect, useRef, useState } from "react";
import {
  PanelLeftClose, PanelLeftOpen, CircleCheck, MessageSquare,
  Bell, Building2, CalendarDays, ChevronRight, CreditCard, DoorOpen,
  History, House, Inbox, LogOut, Menu, Moon, Search, Settings, Sun, Users,
  Wallet, X, RefreshCw, AlertCircle, ShieldCheck,
} from "lucide-react";
import "../../styles/components/workspace.css";
import "../../styles/components/owner-dashboard.css";
import dormIllustration from "../../assets/renter-home.png";
import MyProperties from "../owner/MyProperties";
import OwnerInquiries from "../owner/OwnerInquiries";
import TenantManagement from "../owner/TenantManagement";
import RentRecords from "../owner/RentRecords";
import DormDiscovery from "../renter/DormDiscovery";
import MyInquiries from "../renter/MyInquiries";
import { ordinal } from "../../utils/rentalDay";
import MyRental from "../renter/MyRental";
import RentPayments from "../renter/RentPayments";
import PaymentHistory from "../renter/PaymentHistory";
import Skeleton, { SkeletonRegion, SkeletonRecord } from "../ui/Skeleton";
import LoadingSpinner from "../ui/LoadingSpinner";

const PAGES = {
  renter: [
    ["home", "Dashboard", House],
    ["discover", "Discover Dorms", Search],
    ["my-inquiries", "My Inquiries", Inbox],
    ["my-rental", "My Rental", DoorOpen],
    ["rent-payments", "Rent Payments", Wallet],
    ["payment-history", "Payment History", History],
  ],
  property_owner: [
    ["home", "Dashboard", House],
    ["my-properties", "My Properties", Building2],
    ["inquiries", "Rental Inquiries", Inbox],
    ["tenants", "Tenants", Users],
    ["rent-records", "Rent Records", CreditCard],
  ],
};

const HOME = {
  renter: {
    role: "Renter",
    intro: "Find a dorm and keep your rental information organized.",
    stats: [
      ["Current Dorm", Building2],
      ["Monthly Rent", Wallet],
      ["Next Unpaid Due", CalendarDays],
      ["Payment Status", CreditCard],
    ],
    panel: "My Rental",
    empty: "Your rental information will appear here when you have a room.",
    actions: [
      ["discover", "Browse Dorms", Search],
      ["my-inquiries", "My Inquiries", Inbox],
      ["rent-payments", "Rent Payments", Wallet],
      ["payment-history", "Payment History", History],
    ],
  },
  property_owner: {
    role: "Property Owner",
    intro: "Your properties, rooms and rent records in one place.",
    stats: [
      ["Total Listings", Building2],
      ["Available Rooms", DoorOpen],
      ["Assigned Rooms", Users],
      ["Rent Charges", CreditCard],
    ],
    panel: "Room allocation",
    empty: "Your property portfolio will appear here after you create a listing.",
    actions: [
      ["my-properties", "Manage Properties", Building2],
      ["inquiries", "Rental Inquiries", Inbox],
      ["tenants", "Manage Tenants", Users],
      ["rent-records", "Rent Records", CreditCard],
    ],
  },
};

const DASHBOARD_API = `${DORMORA_API_BASE_URL}/api/dashboard/summary`;
const NOTIFY_BASE = DORMORA_API_BASE_URL;
const MAX_CONVERSATIONS_TO_CHECK = 8;
const MAX_DISPLAY_NOTICES = 40;


const pesoFormatter = new Intl.NumberFormat("en-PH", {
  style: "currency",
  currency: "PHP",
  minimumFractionDigits: 2,
  maximumFractionDigits: 2,
});

function peso(value) {
  if (value === null || value === undefined || value === "") return "—";
  const amount = Number(value);
  return Number.isFinite(amount) && amount >= 0
    ? pesoFormatter.format(amount)
    : "—";
}

function calendarDate(iso) {
  const matched = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(iso || ""));
  if (!matched) return "—";
  const year = Number(matched[1]);
  const month = Number(matched[2]);
  const day = Number(matched[3]);
  const date = new Date(year, month - 1, day);
  if (date.getFullYear() !== year || date.getMonth() !== month - 1 || date.getDate() !== day) {
    return "—";
  }
  return new Intl.DateTimeFormat("en-PH", {
    month: "short", day: "numeric", year: "numeric",
  }).format(date);
}

function paymentStatus(value) {
  const names = {
    paid: "Paid",
    pending: "Pending",
    partially_paid: "Partially Paid",
    overdue: "Overdue",
    no_records: "No charges yet",
  };
  return names[value] || "Unavailable";
}

function summaryStats(role, summary, loading) {
  if (!summary) {
    const waiting = loading ? "Loading…" : "Unavailable";
    return Array(4).fill(waiting);
  }
  if (role === "property_owner") {
    return [
      String(summary.total_listings ?? 0),
      String(summary.available_rooms ?? 0),
      String(summary.assigned_rooms ?? 0),
      String(summary.rent_charge_count ?? 0),
    ];
  }
  return [
    summary.current_property_name || "Not assigned",
    peso(summary.monthly_rent),
    summary.next_due_date
      ? calendarDate(summary.next_due_date)
      : summary.payment_status === "no_records" ? "No charge yet" : "None outstanding",
    paymentStatus(summary.payment_status),
  ];
}

async function requestDashboardSummary(signal) {
  const response = await fetch(DASHBOARD_API, {
    method: "GET",
    credentials: "include",
    cache: "no-store",
    mode: "cors",
    signal,
    headers: { Accept: "application/json" },
  });
  if (!response.ok) {
    if (response.status === 401) {
      throw new Error("Your login session has expired. Please sign in again.");
    }
    if (response.status === 403) {
      throw new Error("Your account is not authorized to view this dashboard.");
    }
    throw new Error(`Could not load dashboard data (HTTP ${response.status}).`);
  }
  const payload = await response.json();
  if (!payload || typeof payload.summary !== "object" || payload.summary === null) {
    throw new Error("The dashboard API returned an unexpected response.");
  }
  return payload.summary;
}


// A read-only, on-demand notice feed assembled from existing authorized APIs.
// It is not a push service or a complete historical event log.
async function notificationJson(path, signal) {
  const response = await fetch(`${NOTIFY_BASE}${path}`, {
    method: "GET",
    credentials: "include",
    mode: "cors",
    cache: "no-store",
    redirect: "error",
    headers: { Accept: "application/json" },
    signal,
  });
  if (!response.ok) {
    if (response.status === 401) throw new Error("Your session expired. Sign in again.");
    if (response.status === 403) throw new Error("Notification access denied for this account.");
    throw new Error(`Notification source returned HTTP ${response.status}.`);
  }
  return response.json();
}

function notificationMonth(value) {
  const matched = /^(\d{4})-(\d{2})/.exec(String(value ?? ""));
  if (!matched) return "this month";
  const y = Number(matched[1]);
  const m = Number(matched[2]);
  if (m < 1 || m > 12) return "this month";
  return new Intl.DateTimeFormat("en-PH", { month: "long", year: "numeric" }).format(new Date(y, m - 1, 1));
}

function notificationTimestamp(value) {
  const result = Date.parse(String(value ?? ""));
  return Number.isFinite(result) ? result : 0;
}

function philippinesTodayUtc() {
  const parts = new Intl.DateTimeFormat("en-US", {
    timeZone: "Asia/Manila", year: "numeric", month: "2-digit", day: "2-digit",
  }).formatToParts(new Date());
  const read = (type) => Number(parts.find((part) => part.type === type)?.value);
  return Date.UTC(read("year"), read("month") - 1, read("day"));
}

function daysUntilDue(value) {
  const matched = /^(\d{4})-(\d{2})-(\d{2})$/.exec(String(value ?? ""));
  if (!matched) return null;
  const due = Date.UTC(Number(matched[1]), Number(matched[2]) - 1, Number(matched[3]));
  if (!Number.isFinite(due)) return null;
  return Math.round((due - philippinesTodayUtc()) / 86400000);
}

function notificationScopeKey(account) {
  // Only opaque notification IDs are stored, never message text, rent amounts,
  // session IDs, OTPs, passwords, or authentication tokens.
  return `dormora:notification-read:v1:${account?.role || ""}:${encodeURIComponent(account?.username || "")}`;
}

function readLocalNoticeIds(scope) {
  try {
    const value = JSON.parse(window.localStorage.getItem(scope) || "[]");
    return Array.isArray(value) ? value.filter((id) => typeof id === "string").slice(-500) : [];
  } catch {
    return [];
  }
}

async function loadNotificationFeed(role, signal) {
  const inquiryRoute = role === "property_owner" ? "owner" : "mine";
  const rentRoute = role === "property_owner" ? "owner" : "mine";
  const settled = await Promise.allSettled([
    notificationJson(`/api/rental-inquiries/${inquiryRoute}`, signal),
    notificationJson(`/api/rent-records/${rentRoute}`, signal),
  ]);
  if (signal.aborted) return { items: [], warnings: [] };

  const notices = [];
  const warnings = [];
  const [inquiryResult, rentResult] = settled;
  let inquiries = [];
  let charges = [];

  if (inquiryResult.status === "fulfilled" && Array.isArray(inquiryResult.value?.inquiries)) {
    inquiries = inquiryResult.value.inquiries;
  } else {
    warnings.push("Inquiries could not be checked.");
  }
  if (rentResult.status === "fulfilled" && Array.isArray(rentResult.value?.records)) {
    charges = rentResult.value.records;
  } else {
    warnings.push("Rent records could not be checked.");
  }

  for (const inquiry of inquiries) {
    if (!Number.isInteger(inquiry.id) || inquiry.id <= 0) continue;
    const property = inquiry.property_name || `Property #${inquiry.property_id}`;
    const when = notificationTimestamp(inquiry.reviewed_at || inquiry.created_at);

    if (role === "property_owner" && inquiry.status === "pending") {
      notices.push({
        id: `owner-inquiry:${inquiry.id}`, kind: "inquiry", when,
        title: "Rental inquiry awaiting review",
        body: `${inquiry.renter_username || "A renter"} asked about ${property}.`,
        page: "inquiries",
      });
    } else if (role === "renter" && ["accepted", "rejected"].includes(inquiry.status)) {
      notices.push({
        id: `renter-inquiry:${inquiry.id}:${inquiry.status}`, kind: "inquiry", when,
        title: inquiry.status === "accepted" ? "Your rental inquiry was accepted" : "Rental inquiry was declined",
        body: `${property} · View the inquiry for details.`,
        page: "my-inquiries",
      });
    }
  }

  // Check just the most recent eight conversations to avoid unbounded API calls.
  const recent = [...inquiries]
    .filter((item) => Number.isInteger(item.id) && item.id > 0)
    .sort((a, b) => notificationTimestamp(b.created_at) - notificationTimestamp(a.created_at))
    .slice(0, MAX_CONVERSATIONS_TO_CHECK);
  const conversations = await Promise.allSettled(recent.map((item) =>
    notificationJson(`/api/rental-inquiries/${item.id}/messages`, signal)
  ));
  if (signal.aborted) return { items: [], warnings: [] };
  conversations.forEach((result, index) => {
    if (result.status !== "fulfilled" || !Array.isArray(result.value?.messages)) {
      warnings.push(`Conversation #${recent[index].id} could not be checked.`);
      return;
    }
    const incoming = result.value.messages
      .filter((message) => message.kind === "reply" && message.sender_role !== role && Number.isInteger(message.id))
      .sort((a, b) => notificationTimestamp(b.created_at) - notificationTimestamp(a.created_at));
    const latest = incoming[0];
    if (!latest) return;
    notices.push({
      id: `reply:${recent[index].id}:${latest.id}`, kind: "message",
      when: notificationTimestamp(latest.created_at),
      title: role === "renter" ? "Property owner replied to your inquiry" : "Renter replied to an inquiry",
      body: `${recent[index].property_name || `Inquiry #${recent[index].id}`} · Open the conversation to read the reply.`,
      page: role === "renter" ? "my-inquiries" : "inquiries",
    });
  });

  for (const charge of charges) {
    if (!Number.isInteger(charge.charge_id) || charge.charge_id <= 0) continue;
    const balance = Number(charge.balance_due);
    const totalPaid = Number(charge.total_paid);
    const month = notificationMonth(charge.billing_month);
    const room = charge.room_label || "assigned room";
    const days = daysUntilDue(charge.due_date);
    const page = role === "renter" ? "rent-payments" : "rent-records";

    if (Number.isFinite(balance) && balance > 0 && days !== null && days <= 7) {
      const overdue = days < 0 || charge.payment_status === "overdue";
      notices.push({
        id: `rent-due:${charge.charge_id}:${overdue ? "overdue" : "upcoming"}`, kind: "rent",
        when: Date.now(),
        title: overdue ? "Outstanding rent is overdue" : "Upcoming rent balance",
        body: `${charge.property_name || "Rental"} · ${room} · ${month}. ${peso(charge.balance_due)} outstanding, due ${calendarDate(charge.due_date)}.`,
        page,
      });
    }

    if (role === "renter" && Number.isFinite(totalPaid) && totalPaid > 0) {
      notices.push({
        id: `rent-payment:${charge.charge_id}:${String(charge.total_paid)}`, kind: "payment",
        when: notificationTimestamp(charge.created_at),
        title: balance <= 0 ? "Monthly rent recorded as fully paid" : "Rent payment recorded by owner",
        body: `${month} · ${peso(charge.total_paid)} recorded as paid. ${peso(charge.balance_due)} remaining.`,
        page: "payment-history",
      });
    }
  }

  notices.sort((a, b) => b.when - a.when || a.id.localeCompare(b.id));
  return { items: notices.slice(0, MAX_DISPLAY_NOTICES), warnings };
}

const noticeIcons = { inquiry: Inbox, message: MessageSquare, rent: CalendarDays, payment: CircleCheck };

function NoticeIcon({ kind }) {
  const Icon = noticeIcons[kind] || Bell;
  return <Icon size={18} aria-hidden="true" data-kind={kind} />;
}

function OwnerSummary({ summary, onRentRecords }) {
  const { total_rooms: total, assigned_rooms: assigned, available_rooms: available } = summary;
  // Only draw proportions when the counts describe the entire inventory.
  const complete = total > 0 && [total, assigned, available].every(
    value => Number.isInteger(value) && value >= 0
  ) && assigned + available === total;

  return (
    <div className="df-summary">
      <div className="owner-allocation">
        <div className="owner-ring" data-complete={complete} style={complete ? { "--assigned": `${assigned / total * 100}%` } : undefined}>
          <div><strong>{total ?? "?"}</strong>Total rooms</div>
        </div>
        <dl>
          <div><dt>Assigned rooms</dt><dd>{assigned ?? "?"}</dd></div>
          <div><dt>Available rooms</dt><dd>{available ?? "?"}</dd></div>
          <div><dt>Active tenants</dt><dd>{summary.active_tenants ?? "?"}</dd></div>
        </dl>
      </div>
      <p className="df-summary-note">
        {total === 0 ? "Your room breakdown will appear when you add rooms to a listing."
          : "Assigned rooms include reservations. Active tenants are counted separately."}
      </p>
      <div className="owner-rent">
        <div>Outstanding rent<strong>{peso(summary.outstanding_balance)}</strong></div>
        <div>Overdue charges<strong className={summary.overdue_charge_count > 0 ? "owner-alert" : ""}>
          {summary.overdue_charge_count ?? "?"}
        </strong></div>
        <button className="df-button" type="button" onClick={onRentRecords}>
          View Rent Records <ChevronRight size={16} />
        </button>
      </div>
    </div>
  );
}

function RentalSummary({ summary, onView }) {
  const details = [
    ["Monthly rent", peso(summary.monthly_rent)],
    ["Rent due day", summary.rent_due_day ? `${ordinal(summary.rent_due_day)} of each month` : "—"],
    ["Move-in date", calendarDate(summary.move_in_date)],
    ["Outstanding balance", peso(summary.outstanding_balance)],
  ];
  return (
    <>
      <div className="df-property">
        <Building2 size={26} aria-hidden="true" />
        <div>
          <strong>{summary.current_property_name || "—"}</strong>
          <div className="df-muted">{summary.current_room_label || "Room unavailable"}</div>
        </div>
        <span className="df-status" data-status={summary.payment_status}>{paymentStatus(summary.payment_status)}</span>
      </div>
      <dl className="df-details">
        {details.map(([label, value]) => (
          <div key={label}><dt>{label}</dt><dd>{value}</dd></div>
        ))}
      </dl>
      <button className="df-view" type="button" onClick={onView}>View My Rental <ChevronRight size={16} /></button>
    </>
  );
}

export default function RoleHome({
  account,
  darkMode = false,
  onToggleTheme,
  onNavigate,
  onLogout,
}) {
  const [menuOpen, setMenuOpen] = useState(false);
  const [collapsed, setCollapsed] = useState(false);
  const menuTrigger = useRef(null);
  const drawer = useRef(null);

  useEffect(() => {
    if (!menuOpen) return;
    const mobile = window.matchMedia("(max-width: 980px)");
    const close = () => setMenuOpen(false);
    const trigger = menuTrigger.current;
    const overflow = document.body.style.overflow;
    document.body.style.overflow = "hidden";
    drawer.current.querySelector(".df-close").focus();
    mobile.addEventListener("change", close);
    function handleKey(event) {
      if (event.key === "Escape") close();
      if (event.key !== "Tab") return;
      const buttons = [...drawer.current.querySelectorAll("button:enabled")].filter(button => button.offsetWidth);
      const first = buttons[0];
      const last = buttons.at(-1);
      if (event.shiftKey ? document.activeElement === first : document.activeElement === last) {
        event.preventDefault();
        (event.shiftKey ? last : first).focus();
      }
    }
    document.addEventListener("keydown", handleKey);
    return () => {
      document.body.style.overflow = overflow;
      mobile.removeEventListener("change", close);
      document.removeEventListener("keydown", handleKey);
      trigger?.focus({ preventScroll: true });
    };
  }, [menuOpen]);

  const [activePage, setActivePage] = useState("home");
  const [summary, setSummary] = useState(null);
  const [loadedFor, setLoadedFor] = useState("");
  const [summaryLoading, setSummaryLoading] = useState(true);
  const [summaryError, setSummaryError] = useState("");
  const [refreshKey, setRefreshKey] = useState(0);
  const [noticeOpen, setNoticeOpen] = useState(false);
  const [noticeItems, setNoticeItems] = useState([]);
  const [noticeScope, setNoticeScope] = useState("");
  const [noticeLoading, setNoticeLoading] = useState(false);
  const [noticeWarnings, setNoticeWarnings] = useState([]);
  const [noticeRefresh, setNoticeRefresh] = useState(0);
  const [readIds, setReadIds] = useState([]);
  const [readScope, setReadScope] = useState("");
  const noticeWrapRef = useRef(null);

  const role = account?.role;
  const info = HOME[role];
  const accountKey = String(account?.user_id ?? account?.id ?? account?.username ?? "");
  const scopeKey = `${role || ""}:${accountKey}`;
  const name = typeof account?.username === "string" && account.username.trim()
    ? account.username.trim()
    : "User";

  useEffect(() => {
    setActivePage("home");
    setMenuOpen(false);
  }, [role]);
  // Account-scoped read state. Local-only preference, not an authorization check.
  useEffect(() => {
    setNoticeOpen(false);
    setReadScope(scopeKey);
    setReadIds(readLocalNoticeIds(notificationScopeKey(account)));
    setNoticeItems([]);
    setNoticeScope("");
    setNoticeWarnings([]);
  }, [scopeKey]);

  useEffect(() => {
    if (readScope !== scopeKey) return;
    try {
      window.localStorage.setItem(notificationScopeKey(account), JSON.stringify(readIds.slice(-500)));
    } catch {
      // The bell still works if private browsing blocks local storage.
    }
  }, [readIds, readScope, scopeKey]);

  useEffect(() => {
    if (!HOME[role]) return undefined;
    const controller = new AbortController();
    setNoticeLoading(true);
    setNoticeWarnings([]);

    loadNotificationFeed(role, controller.signal)
      .then(({ items, warnings }) => {
        if (controller.signal.aborted) return;
        setNoticeItems(items);
        setNoticeWarnings(warnings);
        setNoticeScope(scopeKey);
      })
      .catch(() => {
        if (controller.signal.aborted) return;
        setNoticeWarnings(["Notifications are temporarily unavailable. Refresh to retry."]);
        setNoticeItems([]);
        setNoticeScope(scopeKey);
      })
      .finally(() => {
        if (!controller.signal.aborted) setNoticeLoading(false);
      });

    return () => controller.abort();
  }, [role, scopeKey, noticeRefresh]);

  useEffect(() => {
    if (!noticeOpen) return undefined;
    const onPointerDown = (event) => {
      if (!noticeWrapRef.current?.contains(event.target)) setNoticeOpen(false);
    };
    const onKeyDown = (event) => {
      if (event.key === "Escape") {
        setNoticeOpen(false);
        noticeWrapRef.current?.querySelector(".df-notification-trigger")?.focus();
      }
    };
    document.addEventListener("pointerdown", onPointerDown);
    document.addEventListener("keydown", onKeyDown);
    return () => {
      document.removeEventListener("pointerdown", onPointerDown);
      document.removeEventListener("keydown", onKeyDown);
    };
  }, [noticeOpen]);


  useEffect(() => {
    if (!HOME[role] || activePage !== "home") return undefined;

    const controller = new AbortController();
    setSummaryLoading(true);
    setSummaryError("");
    setSummary(null);
    setLoadedFor("");

    async function load() {
      try {
        const data = await requestDashboardSummary(controller.signal);
        if (data.role !== role) {
          throw new Error("The dashboard response does not match the current account role.");
        }
        if (!controller.signal.aborted) {
          setSummary(data);
          setLoadedFor(scopeKey);
        }
      } catch (error) {
        if (!controller.signal.aborted) {
          setSummaryError(error instanceof TypeError
            ? (navigator.onLine === false
              ? "Check your internet connection and try again."
              : "Unable to reach Dormora. Please try again.")
            : error instanceof Error ? error.message : "Unable to load dashboard data.");
        }
      } finally {
        if (!controller.signal.aborted) setSummaryLoading(false);
      }
    }
    load();
    return () => controller.abort();
  }, [role, scopeKey, activePage, refreshKey]);

  if (!info) {
    return <div role="status">This Home page is for renters and property owners.</div>;
  }

  function isLocalPage(page) {
    return page === "home" ||
      (role === "property_owner" && (page === "my-properties" || page === "inquiries" || page === "tenants" || page === "rent-records")) ||
      (role === "renter" && (page === "discover" || page === "my-inquiries" || page === "my-rental" || page === "rent-payments" || page === "payment-history"));
  }

  function canNavigate(page) {
    return isLocalPage(page) || typeof onNavigate === "function";
  }

  function go(page) {
    if (!canNavigate(page)) return;
    setMenuOpen(false);
    setNoticeOpen(false);
    if (isLocalPage(page)) {
      setActivePage(page);
      if (page === "home") setNoticeRefresh((value) => value + 1);
    } else {
      onNavigate(page);
    }
  }

  const visibleNotices = noticeScope === scopeKey ? noticeItems : [];
  const validReadIds = readScope === scopeKey ? readIds : [];
  const readSet = new Set(validReadIds);
  const unreadCount = visibleNotices.filter((item) => !readSet.has(item.id)).length;

  function markNoticesRead(ids) {
    if (!ids.length) return;
    setReadIds((current) => Array.from(new Set([...current, ...ids])).slice(-500));
  }

  function openNotification(item) {
    markNoticesRead([item.id]);
    setNoticeOpen(false);
    go(item.page);
  }

  const pageTitle = PAGES[role].find(([page]) => page === activePage)?.[1] || "Home";
  const currentSummary = loadedFor === scopeKey ? summary : null;
  const stats = summaryStats(role, currentSummary, summaryLoading);


  return (
    <div className={`dormora ${darkMode ? "dark-mode" : ""} df-home`} data-role={role} data-collapsed={collapsed}>
      <button
        type="button"
        className={`df-overlay ${menuOpen ? "open" : ""}`}
        tabIndex={-1} aria-hidden="true"
        onClick={() => setMenuOpen(false)}
      />
      <aside ref={drawer} id="workspace-menu" className={`df-side ${menuOpen ? "open" : ""}`} aria-label="Dashboard navigation">
        <div className="df-logo"><House size={29} strokeWidth={2.5} /><span>Dormora</span>
          <button className="df-icon df-collapse" type="button" aria-label={collapsed ? "Expand sidebar" : "Collapse sidebar"}
            onClick={() => setCollapsed(value => !value)}>
            {collapsed ? <PanelLeftOpen size={19} /> : <PanelLeftClose size={19} />}
          </button>
          <button className="df-icon df-close" type="button" aria-label="Close navigation" onClick={() => setMenuOpen(false)}><X size={19} /></button>
        </div>
        <div className="df-drawer-profile">
          <span className="df-avatar">{name[0].toUpperCase()}</span>
          <div><strong>{name}</strong><div className="df-muted">{info.role}</div></div>
        </div>
        <nav className="df-menu" aria-label={`${info.role} pages`}>
          <span className="df-group">Workspace</span>
          {PAGES[role].map(([page, label, Icon]) => (
            <Fragment key={page}>
              {(page === "my-rental" || page === "tenants") && <span className="df-group">Rental management</span>}
              <button
                aria-label={label}
                type="button"
                className={`df-nav ${page === activePage ? "active" : ""}`}
                aria-current={page === activePage ? "page" : undefined}
                disabled={!canNavigate(page)}
                onClick={() => go(page)}
              >
                <Icon size={19} /><span>{label}</span>
              </button>
            </Fragment>
          ))}
        </nav>
        <div className="df-side-bottom">
          <button
            type="button"
            className="df-nav" aria-label="Settings"
            disabled={typeof onNavigate !== "function"}
            onClick={() => go("settings")}
          >
            <Settings size={19} /><span>Settings</span>
          </button>
          <button
            type="button"
            className="df-nav" aria-label="Log Out"
            disabled={typeof onLogout !== "function"}
            onClick={onLogout}
          >
            <LogOut size={19} /><span>Log Out</span>
          </button>
        </div>
      </aside>

      <div className="df-body" inert={menuOpen}>
        <header className="df-top">
          <div style={{ display: "flex", alignItems: "center", gap: 12 }}>
            <button
              className="df-icon df-mobile-menu"
              type="button"
              ref={menuTrigger} aria-controls="workspace-menu" aria-label="Toggle navigation"
              aria-expanded={menuOpen}
              onClick={() => setMenuOpen((open) => !open)}
            >
              {menuOpen ? <X size={20} /> : <Menu size={20} />}
            </button>
            <h2>{pageTitle}</h2>
          </div>
          <div className="df-tools">
            <div className="df-notification-wrap" ref={noticeWrapRef}>
              <button
                className="df-icon df-notification-trigger"
                type="button"
                aria-label={`Notifications${unreadCount ? ` (${unreadCount} unread)` : ""}`}
                aria-expanded={noticeOpen}
                aria-controls="dormora-notifications-panel"
                onClick={() => {
                  setNoticeOpen((opened) => !opened);
                  if (!noticeOpen) setNoticeRefresh((value) => value + 1);
                }}
              >
                <Bell size={18} />
                {unreadCount > 0 && <span className="df-notification-count">{unreadCount > 99 ? "99+" : unreadCount}</span>}
              </button>

              {noticeOpen && (
                <div className="df-notification-panel" id="dormora-notifications-panel" role="region" aria-label="Notifications">
                  <div className="df-notification-head">
                    <div>
                      <strong>Notifications</strong>
                      <div><small>{unreadCount} unread · {visibleNotices.length} updates</small></div>
                    </div>
                    <div className="df-notification-tools">
                      <button
                        type="button"
                        className="df-notification-mini"
                        disabled={noticeLoading}
                        title="Refresh notifications"
                        onClick={() => setNoticeRefresh((value) => value + 1)}
                      >
                        {noticeLoading ? <LoadingSpinner size="small" decorative inheritColor /> : <RefreshCw size={13} />}
                      </button>
                      <button
                        type="button"
                        className="df-notification-mini"
                        disabled={unreadCount === 0}
                        onClick={() => markNoticesRead(visibleNotices.map((item) => item.id))}
                      >
                        Mark all read
                      </button>
                    </div>
                  </div>
                  {noticeWarnings.length > 0 && (
                    <div className="df-notification-alert" role="status">{noticeWarnings[0]}{noticeWarnings.length > 1 ? " Some updates may be missing." : ""}</div>
                  )}
                  <div className="df-notification-list">
                    {noticeLoading && visibleNotices.length === 0 ? (
                      <div className="df-notification-empty" role="status"><LoadingSpinner size="small" decorative /> Checking your rental updates…</div>
                    ) : visibleNotices.length === 0 ? (
                      <div className="df-notification-empty">No updates available right now. Use Refresh to check again.</div>
                    ) : visibleNotices.map((item) => (
                      <button
                        key={item.id}
                        className={`df-notification-item ${!readSet.has(item.id) ? "unread" : ""}`}
                        type="button"
                        onClick={() => openNotification(item)}
                      >
                        <NoticeIcon kind={item.kind} />
                        <span className="df-notification-item-head">
                          <span>{item.title}</span>
                          {!readSet.has(item.id) && <span className="df-notification-dot" aria-label="Unread" />}
                        </span>
                        <p>{item.body}</p>
                      </button>
                    ))}
                  </div>
                  <div className="df-notification-foot">
                    From your existing inquiry and rent records, plus replies in up to 8 recent conversations. Updates are checked when the bell opens or you refresh, not pushed live. Read status is saved only in this browser.
                  </div>
                </div>
              )}
            </div>
            <button
              className="df-icon"
              type="button"
              disabled={typeof onToggleTheme !== "function"}
              aria-label={darkMode ? "Light mode" : "Dark mode"}
              onClick={onToggleTheme}
            >
              {darkMode ? <Sun size={18} /> : <Moon size={18} />}
            </button>
            <div className="df-user">
              <span className="df-avatar" aria-hidden="true">{name[0].toUpperCase()}</span>
              <div className="df-user-name">
                <strong>{name}</strong>
                <div className="df-muted">{info.role}</div>
              </div>
            </div>
          </div>
        </header>

        <main className="df-content">
          {role === "property_owner" && activePage === "my-properties" ? (
            <MyProperties account={account} onBack={() => go("home")} />
          ) : role === "property_owner" && activePage === "inquiries" ? (
            <OwnerInquiries account={account} onBack={() => go("home")} />
          ) : role === "property_owner" && activePage === "tenants" ? (
            <TenantManagement account={account} onBack={() => go("home")} />
          ) : role === "property_owner" && activePage === "rent-records" ? (
            <RentRecords account={account} onBack={() => go("home")} />
          ) : role === "renter" && activePage === "discover" ? (
            <DormDiscovery account={account} onBack={() => go("home")} />
          ) : role === "renter" && activePage === "my-inquiries" ? (
            <MyInquiries account={account} onBack={() => go("home")} />
          ) : role === "renter" && activePage === "my-rental" ? (
            <MyRental onNavigate={go} account={account} onBack={() => go("home")} />
          ) : role === "renter" && activePage === "rent-payments" ? (
            <RentPayments onHistory={() => go("payment-history")} account={account} onBack={() => go("home")} />
          ) : role === "renter" && activePage === "payment-history" ? (
            <PaymentHistory account={account} onBack={() => go("home")} />
          ) : (
            <>
              <section className="df-hero">
                <div>
                  <h1>{role === "property_owner" ? "Welcome back" : currentSummary && !currentSummary.tenancy_id ? "Welcome to Dormora" : "Welcome home"}, {name}!</h1>
                  <p>{role === "renter" && currentSummary?.tenancy_id
                    ? "Keep track of your rental, payments, and inquiries in one place."
                    : info.intro}</p>
                  <button
                    className="df-button primary"
                    type="button"
                    disabled={!canNavigate(info.actions[0][0])}
                    onClick={() => go(info.actions[0][0])}
                  >
                    {info.actions[0][1]} <ChevronRight size={17} />
                  </button>
                </div>
                <img src={dormIllustration} alt="" />
              </section>

              <div className="df-dashboard-actions">
                <h2 className="df-heading">Overview</h2>
                <button
                  type="button"
                  className="df-button df-reload"
                  disabled={summaryLoading}
                  onClick={() => setRefreshKey((key) => key + 1)}
                >
                  {summaryLoading ? <LoadingSpinner size="small" decorative inheritColor /> : <RefreshCw size={15} />} Refresh data
                </button>
              </div>
              {summaryError && (
                <div className="df-notice error" role="alert">
                  <AlertCircle size={18} />
                  <span>{summaryError} Existing rental pages remain available. Use Refresh data to retry.</span>
                </div>
              )}
              <section className="df-stats" aria-busy={summaryLoading} aria-label="Account overview">
                {info.stats.map(([label, Icon], index) => (
                  <div className="df-card" key={label}>
                    <div className="df-stat-top">
                      <span className="df-muted">{label}</span><Icon size={20} />
                    </div>
                    <p className="df-value" aria-live="polite">
                      {summaryLoading && !currentSummary
                        ? <Skeleton variant="title" width="70%" />
                        : role === "renter" && index === 3 && currentSummary
                        ? <span className="df-status" data-status={currentSummary.payment_status}>{stats[index]}</span>
                        : stats[index]}
                    </p>
                  </div>
                ))}
              </section>

              <section className="df-panels" aria-label="Home panels">
                <div className="df-card">
                  <h3>{info.panel}</h3>
                  {role === "renter" && <p className="df-muted">Your current room and rent details</p>}
                  {!currentSummary ? (
                    summaryLoading ? (
                      <SkeletonRegion label="Loading your latest records…" className="dormora-ui-skeleton-card">
                        <div className="dormora-ui-skeleton-stack">
                          <SkeletonRecord />
                          <SkeletonRecord />
                          <SkeletonRecord />
                        </div>
                      </SkeletonRegion>
                    ) : (
                      <div className="df-empty">
                        {summaryError ? "Summary unavailable. Refresh to try again." : info.empty}
                      </div>
                    )
                  ) : role === "renter" && !currentSummary.tenancy_id ? (
                    <div className="df-empty">
                      No active room assigned yet. Browse dorms or review your rental inquiries.
                    </div>
                  ) : role === "renter" ? (
                    <RentalSummary summary={currentSummary} onView={() => go("my-rental")} />
                  ) : (
                    <OwnerSummary summary={currentSummary} onRentRecords={() => go("rent-records")} />
                  )}
                </div>
                <div className="df-card">
                  <h3>Quick Actions</h3>
                  {role === "renter" && <p className="df-muted">Go to your main features</p>}
                  <div className="df-actions">
                    {info.actions.map(([page, label, Icon]) => (
                      <button
                        key={page}
                        type="button"
                        className="df-button"
                        disabled={!canNavigate(page)}
                        onClick={() => go(page)}
                      >
                        <Icon size={22} /> {label}
                      </button>
                    ))}
                  </div>
                  <p className="df-footnote">
                    <span className="df-inline"><ShieldCheck size={14} /> Your dashboard is read-only and restricted to your account.</span>
                    {currentSummary ? " Figures refresh when you return to the dashboard or press Refresh data." : ""}
                  </p>
                </div>
              </section>
            </>
          )}
        </main>
      </div>
    </div>
  );
}
