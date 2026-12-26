/**
 * DORMORA — SYSTEM FUNCTIONALITY FILE 46
 * CREATE: frontend/src/components/owner/RentRecords.jsx
 *
 * Owner-only rent ledger, monthly charge creation, payment recording,
 * and individual charge payment history.
 *
 * Backend: File 44 /api/rent-records and File 36 /api/tenancies/owner.
 * Security: session cookies; GET /api/csrf + X-CSRF-Token for POST.
 * No online transactions or automatic monthly billing take place here.
 * File 47 will connect this page to RoleHome.jsx.
 */

import Skeleton, { SkeletonRegion, SkeletonRecord } from "../ui/Skeleton.jsx";
import LoadingSpinner from "../ui/LoadingSpinner.jsx";
import OwnerFeatureHeader from "./OwnerFeatureHeader.jsx";
import "../../styles/components/owner-feature-header.css";
import { DORMORA_API_BASE_URL } from "../../services/dormoraApi.js";
import "../../styles/components/rent-records.css";
import { useEffect, useMemo, useRef, useState } from "react";
import {
  ArrowLeft, Banknote, Building2, CheckCircle2,
  ChevronDown, ChevronUp, CircleAlert, ClipboardList, Clock3,
  CreditCard, History, Plus, Receipt, RefreshCw, Search, ShieldCheck,
  Wallet,
} from "lucide-react";

function retrievalMessage(message, fallback) {
  if (/^(failed to fetch|networkerror.*|load failed|network request failed)$/i.test(message || "")) {
    return typeof navigator !== "undefined" && navigator.onLine === false
      ? "Check your internet connection and try again." : fallback;
  }
  return message || fallback;
}

const API_BASE = DORMORA_API_BASE_URL;
const RENT_PATH = "/api/rent-records";
const STATUS_LABELS = {
  pending: "Pending",
  partially_paid: "Partially Paid",
  paid: "Paid",
  overdue: "Overdue",
};
const METHOD_LABELS = {
  cash: "Cash",
  bank_transfer: "Bank transfer",
  e_wallet: "E-wallet",
  other: "Other",
};

async function requestJSON(path, options = {}) {
  const response = await fetch(`${API_BASE}${path}`, {
    method: "GET",
    mode: "cors",
    credentials: "include",
    cache: "no-store",
    redirect: "error",
    ...options,
  });
  let data = null;
  try { data = await response.json(); } catch { /* Never display raw HTML errors. */ }
  return { response, data };
}

function apiError(response, data, fallback) {
  if (response.status === 401) return "Your session expired. Please sign in again.";
  if (response.status === 403) return "Access denied. Check your owner session and CSRF token.";
  if (response.status === 404) return "This tenancy or rent record is unavailable.";
  if (response.status === 409) return typeof data?.detail === "string" ? data.detail : "This record has changed. Refresh before continuing.";
  if (response.status === 422) return "Invalid details. Please review your form.";
  if (response.status === 429) return "Too many requests. Please try again later.";
  if (response.status < 500 && typeof data?.detail === "string") return data.detail;
  return fallback;
}

function toCents(value) {
  const raw = String(value ?? "").trim();
  if (!/^[0-9]{1,10}(?:\.[0-9]{1,2})?$/.test(raw)) return null;
  const [whole, decimal = ""] = raw.split(".");
  const cents = Number(whole) * 100 + Number(decimal.padEnd(2, "0"));
  return Number.isSafeInteger(cents) ? cents : null;
}

function peso(value) {
  const cents = toCents(value);
  if (cents === null) return "—";
  return new Intl.NumberFormat("en-PH", {
    style: "currency", currency: "PHP", minimumFractionDigits: 2, maximumFractionDigits: 2,
  }).format(cents / 100);
}

function phToday() {
  const pieces = new Intl.DateTimeFormat("en-US", {
    timeZone: "Asia/Manila", year: "numeric", month: "2-digit", day: "2-digit",
  }).formatToParts(new Date());
  const get = (type) => pieces.find((piece) => piece.type === type)?.value || "";
  return `${get("year")}-${get("month")}-${get("day")}`;
}

