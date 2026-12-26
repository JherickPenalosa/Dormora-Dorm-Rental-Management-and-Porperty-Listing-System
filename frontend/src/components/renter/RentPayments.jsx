/**
 * DORMORA — SYSTEM FUNCTIONALITY FILE 48
 * CREATE: frontend/src/components/renter/RentPayments.jsx
 *
 * Renter-only read-only monthly rent charges and balances.
 * GET /api/rent-records/mine (Files 43–45).
 * File 50 will connect this component to RoleHome's Rent Payments page.
 *
 * No payment recording or online money transfers occur here.
 * The property owner records payments received outside Dormora.
 */

import { DORMORA_API_BASE_URL } from "../../services/dormoraApi.js";
import { useEffect, useMemo, useRef, useState } from "react";
import {
  AlertCircle, ArrowLeft, Building2, CalendarDays, CheckCircle2,
  Clock3, CreditCard, FileText, RefreshCw, Search, ShieldCheck,
  Wallet, X, ArrowRight,
} from "lucide-react";

import "../../styles/components/rent-payments.css";
import Skeleton, { SkeletonBanner, SkeletonRegion } from "../ui/Skeleton.jsx";
import { LoadingSpinner } from "../ui/LoadingSpinner.jsx";

const API_URL = `${DORMORA_API_BASE_URL}/api/rent-records/mine`;

const STATUS = {
  pending: { label: "Pending", icon: Clock3 },
  partially_paid: { label: "Partially Paid", icon: Wallet },
  paid: { label: "Paid", icon: CheckCircle2 },
  overdue: { label: "Overdue", icon: AlertCircle },
};

function cents(value) {
  const raw = String(value ?? "").trim();
  if (!/^[0-9]{1,10}(?:\.[0-9]{1,2})?$/.test(raw)) return null;
  const [whole, fraction = ""] = raw.split(".");
  const result = Number(whole) * 100 + Number(fraction.padEnd(2, "0"));
  return Number.isSafeInteger(result) ? result : null;
}

function pesoFromCents(value) {
  if (value === null || !Number.isFinite(value)) return "—";
  return new Intl.NumberFormat("en-PH", {
    style: "currency", currency: "PHP", minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  }).format(value / 100);
}

function peso(value) {
  return pesoFromCents(cents(value));
}

function formatDate(value) {
  const match = String(value || "").match(/^(\d{4})-(\d{2})-(\d{2})$/);
  if (!match) return "Not recorded";
  const [year, month, day] = match.slice(1).map(Number);
  const date = new Date(year, month - 1, day);
  if (date.getFullYear() !== year || date.getMonth() !== month - 1 || date.getDate() !== day) {
    return "Not recorded";
  }
  return new Intl.DateTimeFormat("en-PH", {
    month: "short", day: "numeric", year: "numeric",
  }).format(date);
}

function formatMonth(value) {
  const match = String(value || "").match(/^(\d{4})-(\d{2})-01$/);
  if (!match) return "Unknown billing month";
  const year = Number(match[1]);
  const month = Number(match[2]);
  if (month < 1 || month > 12) return "Unknown billing month";
  return new Intl.DateTimeFormat("en-PH", { month: "long", year: "numeric" })
    .format(new Date(year, month - 1, 1));
}

function requestError(response, data) {
  if (response.status === 401) return "Your session expired. Please sign in again.";
  if (response.status === 403) return "Rent Payments is available to active renter accounts only.";
  if (response.status === 429) return "Too many requests. Please refresh later.";
  if (response.status < 500 && typeof data?.detail === "string") return data.detail;
  return "Unable to load rent records. Please try again in a moment.";
}

function retrievalMessage(message) {
  if (/^(failed to fetch|networkerror.*|load failed|network request failed)$/i.test(message || "")) {
    return typeof navigator !== "undefined" && navigator.onLine === false
      ? "Check your internet connection and try again."
      : "Unable to retrieve rent records. Please try again in a moment.";
  }
  return message;
}

function StatusPill({ status }) {
  const item = STATUS[status] || STATUS.pending;
  const Icon = item.icon;
  return <span className={`rp-badge ${status || "pending"}`}><Icon size={14} />{item.label}</span>;
}

function StatePanel({ icon: Icon, heading, description, children }) {
  return (
    <div className="rp-state">
      <Icon size={32} />
      <h3>{heading}</h3>
      <p>{description}</p>
      {children}
    </div>
  );
}

