/**
 * DORMORA — SYSTEM FUNCTIONALITY FILE 56
 * REPLACE: frontend/src/components/renter/PaymentHistory.jsx
 *
 * Renter's read-only owner-recorded rent payment history.
 * GET /api/rent-records/mine
 * GET /api/rent-records/charges/{charge_id}/payments
 *
 * Fixes Print / Save as PDF to exclude all unrelated app overlays,
 * including the global floating Account & Security shortcut.
 * Preserves the File 49 read-only APIs, summaries, and payment history.
 * This is an OWNER-RECORDED PAYMENT STATEMENT, not a bank-verified receipt.
 * No backend changes, database changes, or new dependencies are needed.
 */

import { DORMORA_API_BASE_URL } from "../../services/dormoraApi.js";
import { useEffect, useMemo, useState } from "react";
import {
  Clock3,
  AlertCircle,
  ArrowLeft,
  CalendarDays,
  CheckCircle2,
  CreditCard,
  FileText,
  History,
  Printer,
  Receipt,
  RefreshCw,
  ShieldCheck,
  Wallet,
} from "lucide-react";

import "../../styles/components/payment-history.css";
import Skeleton, { SkeletonBanner, SkeletonRegion, SkeletonRecord } from "../ui/Skeleton.jsx";
import LoadingSpinner from "../ui/LoadingSpinner.jsx";

const API_BASE = DORMORA_API_BASE_URL;
const RENT_API = `${API_BASE}/api/rent-records`;

// Mount global print isolation only while viewing Payment History.
const printStyles = `
@media print{
  /* Only Payment History content can be visible in the printed statement.
     This also hides floating controls created OUTSIDE RoleHome or this page. */
  body *{visibility:hidden!important}
  body .ph-page,body .ph-page *{visibility:visible!important}
  @page{size:A4;margin:14mm}
  html,body,#root{min-height:0!important;background:#fff!important;color:#111!important}
  .df-side,.df-top,.df-overlay,.df-mobile-menu,.ph-actions,.ph-field,.ph-select{display:none!important}
  .df-home{display:block!important;min-height:0!important;background:#fff!important;color:#111!important}
  .df-body{display:block!important;width:100%!important;min-width:0!important}
  .df-content{max-width:none!important;width:100%!important;margin:0!important;padding:0!important}
  .ph-page{width:100%!important;color:#111!important;background:#fff!important;font:10.5pt Arial,sans-serif!important}
  .ph-head{display:none!important}
  .ph-print-header{display:block!important;border-bottom:2px solid #222;padding-bottom:10px;margin-bottom:14px}
  .ph-print-header strong{display:block;font-size:21pt;letter-spacing:.5px}
  .ph-print-header span{display:block;margin-top:6px;font-size:10pt;color:#444!important}
  .ph-page *{color:#111!important;background:transparent!important;border-color:#ccc!important}
  .ph-page .ph-billing{display:block;padding:12px;border:1px solid #bbb}
  .ph-page .ph-overview{gap:8px;margin:12px 0}
  .ph-page .ph-stat{padding:10px}
  .ph-page .ph-stat-value{font-size:14pt}
  .ph-page .ph-ledger{font-size:9pt}
  .ph-page .ph-ledger :is(td,th){padding:8px}
  .ph-page :is(tr,.ph-notice,.ph-overview){break-inside:avoid}
  .ph-page .ph-panel-title{break-after:avoid}
}
`;

function toCents(value) {
  const raw = String(value ?? "").trim();
  if (!/^[0-9]{1,10}(?:\.[0-9]{1,2})?$/.test(raw)) return null;
  const [whole, fraction = ""] = raw.split(".");
  const result = Number(whole) * 100 + Number(fraction.padEnd(2, "0"));
  return Number.isSafeInteger(result) ? result : null;
}

function moneyFromCents(cents) {
  if (cents === null || !Number.isFinite(cents)) return "—";
  return new Intl.NumberFormat("en-PH", {
    style: "currency",
    currency: "PHP",
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  }).format(cents / 100);
}

function peso(value) {
  return moneyFromCents(toCents(value));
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
    year: "numeric", month: "long", day: "numeric",
  }).format(date);
}

function formatMonth(value) {
  const match = String(value || "").match(/^(\d{4})-(\d{2})-01$/);
  if (!match) return "Unknown billing month";
  const year = Number(match[1]);
  const month = Number(match[2]);
  if (month < 1 || month > 12) return "Unknown billing month";
  return new Intl.DateTimeFormat("en-PH", {
    year: "numeric", month: "long",
  }).format(new Date(year, month - 1, 1));
}