function displayDate(value) {
  if (!value) return "—";
  const matched = String(value).match(/^(\d{4})-(\d{2})-(\d{2})/);
  if (!matched) return "—";
  const date = new Date(Number(matched[1]), Number(matched[2]) - 1, Number(matched[3]));
  if (Number.isNaN(date.getTime())) return "—";
  return new Intl.DateTimeFormat("en-PH", {
    month: "short", day: "numeric", year: "numeric",
  }).format(date);
}

function displayMonth(value) {
  const matched = String(value || "").match(/^(\d{4})-(\d{2})/);
  if (!matched) return "Unknown month";
  const date = new Date(Number(matched[1]), Number(matched[2]) - 1, 1);
  return new Intl.DateTimeFormat("en-PH", { month: "long", year: "numeric" }).format(date);
}

function StatusPill({ status: current }) {
  const Icon = current === "paid" ? CheckCircle2 : current === "overdue" ? CircleAlert : Clock3;
  return <span className={`rr-pill ${current || "pending"}`}><Icon size={13} />{STATUS_LABELS[current] || "Pending"}</span>;
}

function Empty({ icon: Icon = ClipboardList, heading, detail, children }) {
  return <div className="rr-state"><Icon size={29}/><h3>{heading}</h3><p>{detail}</p>{children}</div>;
}