function ChargeCard({ record }) {
  const due = cents(record.amount_due);
  const paid = cents(record.total_paid);
  const progress = due !== null && due > 0 && paid !== null
    ? Math.min(100, Math.max(0, (paid / due) * 100))
    : 0;

  return (
    <article className={`rp-entry ${record.payment_status}`}>
      <div className="rp-entry-head">
        <div>
          <h3>{formatMonth(record.billing_month)}</h3>
          <div className="rp-entry-sub">
            <Building2 size={15} />
            <span>{record.property_name || `Property #${record.property_id}`} &middot; {record.room_label || "Room not listed"}</span>
          </div>
          <div className="rp-entry-sub">
            <CalendarDays size={14} />
            <span>Due {formatDate(record.due_date)} · Charge #{record.charge_id}</span>
          </div>
        </div>
        <StatusPill status={record.payment_status} />
      </div>
      <div className="rp-fields">
        <div><span className="rp-label">Monthly rent due</span><div className="rp-field-value">{peso(record.amount_due)}</div></div>
        <div><span className="rp-label">Recorded paid</span><div className="rp-field-value">{peso(record.total_paid)}</div></div>
        <div><span className="rp-label">Remaining balance</span><div className="rp-field-value rp-balance">{peso(record.balance_due)}</div></div>
      </div>
      <div className="rp-progress-title">
        <span>Payment progress</span>
        <span>{Math.round(progress)}% recorded</span>
      </div>
      <div
        className="rp-track" role="progressbar"
        aria-label={`Payment progress for ${formatMonth(record.billing_month)}`}
        aria-valuenow={Math.round(progress)} aria-valuemin={0} aria-valuemax={100}
      >
        <div className="rp-bar" style={{ width: `${progress}%` }} />
      </div>
      {record.payment_status === "overdue" && (
        <div className="rp-foot"><AlertCircle size={16} />This charge has an outstanding balance past its due date.</div>
      )}
      {record.payment_status === "paid" && (
        <div className="rp-foot"><CheckCircle2 size={16} />Fully paid</div>
      )}
    </article>
  );
}

function Overview({ records, summary, onHistory, onOutstanding }) {
  const settled = records.length > 0 && summary.outstanding === 0 &&
    records.every(row => row.payment_status === "paid" && cents(row.balance_due) === 0);
  const tone = summary.overdue ? "overdue" : summary.outstanding ? "partially_paid" : "paid";
  const heading = !records.length ? "No rent charges yet"
    : summary.overdue ? "You have overdue rent"
    : summary.outstanding ? "You have a remaining balance"
    : settled ? "You're all caught up!" : "Your rent overview";

  return (
    <header className={`rp-hero ${tone}`}>
      <div>
        <h1>{heading}</h1>
        {records.length ? (
          <p><strong>{pesoFromCents(summary.outstanding)}</strong> Outstanding balance</p>
        ) : <p>Your monthly charges will appear here when your property owner records them.</p>}
        <div className="rp-actions">
          {summary.outstanding > 0 && (
            <button className="rp-btn primary" type="button" onClick={onOutstanding}>
              View outstanding charges <ArrowRight size={16} />
            </button>
          )}
          <button className="rp-btn" type="button" onClick={onHistory}>
            View Payment History <ArrowRight size={16} />
          </button>
        </div>
      </div>
      <svg className="rp-art" viewBox="0 0 210 148" aria-hidden="true" fill="none" strokeLinejoin="round" strokeLinecap="round">
        <circle cx="105" cy="74" r="72" fill="currentColor" opacity=".09"/>
        <ellipse cx="110" cy="133" rx="80" ry="6" fill="currentColor" opacity=".14"/>
        <path d="M34 66Q34 53 46 50L139 25Q152 22 152 36V90H34Z" fill="#124e45"/>
        <g transform="rotate(9 121 59)" strokeWidth="3">
          <path d="M84 91V16l8 5 10-5 10 5 10-5 10 5 10-5 10 5 9-5v75Z" stroke="#579e89" fill="#f6fffa"/>
          <path d="M100 35h43M100 45h26M100 55h37" stroke="#579e89"/>
        </g>
        <rect x="34" y="60" width="134" height="72" rx="13" fill="#12836d"/>
        <rect x="41" y="67" width="120" height="58" rx="9" stroke="#85d7b4" strokeDasharray="4 5"/>
        <rect x="127" y="83" width="49" height="27" rx="9" fill="#124e45"/>
        <circle cx="141" cy="96" r="5" fill="#ffcf74"/>
        <circle cx="45" cy="111" r="23" fill="#ffd580" stroke="#e3a348" strokeWidth="4"/>
        <text x="45" y="119" textAnchor="middle" fontSize="23" fontWeight="bold" fill="#835018">&#8369;</text>
        <path d="M41 20v16m-8-8h16m134 14v12m-6-6h12" stroke="currentColor" strokeWidth="3"/>
      </svg>
    </header>
  );
}