function methodName(value) {
  const names = {
    cash: "Cash",
    bank_transfer: "Bank Transfer",
    e_wallet: "E-Wallet",
    other: "Other",
  };
  return names[value] || "Not specified";
}

function statusName(value) {
  const names = {
    pending: "Pending",
    partially_paid: "Partially Paid",
    paid: "Paid",
    overdue: "Overdue",
  };
  return names[value] || "Unknown";
}

function apiError(response, data) {
  if (response.status === 401) return "Your session has expired. Please sign in again.";
  if (response.status === 403) return "Only an active renter can view this payment history.";
  if (response.status === 404) return "That rent charge is no longer available to your account.";
  if (response.status === 429) return "Too many requests. Please try again later.";
  if (response.status < 500 && typeof data?.detail === "string") return data.detail;
  return "Unable to retrieve the payment history from Dormora.";
}

async function fetchJson(url, signal) {
  const response = await fetch(url, {
    method: "GET",
    credentials: "include",
    mode: "cors",
    cache: "no-store",
    redirect: "error",
    signal,
  });
  let data = null;
  try { data = await response.json(); } catch { /* A server error may not return JSON. */ }
  if (!response.ok) throw new Error(apiError(response, data));
  return data;
}

function retrievalMessage(message) {
  if (/^(failed to fetch|networkerror.*|load failed|network request failed)$/i.test(message || "")) {
    return typeof navigator !== "undefined" && navigator.onLine === false
      ? "Check your internet connection and try again."
      : "Unable to retrieve payment history. Please try again in a moment.";
  }
  return message;
}

function PaymentRecordsSkeleton() {
  return (
    <SkeletonRegion label="Loading recorded payments…">
      <div className="dormora-ui-skeleton-stack" style={{ padding: 21 }}>
        {Array.from({ length: 3 }, (_, index) => (
          <SkeletonRecord key={index} />
        ))}
      </div>
    </SkeletonRegion>
  );
}

function StatePanel({ icon: Icon, heading, description, children }) {
  return (
    <div className="ph-empty" role="status">
      <Icon size={31} />
      <h3>{heading}</h3>
      <p>{description}</p>
      {children}
    </div>
  );
}