export default function RentRecords({ account, onBack }) {
  const isOwner = account?.role === "property_owner";
  const busyRef = useRef(false);
  const [tenancies, setTenancies] = useState([]);
  const [records, setRecords] = useState([]);
  const [loading, setLoading] = useState(true);
  const [loadError, setLoadError] = useState("");
  const [notice, setNotice] = useState(null);
  const [revision, setRevision] = useState(0);
  const [uncertain, setUncertain] = useState(false);
  const [verifiedRefresh, setVerifiedRefresh] = useState(false);
  const [savingCharge, setSavingCharge] = useState(false);
  const [savingPayment, setSavingPayment] = useState(false);
  const [tenancyId, setTenancyId] = useState("");
  const [billingMonth, setBillingMonth] = useState(phToday().slice(0, 7));
  const [chargeId, setChargeId] = useState("");
  const [amount, setAmount] = useState("");
  const [method, setMethod] = useState("cash");
  const [paidOn, setPaidOn] = useState(phToday());
  const [note, setNote] = useState("");
  const [confirmPayment, setConfirmPayment] = useState(false);
  const [search, setSearch] = useState("");
  const [statusFilter, setStatusFilter] = useState("all");
  const [openedHistory, setOpenedHistory] = useState(null);
  const [historyState, setHistoryState] = useState({ loading: false, rows: [], error: "" });
  const [historyRevision, setHistoryRevision] = useState(0);

  const paymentPanel = useRef(null);
  const activeTenancies = useMemo(
    () => tenancies.filter((item) => item.status === "active"),
    [tenancies]
  );
  const selectedTenancy = activeTenancies.find((item) => String(item.id) === tenancyId) || null;
  const outstanding = useMemo(
    () => records.filter((item) => (toCents(item.balance_due) ?? 0) > 0),
    [records]
  );
  const selectedCharge = outstanding.find((item) => String(item.charge_id) === chargeId) || null;

  useEffect(() => {
    if (!isOwner) {
      setLoading(false);
      setTenancies([]);
      setRecords([]);
      return undefined;
    }
    const controller = new AbortController();
    async function load() {
      setLoading(true);
      setLoadError("");
      try {
        const [tenanciesResponse, ledgerResponse] = await Promise.all([
          requestJSON("/api/tenancies/owner", { signal: controller.signal }),
          requestJSON(`${RENT_PATH}/owner`, { signal: controller.signal }),
        ]);
        if (!tenanciesResponse.response.ok) {
          throw new Error(apiError(tenanciesResponse.response, tenanciesResponse.data, "Unable to load tenant assignments."));
        }
        if (!ledgerResponse.response.ok) {
          throw new Error(apiError(ledgerResponse.response, ledgerResponse.data, "Unable to load rent records."));
        }
        if (!Array.isArray(tenanciesResponse.data?.tenancies) || !Array.isArray(ledgerResponse.data?.records)) {
          throw new Error("Unexpected rent data returned by the backend.");
        }
        if (controller.signal.aborted) return;
        const nextTenancies = tenanciesResponse.data.tenancies;
        const nextRecords = ledgerResponse.data.records;
        setTenancies(nextTenancies);
        setRecords(nextRecords);
        const available = nextTenancies.filter((item) => item.status === "active");
        setTenancyId((previous) => {
          if (available.some((item) => String(item.id) === previous)) return previous;
          return available.length ? String(available[0].id) : "";
        });
        setChargeId((previous) => {
          if (nextRecords.some((row) => String(row.charge_id) === previous && (toCents(row.balance_due) ?? 0) > 0)) return previous;
          return "";
        });
        if (uncertain) setVerifiedRefresh(true);
      } catch (error) {
        if (!controller.signal.aborted) setLoadError(error?.message || "Could not reach the Dormora backend.");
      } finally {
        if (!controller.signal.aborted) setLoading(false);
      }
    }
    load();
    return () => controller.abort();
  }, [isOwner, revision]); // Only explicit refreshes reload the ledger.

  // Keep a newly selected billing month on or after the move-in month.
  useEffect(() => {
    if (!selectedTenancy) return;
    const startMonth = String(selectedTenancy.move_in_date || "").slice(0, 7);
    const defaultMonth = startMonth > phToday().slice(0, 7)
      ? startMonth : phToday().slice(0, 7);
    setBillingMonth((previous) => previous && previous >= startMonth ? previous : defaultMonth);
  }, [selectedTenancy?.id, selectedTenancy?.move_in_date]);

  useEffect(() => {
    if (!isOwner || openedHistory === null) return undefined;
    const controller = new AbortController();
    async function loadHistory() {
      setHistoryState({ loading: true, rows: [], error: "" });
      try {
        const { response, data } = await requestJSON(
          `${RENT_PATH}/charges/${openedHistory}/payments`,
          { signal: controller.signal }
        );
        if (!response.ok) throw new Error(apiError(response, data, "Unable to load payment history."));
        if (!Array.isArray(data?.payments)) throw new Error("Invalid payment history returned.");
        if (!controller.signal.aborted) setHistoryState({ loading: false, rows: data.payments, error: "" });
      } catch (error) {
        if (!controller.signal.aborted) setHistoryState({ loading: false, rows: [], error: error?.message || "Unable to load payments." });
      }
    }
    loadHistory();
    return () => controller.abort();
  }, [isOwner, openedHistory, historyRevision]);

  const visibleRecords = useMemo(() => {
    const needle = search.trim().toLowerCase();
    return records.filter((item) => {
      if (statusFilter !== "all" && item.payment_status !== statusFilter) return false;
      return !needle || [
        item.property_name, item.renter_username, item.room_label,
        item.billing_month, String(item.charge_id),
      ].some((value) => String(value ?? "").toLowerCase().includes(needle));
    });
  }, [records, search, statusFilter]);

  const totals = useMemo(() => {
    return records.reduce((acc, item) => {
      acc.due += toCents(item.amount_due) || 0;
      acc.paid += toCents(item.total_paid) || 0;
      acc.balance += toCents(item.balance_due) || 0;
      if (item.payment_status === "overdue") acc.overdue += 1;
      return acc;
    }, { due: 0, paid: 0, balance: 0, overdue: 0 });
  }, [records]);

  function refresh() { setRevision((n) => n + 1); }

  async function securePost(path, payload, markDispatched) {
    const csrf = await requestJSON("/api/csrf");
    if (!csrf.response.ok || typeof csrf.data?.csrf_token !== "string" || !csrf.data.csrf_token) {
      throw new Error(apiError(csrf.response, csrf.data, "Unable to obtain a signed CSRF token."));
    }
    markDispatched();
    return requestJSON(path, {
      method: "POST",
      headers: { "Content-Type": "application/json", "X-CSRF-Token": csrf.data.csrf_token },
      body: JSON.stringify(payload),
    });
  }

  async function createCharge(event) {
    event.preventDefault();
    if (!isOwner || busyRef.current || loading || loadError || uncertain || !selectedTenancy) return;
    const month = billingMonth.trim();
    if (!/^\d{4}-\d{2}$/.test(month)) {
      setNotice({ error: true, text: "Choose a valid billing month." }); return;
    }
    if (month < String(selectedTenancy.move_in_date || "").slice(0, 7)) {
      setNotice({ error: true, text: "The billing month cannot be before the renter's move-in month." }); return;
    }
    if (records.some((row) => Number(row.tenancy_id) === selectedTenancy.id && String(row.billing_month).startsWith(month))) {
      setNotice({ error: true, text: "This tenancy already has a rent charge for that month." }); return;
    }
    busyRef.current = true;
    setSavingCharge(true);
    setNotice(null);
    let dispatched = false;
    try {
      const { response, data } = await securePost(`${RENT_PATH}/charges`, {
        tenancy_id: selectedTenancy.id,
        billing_month: month,
      }, () => { dispatched = true; });
      if (!response.ok) {
        setNotice({ error: true, text: apiError(response, data, "Could not create the monthly charge.") });
        if ([404, 409].includes(response.status)) refresh();
        return;
      }
      setNotice({ error: false, text: `Monthly rent charge #${data?.charge?.id ?? ""} created. No payment was recorded.` });
      refresh();
    } catch (error) {
      if (dispatched) {
        setUncertain(true);
        setVerifiedRefresh(false);
        setNotice({ error: true, text: "The connection ended after the charge request was sent. It may have been created. Refresh the ledger and verify the month before doing anything else." });
      } else {
        setNotice({ error: true, text: error?.message || "Could not prepare the secure request." });
      }
    } finally {
      busyRef.current = false;
      setSavingCharge(false);
    }
  }

  async function recordPayment(event) {
    event.preventDefault();
    if (!isOwner || busyRef.current || loading || loadError || uncertain || !selectedCharge) return;
    const cents = toCents(amount);
    const remaining = toCents(selectedCharge.balance_due);
    if (cents === null || cents <= 0 || remaining === null || cents > remaining) {
      setNotice({ error: true, text: `Enter a positive payment amount no greater than the remaining balance (${peso(selectedCharge.balance_due)}).` });
      setConfirmPayment(false);
      return;
    }
    if (paidOn && paidOn > phToday()) {
      setNotice({ error: true, text: "The payment date cannot be in the future." });
      setConfirmPayment(false);
      return;
    }
    if (note.trim().length > 200) {
      setNotice({ error: true, text: "Payment note must not exceed 200 characters." });
      setConfirmPayment(false);
      return;
    }
    if (!confirmPayment) {
      setConfirmPayment(true);
      return;
    }
    busyRef.current = true;
    setSavingPayment(true);
    setNotice(null);
    let dispatched = false;
    try {
      const { response, data } = await securePost(`${RENT_PATH}/payments`, {
        charge_id: selectedCharge.charge_id,
        amount: amount.trim(),
        payment_method: method,
        paid_on: paidOn || null,
        reference_note: note.trim() || null,
      }, () => { dispatched = true; });
      if (!response.ok) {
        setNotice({ error: true, text: apiError(response, data, "Could not record the payment.") });
        setConfirmPayment(false);
        if ([404, 409].includes(response.status)) refresh();
        return;
      }
      setNotice({ error: false, text: `Payment #${data?.payment?.id ?? ""} recorded. This is a manual record of money received, not an online transaction.` });
      setConfirmPayment(false);
      setAmount("");
      setNote("");
      setOpenedHistory(selectedCharge.charge_id);
      setHistoryRevision((n) => n + 1);
      refresh();
    } catch (error) {
      setConfirmPayment(false);
      if (dispatched) {
        setUncertain(true);
        setVerifiedRefresh(false);
        setOpenedHistory(selectedCharge.charge_id);
        setHistoryRevision((n) => n + 1);
        setNotice({ error: true, text: "Connection failed after sending the payment. It may have been recorded. Refresh the rent ledger AND check this charge's Payment History before attempting another payment." });
      } else {
        setNotice({ error: true, text: error?.message || "Could not prepare the secure request." });
      }
    } finally {
      busyRef.current = false;
      setSavingPayment(false);
    }
  }

  if (!isOwner) return <section className="rr-page">
    <Empty icon={ShieldCheck} heading="Property owner access required" detail="Rent Records is available only to property owner accounts." />
  </section>;

  return <section className="rr-page">

    <div className="rr-header" style={{ display: "block" }}>
      <OwnerFeatureHeader
        title="Rent Records"
        description="Create monthly rent charges and record payments received from tenants."
        illustration={(
          <svg viewBox="0 0 210 148" aria-hidden="true" fill="none" strokeLinejoin="round" strokeLinecap="round">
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
        )}
        actions={(
          <>
            {typeof onBack === "function" && <button className="rr-btn" type="button" onClick={onBack}><ArrowLeft size={16}/> Dashboard</button>}
        <button className="rr-btn" type="button" disabled={loading || savingCharge || savingPayment} onClick={refresh}>
          {loading ? <LoadingSpinner size="small" decorative inheritColor/> : <RefreshCw size={16}/>} Refresh
        </button>
          </>
        )}
      />
    </div>

    {notice && <div className={`rr-notice ${notice.error ? "error" : ""}`} role={notice.error ? "alert" : "status"}>
      {notice.error ? <CircleAlert size={18}/> : <CheckCircle2 size={18}/>}<span>{notice.text}</span>
    </div>}

    {uncertain && <div className="rr-notice error" role="alert">
      <CircleAlert size={18}/><div>
        <strong>Action needs verification.</strong>
        <p className="rr-muted" style={{marginTop:5}}>Refresh the ledger and inspect the charge or payment history before allowing another write.</p>
        {verifiedRefresh && <button className="rr-btn" type="button" style={{marginTop:10}}
          onClick={() => { setUncertain(false); setVerifiedRefresh(false); }}>
          I verified the records — unlock forms
        </button>}
      </div>
    </div>}

    {loading ? <SkeletonRegion label="Loading rent records…">
        <section className="rr-summary">
          {["Total Charges", "Total Paid", "Outstanding", "Overdue Charges"].map(label => <div className="rr-stat" key={label}>
            <div className="rr-stat-heading">{label}</div><Skeleton variant="title" width="65%"/>
          </div>)}
        </section>
        <div className="rr-panel dormora-ui-skeleton-stack" style={{padding: 20}}>
          <Skeleton variant="title" width="55%"/>
          <Skeleton variant="title" width="45%"/>
        </div>
        <div className="rr-list" style={{marginTop: 16}}>
          {[1, 2, 3].map(index => <article className="rr-entry dormora-ui-skeleton-stack" key={index}>
            <SkeletonRecord/>
            <div className="rr-values">
              {[1, 2, 3, 4].map(field => <div className="dormora-ui-skeleton-stack" key={field}><Skeleton width="70%"/><Skeleton variant="title" width="85%" height={20}/></div>)}
            </div>
            <Skeleton variant="button"/>
          </article>)}
        </div>
      </SkeletonRegion>
      : loadError ? <Empty icon={CircleAlert} heading="Rent records unavailable" detail={retrievalMessage(loadError, "Unable to retrieve rent records. Please try again in a moment.")}>
        <button className="rr-btn" type="button" onClick={refresh}><RefreshCw size={16}/> Try Again</button>
      </Empty> : <>
        <section className="rr-summary" aria-label="Rent ledger totals">
          {[
            ["Total Charges", records.length, ClipboardList],
            ["Total Paid", peso((totals.paid / 100).toFixed(2)), CheckCircle2],
            ["Outstanding", peso((totals.balance / 100).toFixed(2)), Wallet],
            ["Overdue Charges", totals.overdue, Clock3],
          ].map(([label, value, Icon]) => <div className="rr-stat" key={label}>
            <div className="rr-stat-heading"><Icon size={17}/>{label}</div><strong>{value}</strong>
          </div>)}
        </section>

        <details className="rr-panel rr-task">
          <summary>
            <Plus size={19}/> Create Monthly Charge
            <span>{activeTenancies.length} active {activeTenancies.length === 1 ? "tenancy" : "tenancies"}</span><ChevronDown size={17}/>
          </summary>
          <p className="rr-muted">Select an active tenancy and the rent month. Dormora bills the agreed monthly amount without automatic prorating.</p>
          {!activeTenancies.length ? <Empty icon={Building2} heading="No active tenancies" detail="Assign a renter in Tenant Management before generating rent charges." />
            : <form className="rr-form" onSubmit={createCharge}>
              <div className="rr-field"><label htmlFor="rr-tenancy">Active tenancy *</label>
                <select id="rr-tenancy" value={tenancyId} required disabled={savingCharge || savingPayment || uncertain}
                  onChange={(event) => {
                    const value = event.target.value;
                    const selected = activeTenancies.find((row) => String(row.id) === value);
                    setTenancyId(value);
                    const moveMonth = String(selected?.move_in_date || "").slice(0, 7);
                    setBillingMonth(moveMonth > phToday().slice(0, 7) ? moveMonth : phToday().slice(0, 7));
                  }}>
                  {activeTenancies.map((item) => <option key={item.id} value={String(item.id)}>
                    {item.property_name || `Property #${item.property_id}`} — {item.room_label} — {item.renter_username || `Renter #${item.renter_user_id}`}
                  </option>)}
                </select>
                {selectedTenancy && <small>Agreed rent: {peso(selectedTenancy.monthly_rent)} · Due on day {selectedTenancy.rent_due_day} · Move-in: {displayDate(selectedTenancy.move_in_date)}</small>}
              </div>
              <div className="rr-field"><label htmlFor="rr-billing-month">Billing month *</label>
                <input id="rr-billing-month" type="month" required value={billingMonth}
                  min={String(selectedTenancy?.move_in_date || "").slice(0, 7) || undefined}
                  onChange={(event) => setBillingMonth(event.target.value)}
                  disabled={savingCharge || savingPayment || uncertain}/>
                <small>One rent charge per tenancy per billing month.</small>
              </div>
              <div className="rr-form-end">
                <span className="rr-muted">Charge creation does not collect a payment.</span>
                <button className="rr-btn primary" type="submit" disabled={!selectedTenancy || savingCharge || savingPayment || uncertain}>
                  {savingCharge ? <LoadingSpinner size="small" decorative inheritColor/> : <Plus size={16}/>} {savingCharge ? "Creating..." : "Create Charge"}
                </button>
              </div>
            </form>}
        </details>

        <details className="rr-panel rr-task" ref={paymentPanel}>
          <summary>
            <Banknote size={19}/> Record Received Payment
            <span>{outstanding.length ? `${outstanding.length} open charge${outstanding.length === 1 ? "" : "s"}` : "No balance due"}</span><ChevronDown size={17}/>
          </summary>
          <p className="rr-muted">Record a payment only after confirming the tenant has actually paid. Partial payments are supported.</p>
          {!outstanding.length ? <Empty icon={Receipt} heading="No outstanding rent charges" detail="Create a charge first, or all existing rent charges are already fully paid." />
            : <form className="rr-form" onSubmit={recordPayment}>
              <div className="rr-field wide"><label htmlFor="rr-charge">Unpaid rent charge *</label>
                <select id="rr-charge" value={chargeId} required disabled={savingCharge || savingPayment || uncertain}
                  onChange={(event) => {setChargeId(event.target.value);setConfirmPayment(false);setAmount("");}}>
                  <option value="">Select a charge to record payment</option>
                  {outstanding.map((item) => <option value={String(item.charge_id)} key={item.charge_id}>
                    {item.property_name} — {item.room_label} — {item.renter_username} — {displayMonth(item.billing_month)} — Balance {peso(item.balance_due)}
                  </option>)}
                </select>
                {selectedCharge && <small>Charge #{selectedCharge.charge_id} · Due {displayDate(selectedCharge.due_date)} · Outstanding {peso(selectedCharge.balance_due)}</small>}
              </div>
              <div className="rr-field"><label htmlFor="rr-amount">Amount received (₱) *</label>
                <input id="rr-amount" type="text" inputMode="decimal" required maxLength={24} placeholder="e.g. 2000.00"
                  value={amount} disabled={savingCharge || savingPayment || uncertain}
                  onChange={(event) => {setAmount(event.target.value);setConfirmPayment(false);}}/>
                <small>Cannot exceed the outstanding balance.</small>
              </div>
              <div className="rr-field"><label htmlFor="rr-method">Payment method *</label>
                <select id="rr-method" value={method} disabled={savingCharge || savingPayment || uncertain}
                  onChange={(event) => {setMethod(event.target.value);setConfirmPayment(false);}}>
                  {Object.entries(METHOD_LABELS).map(([value, label]) => <option key={value} value={value}>{label}</option>)}
                </select>
              </div>
              <div className="rr-field"><label htmlFor="rr-paid-on">Date received</label>
                <input id="rr-paid-on" type="date" value={paidOn} max={phToday()}
                  disabled={savingCharge || savingPayment || uncertain}
                  onChange={(event) => {setPaidOn(event.target.value);setConfirmPayment(false);}}/>
                <small>Leave blank to record today's date in Philippine time.</small>
              </div>
              <div className="rr-field"><label htmlFor="rr-note">Reference or note (optional)</label>
                <input id="rr-note" value={note} maxLength={200} placeholder="e.g. Cash receipt #15"
                  disabled={savingCharge || savingPayment || uncertain}
                  onChange={(event) => {setNote(event.target.value);setConfirmPayment(false);}}/>
              </div>
              {confirmPayment && selectedCharge && <div className="rr-confirm" role="status">
                <strong>Confirm payment for {selectedCharge.renter_username || `Renter #${selectedCharge.renter_user_id}`} &middot; {selectedCharge.room_label}</strong>
              <p className="rr-muted">Confirm that {peso(amount)} was actually received for charge #{selectedCharge.charge_id} ({displayMonth(selectedCharge.billing_month)}) via {METHOD_LABELS[method]}. This creates an append-only payment record and cannot be deleted through this page.</p>
                <div className="rr-actions">
                  <button className="rr-btn" type="button" onClick={() => setConfirmPayment(false)} disabled={savingPayment}>Cancel</button>
                  <button className="rr-btn primary" type="submit" disabled={savingPayment || uncertain}>{savingPayment ? <LoadingSpinner size="small" decorative inheritColor/> : <CheckCircle2 size={16}/>} {savingPayment ? "Saving..." : "Confirm Payment Received"}</button>
                </div>
              </div>}
              {!confirmPayment && <div className="rr-form-end">
                <span className="rr-muted">This does not transfer money or process an online payment.</span>
                <button className="rr-btn primary" type="submit" disabled={!selectedCharge || savingCharge || savingPayment || uncertain}>
                  <CreditCard size={16}/> Review Payment
                </button>
              </div>}
            </form>}
        </details>

        <section className="rr-panel" aria-labelledby="rr-ledger-title">
          <div className="rr-panel-head"><div><h2 id="rr-ledger-title"><History size={20}/> Monthly Rent Ledger</h2>
            <p>Pending, partially paid, paid and overdue statuses are calculated using Philippine time.</p></div>
            <span className="rr-muted" role="status">{visibleRecords.length} of {records.length} shown</span>
          </div>
          <div className="rr-toolbar">
            <label className="rr-search"><Search size={17}/><input type="search" value={search}
              onChange={(event) => setSearch(event.target.value)} aria-label="Search rent records"
              placeholder="Search tenant, property, room or billing month"/></label>
            <select className="rr-filter" aria-label="Filter rent status" value={statusFilter}
              onChange={(event) => setStatusFilter(event.target.value)}>
              <option value="all">All statuses</option>
              {Object.entries(STATUS_LABELS).map(([value, label]) => <option key={value} value={value}>{label}</option>)}
            </select>
          </div>
          {visibleRecords.length === 0 ? <Empty icon={ClipboardList} heading="No rent records found"
            detail={records.length === 0 ? "Create your first monthly charge using an active tenancy above." : "No charges match your current search and status filter."}>
              {(search || statusFilter !== "all") && <button type="button" className="rr-btn"
                onClick={() => { setSearch(""); setStatusFilter("all"); }}>Clear filters</button>}
            </Empty>
            : <div className="rr-list">{visibleRecords.map((item) => {
              const expanded = openedHistory === item.charge_id;
              return <article className="rr-entry" data-rent-status={item.payment_status} key={item.charge_id}>
                <div className="rr-entry-top">
                  <div><h3>{item.property_name || `Property #${item.property_id}`} · {item.room_label}</h3>
                    <div className="rr-entry-sub">{item.renter_username || `Renter #${item.renter_user_id}`} · {displayMonth(item.billing_month)} · Charge #{item.charge_id}</div></div>
                  <StatusPill status={item.payment_status}/>
                </div>
                <div className="rr-values">
                  {[
                    ["Amount Due", peso(item.amount_due)],
                    ["Total Paid", peso(item.total_paid)],
                    ["Balance", peso(item.balance_due)],
                    ["Due Date", displayDate(item.due_date)],
                  ].map(([label, value]) => <div key={label}><div className="rr-value-label">{label}</div>
                    <div className="rr-value-amount">{value}</div></div>)}
                </div>
                <div className="rr-entry-actions">
                  <button type="button" className="rr-btn" aria-expanded={expanded} onClick={() => setOpenedHistory(expanded ? null : item.charge_id)}>
                    {expanded ? <ChevronUp size={16}/> : <ChevronDown size={16}/>} {expanded ? "Hide" : "View"} Payment History
                  </button>
                  {(toCents(item.balance_due) ?? 0) > 0 && <button className="rr-btn" type="button"
                    disabled={savingCharge || savingPayment || uncertain} onClick={() => {
                      setChargeId(String(item.charge_id));setAmount("");setConfirmPayment(false);
                      paymentPanel.current.open = true;
                      paymentPanel.current.scrollIntoView({ block: "start" });
                      paymentPanel.current.querySelector("#rr-amount")?.focus({ preventScroll: true });
                    }}><Wallet size={16}/> Record Payment</button>}
                </div>
                {expanded && <div className="rr-history">
                  {historyState.loading ? <SkeletonRegion label="Loading payment history…" className="dormora-ui-skeleton-stack"><SkeletonRecord/><SkeletonRecord/></SkeletonRegion>
                    : historyState.error ? <div className="rr-note" role="alert">{retrievalMessage(historyState.error, "Unable to retrieve payment history. Please try again.")}<div style={{marginTop:9}}>
                      <button type="button" className="rr-btn" onClick={() => setHistoryRevision((n) => n + 1)}>Retry</button></div></div>
                      : historyState.rows.length === 0 ? <p className="rr-muted">No payments recorded for this charge.</p>
                        : <div className="rr-history-list">{historyState.rows.map((payment) =>
                          <div className="rr-history-row" key={payment.id}>
                            <div><strong>Payment #{payment.id} · {METHOD_LABELS[payment.payment_method] || payment.payment_method}</strong>
                              <p>Received {displayDate(payment.paid_on)} · {payment.reference_note || "No reference note"}</p></div>
                            <strong>{peso(payment.amount)}</strong>
                          </div>)}</div>}
                </div>}
              </article>;
            })}</div>}
          <p className="rr-note" style={{marginTop:16}}><ShieldCheck size={16}/>
            Manual records only. The owner must verify payment outside Dormora before recording it. This page cannot edit or delete saved payment rows. The ledger shows up to 300 recent charges.
          </p>
        </section>
      </>}
  </section>;
}