export default function RentPayments({ account, onBack, onHistory }) {
  const isRenter = account?.role === "renter";
  const [records, setRecords] = useState([]);
  const [loading, setLoading] = useState(isRenter);
  const [error, setError] = useState("");
  const [refreshCount, setRefreshCount] = useState(0);
  const panel = useRef(null);
  const [sort, setSort] = useState("newest");
  const [search, setSearch] = useState("");
  const [statusFilter, setStatusFilter] = useState("all");

  useEffect(() => {
    if (!isRenter) {
      setRecords([]);
      setLoading(false);
      return undefined;
    }

    const controller = new AbortController();
    setLoading(true);
    setError("");

    async function loadRecords() {
      try {
        const response = await fetch(API_URL, {
          method: "GET", credentials: "include", mode: "cors",
          cache: "no-store", redirect: "error", signal: controller.signal,
        });
        let data = null;
        try { data = await response.json(); } catch { /* Ignore non-JSON server errors. */ }
        if (!response.ok) throw new Error(requestError(response, data));
        if (!Array.isArray(data?.records)) {
          throw new Error("The backend returned an unexpected rent-record response.");
        }
        if (!controller.signal.aborted) setRecords(data.records);
      } catch (caught) {
        if (!controller.signal.aborted) {
          setRecords([]);
          setError(caught instanceof Error ? caught.message : "Unable to load rent records.");
        }
      } finally {
        if (!controller.signal.aborted) setLoading(false);
      }
    }

    loadRecords();
    return () => controller.abort();
  }, [isRenter, refreshCount]);

  const summary = useMemo(() => {
    let amountDue = 0;
    let totalPaid = 0;
    let outstanding = 0;
    let overdue = 0;
    for (const record of records) {
      amountDue += cents(record.amount_due) ?? 0;
      totalPaid += cents(record.total_paid) ?? 0;
      outstanding += cents(record.balance_due) ?? 0;
      if (record.payment_status === "overdue") overdue += 1;
    }
    return { amountDue, totalPaid, outstanding, overdue };
  }, [records]);

  const filtered = useMemo(() => {
    const query = search.trim().toLowerCase();
    const matches = records.filter((record) => {
      if (statusFilter === "outstanding") {
        if (!(cents(record.balance_due) > 0)) return false;
      } else if (statusFilter !== "all" && record.payment_status !== statusFilter) return false;
      if (!query) return true;
      return [record.property_name, record.room_label, record.billing_month, formatMonth(record.billing_month), record.charge_id]
        .some((part) => String(part ?? "").toLowerCase().includes(query));
    });
    return matches.sort((a, b) => {
      if (sort === "balance") return (cents(b.balance_due) ?? 0) - (cents(a.balance_due) ?? 0);
      const order = String(a.billing_month || "").localeCompare(String(b.billing_month || ""));
      return sort === "oldest" ? order : -order;
    });
  }, [records, search, statusFilter, sort]);

  function showOutstanding() {
    setSearch("");
    setStatusFilter("outstanding");
    panel.current?.focus({ preventScroll: true });
    panel.current?.scrollIntoView();
  }

  return (
    <section className="rp-page" aria-label="Rent Payments">
        <div className="rp-actions">
          {typeof onBack === "function" && (
            <button className="rp-btn" type="button" onClick={onBack}>
              <ArrowLeft size={17} /> Dashboard
            </button>
          )}
          {isRenter && (
            <button className="rp-btn" type="button" disabled={loading}
              onClick={() => setRefreshCount((count) => count + 1)}>
              {loading ? <LoadingSpinner size="small" inheritColor decorative /> : <RefreshCw size={16} />} Refresh
            </button>
          )}
        </div>

      {!isRenter ? (
        <StatePanel icon={ShieldCheck} heading="Renter access required"
          description="Only authenticated renter accounts can view their personal rent records." />
      ) : loading ? (
        <SkeletonRegion label="Loading rent records…">
          <SkeletonBanner actions={2} />
          <div className="rp-summary" style={{ marginTop: 16 }}>
            {[[FileText, "Total charges", "total"], [CheckCircle2, "Recorded paid", "paid"],
              [Wallet, "Outstanding balance", "partially_paid"], [Clock3, "Overdue charges", "overdue"]]
              .map(([Icon, label, tone]) => (
                <div key={label} className={`rp-stat ${tone}`}>
                  <span><Icon size={18} />{label}</span>
                  <strong><Skeleton variant="title" width="70%" /></strong>
                </div>
              ))}
          </div>
          <div className="rp-panel">
            <h2><CreditCard size={21} /> Monthly rent charges</h2>
            <div className="rp-list">
              {[0, 1].map(index => (
                <div key={index} className="rp-entry dormora-ui-skeleton-stack">
                  <Skeleton variant="title" width="55%" />
                  <Skeleton width="85%" />
                  <Skeleton width="60%" />
                  <div className="rp-fields">
                    {[0, 1, 2].map(field => (
                      <div key={field} className="dormora-ui-skeleton-stack">
                        <Skeleton width="85%" />
                        <Skeleton variant="title" width="70%" height={22} />
                      </div>
                    ))}
                  </div>
                  <Skeleton width="100%" height={8} />
                </div>
              ))}
            </div>
          </div>
        </SkeletonRegion>
      ) : error ? (
        <StatePanel icon={AlertCircle} heading="Unable to load rent records" description={retrievalMessage(error)}>
          <button className="rp-btn primary" type="button"
            onClick={() => setRefreshCount((count) => count + 1)}>
            <RefreshCw size={16} /> Try Again
          </button>
        </StatePanel>
      ) : (
        <>
          <Overview records={records} summary={summary} onHistory={onHistory} onOutstanding={showOutstanding} />
          {records.length > 0 && (
            <>
              <div className="rp-summary" aria-label="Totals across all rent charges">
                {[
                  [FileText, "Total charges", pesoFromCents(summary.amountDue), "total"],
                  [CheckCircle2, "Recorded paid", pesoFromCents(summary.totalPaid), "paid"],
                  [Wallet, "Outstanding balance", pesoFromCents(summary.outstanding), "partially_paid"],
                  [Clock3, "Overdue charges", summary.overdue, "overdue"],
                ].map(([Icon, label, value, tone]) => (
                  <div key={label} className={`rp-stat ${tone}`}>
                    <span><Icon size={18} />{label}</span>
                    <strong>{value}</strong>
                  </div>
                ))}
              </div>
              <div className="rp-panel" ref={panel} tabIndex={-1}>
                <h2><CreditCard size={21} /> Monthly rent charges</h2>
                <div className="rp-toolbar">
                  <label className="rp-search">
                    <Search size={18} />
                    <input type="search" aria-label="Search rent records"
                      placeholder="Search property, room, or billing month"
                      maxLength={100} value={search}
                      onChange={(event) => setSearch(event.target.value)} />
                    {search && <button type="button" aria-label="Clear search"
                      onClick={() => setSearch("")}><X size={15} /></button>}
                  </label>
                  <select aria-label="Filter rent status" value={statusFilter}
                    onChange={event => setStatusFilter(event.target.value)}>
                    <option value="all">All statuses</option>
                    <option value="outstanding">Outstanding</option>
                    {Object.entries(STATUS).map(([key, { label }]) => <option key={key} value={key}>{label}</option>)}
                  </select>
                  <select aria-label="Sort charges" value={sort} onChange={event => setSort(event.target.value)}>
                    <option value="newest">Newest month</option>
                    <option value="oldest">Oldest month</option>
                    <option value="balance">Highest balance</option>
                  </select>
                </div>
                <p role="status">{filtered.length} of {records.length} {records.length === 1 ? "charge" : "charges"} shown. Totals include all charges.</p>
                {filtered.length === 0 ? (
                  <StatePanel icon={Search} heading="No matching rent charges"
                    description="Try a different search or status filter.">
                    <button type="button" className="rp-btn" onClick={() => {
                      setSearch(""); setStatusFilter("all");
                    }}>Clear Filters</button>
                  </StatePanel>
                ) : (
                  <div className="rp-list">
                    {filtered.map((record) => (
                      <ChargeCard key={record.charge_id} record={record} />
                    ))}
                  </div>
                )}
              </div>
            </>
          )}
          <p className="rp-notice"><ShieldCheck size={18} />
            Property owners record payments received outside Dormora. Contact your property owner if a payment looks incorrect.
          </p>
        </>
      )}
    </section>
  );
}