export default function PaymentHistory({ account, onBack }) {
  const isRenter = account?.role === "renter";
  const [charges, setCharges] = useState([]);
  const [selectedChargeId, setSelectedChargeId] = useState(null);
  const [loadingCharges, setLoadingCharges] = useState(isRenter);
  const [chargesError, setChargesError] = useState("");
  const [payments, setPayments] = useState([]);
  const [loadingPayments, setLoadingPayments] = useState(false);
  const [paymentsError, setPaymentsError] = useState("");
  const [loadedPaymentChargeId, setLoadedPaymentChargeId] = useState(null);
  const [refreshCount, setRefreshCount] = useState(0);

  useEffect(() => {
    if (!isRenter) {
      setCharges([]);
      setSelectedChargeId(null);
      setLoadingCharges(false);
      setChargesError("");
      return undefined;
    }

    const controller = new AbortController();
    setLoadingCharges(true);
    setChargesError("");

    async function loadCharges() {
      try {
        const data = await fetchJson(`${RENT_API}/mine`, controller.signal);
        if (!Array.isArray(data?.records)) {
          throw new Error("The server returned an unexpected rent-record response.");
        }
        if (controller.signal.aborted) return;
        setCharges(data.records);
        setSelectedChargeId((previous) => {
          if (previous !== null && data.records.some((item) => item.charge_id === previous)) {
            return previous;
          }
          const mostRecentWithPayments = data.records.find(
            (item) => (toCents(item.total_paid) ?? 0) > 0,
          );
          return mostRecentWithPayments?.charge_id ?? data.records[0]?.charge_id ?? null;
        });
      } catch (error) {
        if (controller.signal.aborted) return;
        setCharges([]);
        setSelectedChargeId(null);
        setChargesError(error instanceof Error ? error.message : "Unable to load rent records.");
      } finally {
        if (!controller.signal.aborted) setLoadingCharges(false);
      }
    }

    loadCharges();
    return () => controller.abort();
  }, [isRenter, refreshCount]);

  const selectedCharge = useMemo(
    () => charges.find((item) => item.charge_id === selectedChargeId) || null,
    [charges, selectedChargeId],
  );

  useEffect(() => {
    if (!isRenter || !selectedCharge) {
      setPayments([]);
      setPaymentsError("");
      setLoadedPaymentChargeId(null);
      setLoadingPayments(false);
      return undefined;
    }

    const controller = new AbortController();
    setLoadingPayments(true);
    setPaymentsError("");
    setPayments([]);
    setLoadedPaymentChargeId(null);

    async function loadPayments() {
      try {
        const data = await fetchJson(
          `${RENT_API}/charges/${encodeURIComponent(selectedCharge.charge_id)}/payments`,
          controller.signal,
        );
        if (!Array.isArray(data?.payments)) {
          throw new Error("The server returned an unexpected payment-history response.");
        }
        if (!controller.signal.aborted) {
          setPayments(data.payments);
          setLoadedPaymentChargeId(selectedCharge.charge_id);
        }
      } catch (error) {
        if (!controller.signal.aborted) {
          setPaymentsError(error instanceof Error ? error.message : "Unable to load payment history.");
          setLoadedPaymentChargeId(null);
        }
      } finally {
        if (!controller.signal.aborted) setLoadingPayments(false);
      }
    }

    loadPayments();
    return () => controller.abort();
  }, [isRenter, selectedChargeId, selectedCharge, refreshCount]);

  const paidForMonth = useMemo(
    () => payments.reduce((sum, payment) => sum + (toCents(payment.amount) ?? 0), 0),
    [payments],
  );

  const StatusIcon = { paid: CheckCircle2, pending: Clock3, partially_paid: Wallet, overdue: AlertCircle }[selectedCharge?.payment_status] || AlertCircle;
  const printReady = isRenter && !loadingCharges && !loadingPayments &&
    !chargesError && !paymentsError && selectedCharge !== null &&
    loadedPaymentChargeId === selectedCharge.charge_id;

  function printStatement() {
    if (!printReady) return;
    window.print();
  }

  return (
    <section className="ph-page" aria-label="Payment History">
      <style>{printStyles}</style>
      {printReady && (
        <div className="ph-print-header" aria-hidden="true">
          <strong>DORMORA</strong>
          <span>Owner-Recorded Rent Payment Statement — Not a Bank-Verified Receipt</span>
        </div>
      )}
      <div className="ph-head">
        <div className="ph-actions">
          {typeof onBack === "function" && (
            <button type="button" className="ph-btn" onClick={onBack}>
              <ArrowLeft size={16} /> Dashboard
            </button>
          )}
          {isRenter && (
            <button type="button" className="ph-btn" disabled={loadingCharges || loadingPayments}
              onClick={() => setRefreshCount((count) => count + 1)}>
              {loadingCharges || loadingPayments
                ? <LoadingSpinner size="small" inheritColor decorative />
                : <RefreshCw size={16} />} Refresh
            </button>
          )}
          {isRenter && (
            <button type="button" className="ph-btn primary" disabled={!printReady}
              title={printReady ? "Print or save the selected month's statement as PDF" : "Load the selected billing month's payments before printing"}
              onClick={printStatement}>
              <Printer size={16} /> Print / Save PDF
            </button>
          )}
        </div>
      </div>

      {!isRenter ? (
        <StatePanel icon={ShieldCheck} heading="Renter access required"
          description="Only an authenticated renter can view personal payment history." />
      ) : loadingCharges ? (
        <SkeletonRegion label="Loading rent history…">
          <SkeletonBanner actions={0} illustration={false} />
          <div className="ph-overview">
            {["Monthly rent", "Recorded payments", "Remaining balance"].map(label => (
              <div className="ph-stat" key={label}>
                <div className="ph-stat-label">{label}</div>
                <div className="ph-stat-value"><Skeleton variant="title" width="110px" height={24} /></div>
              </div>
            ))}
          </div>
          <div className="ph-panel">
            <h2 className="ph-panel-title"><History size={21} /> Recorded payments</h2>
            <div className="dormora-ui-skeleton-stack" style={{ padding: 21 }}>
              {Array.from({ length: 3 }, (_, index) => <SkeletonRecord key={index} />)}
            </div>
          </div>
        </SkeletonRegion>
      ) : chargesError ? (
        <StatePanel icon={AlertCircle} heading="Unable to load rent charges" description={retrievalMessage(chargesError)}>
          <button type="button" className="ph-btn primary"
            onClick={() => setRefreshCount((count) => count + 1)}>
            <RefreshCw size={16} /> Try Again
          </button>
        </StatePanel>
      ) : charges.length === 0 ? (
        <StatePanel icon={CalendarDays} heading="No rent charges yet"
          description="Your property owner has not created a monthly rent charge. No payment history is available yet." />
      ) : (
        <>
          <div className="ph-billing">
            {selectedCharge && (
              <div className="ph-selection">
                <div>
                  <h1>{formatMonth(selectedCharge.billing_month)}</h1>
                  <div className="ph-property">{selectedCharge.property_name || `Property #${selectedCharge.property_id}`} &middot; {selectedCharge.room_label || "Room not recorded"}</div>
                  <div className="ph-location"><CalendarDays size={15} /> Due {formatDate(selectedCharge.due_date)} · Charge #{selectedCharge.charge_id}</div>
                </div>
                <span className={`ph-badge ${selectedCharge.payment_status || ""}`}>
                  <StatusIcon size={14} /> {statusName(selectedCharge.payment_status)}
                </span>
              </div>
            )}
            <div className="ph-picker">
              <label className="ph-field" htmlFor="ph-charge-select"><CalendarDays size={17} /> Billing month and property</label>
              <select id="ph-charge-select" className="ph-select"
                value={selectedChargeId ?? ""}
                onChange={(event) => setSelectedChargeId(Number(event.target.value))}>
                {charges.map((charge) => (
                  <option key={charge.charge_id} value={charge.charge_id}>
                    {formatMonth(charge.billing_month)} — {charge.property_name || `Property #${charge.property_id}`}
                    {` — ${charge.room_label || "Room"} — ${statusName(charge.payment_status)}`}
                  </option>
                ))}
              </select>
            </div>
          </div>

          {selectedCharge && (
            <>
              <div className="ph-overview" aria-label="Selected month rent summary">
                <div className="ph-stat">
                  <div className="ph-stat-label"><FileText size={18} /> Monthly rent</div>
                  <div className="ph-stat-value">{peso(selectedCharge.amount_due)}</div>
                </div>
                <div className="ph-stat">
                  <div className="ph-stat-label"><Wallet size={18} /> Recorded payments</div>
                  <div className="ph-stat-value">{peso(selectedCharge.total_paid)}</div>
                </div>
                <div className="ph-stat">
                  <div className="ph-stat-label"><CreditCard size={18} /> Remaining balance</div>
                  <div className="ph-stat-value">{peso(selectedCharge.balance_due)}</div>
                </div>
              </div>

              <div className="ph-panel">
                <h2 className="ph-panel-title"><History size={21} /> Recorded payments</h2>
                {loadingPayments || (!paymentsError && loadedPaymentChargeId !== selectedCharge.charge_id) ? (
                  <PaymentRecordsSkeleton />
                ) : paymentsError ? (
                  <StatePanel icon={AlertCircle} heading="Unable to load transactions" description={retrievalMessage(paymentsError)}>
                    <button type="button" className="ph-btn" onClick={() => setRefreshCount((count) => count + 1)}>
                      <RefreshCw size={16} /> Try Again
                    </button>
                  </StatePanel>
                ) : payments.length === 0 ? (
                  <StatePanel icon={Receipt} heading="No payments recorded"
                    description="Your owner has not recorded a payment for this billing month. The rent charge will remain in your records." />
                ) : (
                  <>
                    <p className="ph-muted" role="status">
                      {payments.length} {payments.length === 1 ? "payment" : "payments"} recorded for this charge
                      {paidForMonth === toCents(selectedCharge.total_paid)
                        ? "." : ". Refresh to check for more recent changes."}
                    </p>
                    <table className="ph-ledger" aria-label="Recorded payments for the selected charge">
                      <thead>
                        <tr>
                          <th scope="col">Payment</th>
                          <th scope="col">Date received</th>
                          <th scope="col">Method</th>
                          <th scope="col">Reference or note</th>
                          <th scope="col">Amount</th>
                        </tr>
                      </thead>
                      <tbody>
                        {payments.map(payment => (
                          <tr key={payment.id}>
                            <th scope="row"><span><Receipt size={16} />#{payment.id}</span></th>
                            <td><span className="ph-mobile">Date received</span>{formatDate(payment.paid_on)}</td>
                            <td><span className="ph-mobile">Method</span>{methodName(payment.payment_method)}</td>
                            <td className="ph-note"><span className="ph-mobile">Reference or note</span>{payment.reference_note || "None"}</td>
                            <td className="ph-amount">{peso(payment.amount)}</td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </>
                )}
              </div>
            </>
          )}
          <div className="ph-notice">
            <ShieldCheck size={18} />
            <span>
              This read-only statement shows payments recorded by your property owner for the selected charge.
              It does not verify a bank transfer. Contact your property owner about any discrepancies.
            </span>
          </div>
        </>
      )}
    </section>
  );
}
