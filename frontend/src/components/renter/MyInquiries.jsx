/**
 * DORMORA — SYSTEM FUNCTIONALITY FILE 33
 *
 * REPLACE: frontend/src/components/renter/MyInquiries.jsx
 *
 * Authenticated renter inquiry history, pending withdrawal, and private replies.
 * Preserves File 26 history, filters, and withdrawal functionality.
 *
 * Requires File 21 API:
 * GET  /api/rental-inquiries/mine
 * POST /api/rental-inquiries/{id}/withdraw
 * GET  /api/csrf
 * GET  /api/rental-inquiries/{id}/messages
 * POST /api/rental-inquiries/{id}/messages
 *
 * An inquiry is not a reservation, tenancy, or payment.
 */

import { DORMORA_API_BASE_URL } from "../../services/dormoraApi.js";
import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import {
  ArrowLeft,
  CalendarDays,
  CheckCircle2,
  Clock3,
  Inbox,
  MapPin,
  Building2,
  MessagesSquare,
  Send,
  RefreshCw,
  Search,
  ShieldCheck,
  SlidersHorizontal,
  Wallet,
  X,
  XCircle,
} from "lucide-react";

import "../../styles/components/my-inquiries.css";
import Skeleton, { SkeletonRecord, SkeletonRegion } from "../ui/Skeleton.jsx";
import { LoadingSpinner } from "../ui/LoadingSpinner.jsx";

const API_BASE = DORMORA_API_BASE_URL;
const INQUIRIES_PATH = "/api/rental-inquiries";
const STATUSES = ["pending", "accepted", "rejected", "withdrawn"];

async function apiJson(path, options = {}) {
  const response = await fetch(`${API_BASE}${path}`, {
    mode: "cors",
    credentials: "include",
    cache: "no-store",
    redirect: "error",
    ...options,
  });
  let data = null;
  try {
    data = await response.json();
  } catch {
    // Do not show arbitrary HTML or internal exception details.
  }
  return { response, data };
}

function apiError(response, data, fallback) {
  if (response.status === 401) return "Your session has expired. Please log in again.";
  if (response.status === 403) return "Access denied. Check your renter session or CSRF token.";
  if (response.status === 404) return "This inquiry is no longer available.";
  if (response.status === 409) return "This inquiry is no longer pending. Refresh to view its latest status.";
  if (response.status === 429) return "Too many requests. Please try again later.";
  if (typeof data?.detail === "string" && response.status < 500) return data.detail;
  return fallback;
}

function retrievalMessage(message, fallback) {
  if (typeof navigator !== "undefined" && navigator.onLine === false) {
    return "Check your internet connection and try again.";
  }
  if (/^(failed to fetch|networkerror.*|load failed|network request failed)$/i.test(message || "")) {
    return fallback;
  }
  return message || fallback;
}

function formatDateTime(value, part) {
  if (!value) return "—";
  const parsed = new Date(value);
  if (Number.isNaN(parsed.getTime())) return "—";
  return new Intl.DateTimeFormat("en-PH", {
    timeZone: "Asia/Manila",
    ...(part !== "time" && { year: "numeric", month: "short", day: "numeric" }),
    ...(part !== "date" && { hour: "numeric", minute: "2-digit" }),
  }).format(parsed);
}

function formatMoveIn(value) {
  if (!value) return "Not specified";
  const match = /^(\d{4})-(\d{2})-(\d{2})$/.exec(value);
  if (!match) return "Not specified";
  const year = Number(match[1]);
  const month = Number(match[2]);
  const day = Number(match[3]);
  const date = new Date(Date.UTC(year, month - 1, day));
  if (date.getUTCFullYear() !== year || date.getUTCMonth() + 1 !== month || date.getUTCDate() !== day) {
    return "Not specified";
  }
  return new Intl.DateTimeFormat("en-PH", {
    timeZone: "UTC", year: "numeric", month: "short", day: "numeric",
  }).format(date);
}

function formatPeso(value) {
  if (value === null || value === undefined || value === "") return "—";
  const amount = Number(value);
  if (!Number.isFinite(amount) || amount < 0) return "—";
  return new Intl.NumberFormat("en-PH", {
    style: "currency", currency: "PHP", maximumFractionDigits: 2,
  }).format(amount);
}

function StatusBadge({ status }) {
  const safeStatus = STATUSES.includes(status) ? status : "unknown";
  const Icon = safeStatus === "accepted" ? CheckCircle2
    : safeStatus === "rejected" ? XCircle
      : safeStatus === "withdrawn" ? X : Clock3;
  return (
    <span className={`mi-status ${safeStatus}`}>
      <Icon size={14} /> {safeStatus}
    </span>
  );
}

function statusExplanation(status) {
  switch (status) {
    case "pending":
      return "Waiting for the property owner to review your inquiry. You can withdraw it while it is pending.";
    case "accepted":
      return "The property owner accepted your inquiry. A room has not yet been assigned and no rent is due from this action.";
    case "rejected":
      return "The property owner declined this inquiry. No room was assigned.";
    case "withdrawn":
      return "You withdrew this inquiry before it was reviewed.";
    default:
      return "Refresh to check the latest inquiry status.";
  }
}

/**
 * File 33: Private renter conversation for a single inquiry.
 * The server checks the account owns this inquiry.
 */
function InquiryConversation({ inquiryId }) {
  const [thread, setThread] = useState(null);
  const [loading, setLoading] = useState(true);
  const [loadError, setLoadError] = useState("");
  const [replyText, setReplyText] = useState("");
  const [sending, setSending] = useState(false);
  const [feedback, setFeedback] = useState(null);
  const [deliveryUncertain, setDeliveryUncertain] = useState(false);
  const [reloadKey, setReloadKey] = useState(0);
  const postingRef = useRef(false);

  useEffect(() => {
    const controller = new AbortController();
    async function loadThread() {
      setLoading(true);
      setLoadError("");
      try {
        const { response, data } = await apiJson(
          `${INQUIRIES_PATH}/${inquiryId}/messages`,
          { method: "GET", signal: controller.signal },
        );
        if (!response.ok) {
          throw new Error(apiError(response, data, "Could not load this conversation."));
        }
        if (!data?.inquiry || !Array.isArray(data?.messages)) {
          throw new Error("The server returned an invalid conversation.");
        }
        if (!controller.signal.aborted) {
          setThread(data);
          setDeliveryUncertain(false);
        }
      } catch (error) {
        if (!controller.signal.aborted) {
          setLoadError(error?.message || "Could not load this conversation.");
        }
      } finally {
        if (!controller.signal.aborted) setLoading(false);
      }
    }
    loadThread();
    return () => controller.abort();
  }, [inquiryId, reloadKey]);

  function refreshThread() {
    setFeedback(null);
    setReloadKey((value) => value + 1);
  }

  async function sendReply(event) {
    event.preventDefault();
    const cleaned = replyText.trim();
    if (
      postingRef.current || sending || deliveryUncertain ||
      !thread?.inquiry?.can_reply || !cleaned || cleaned.length > 1000
    ) return;

    postingRef.current = true;
    setSending(true);
    setFeedback(null);
    let dispatched = false;
    try {
      const csrf = await apiJson("/api/csrf", { method: "GET" });
      if (
        !csrf.response.ok ||
        typeof csrf.data?.csrf_token !== "string" ||
        !csrf.data.csrf_token
      ) {
        throw new Error(apiError(csrf.response, csrf.data, "Unable to obtain a CSRF token."));
      }

      dispatched = true;
      const { response, data } = await apiJson(
        `${INQUIRIES_PATH}/${inquiryId}/messages`,
        {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            "X-CSRF-Token": csrf.data.csrf_token,
          },
          body: JSON.stringify({ message_text: cleaned }),
        },
      );
      if (!response.ok) {
        setFeedback({
          type: "error",
          text: response.status === 409
            ? "This inquiry no longer accepts replies. Refresh its conversation."
            : apiError(response, data, "Could not send your reply."),
        });
        if (response.status === 409) setReloadKey((value) => value + 1);
        return;
      }

      setReplyText("");
      setFeedback({ type: "success", text: "Reply saved. The property owner can see it in the conversation." });
      if (data?.message && typeof data.message.message_text === "string") {
        setThread((current) => current ? {
          ...current,
          messages: [...current.messages, data.message],
        } : current);
      } else {
        // A successful POST must never be submitted again simply because
        // its response omitted message details. Refresh via a GET instead.
        setReloadKey((value) => value + 1);
      }
    } catch (error) {
      if (dispatched) {
        setDeliveryUncertain(true);
        setFeedback({
          type: "error",
          text: "The connection failed after sending. The reply may already be saved. Refresh the conversation before trying again; do not resend blindly.",
        });
      } else {
        setFeedback({ type: "error", text: error?.message || "Unable to prepare the secure request." });
      }
    } finally {
      postingRef.current = false;
      setSending(false);
    }
  }

  const log = useRef(null);
  useEffect(() => {
    if (log.current) log.current.scrollTop = log.current.scrollHeight;
  }, [thread, loading]);

  const canReply = Boolean(thread?.inquiry?.can_reply) && !deliveryUncertain;
  const messages = Array.isArray(thread?.messages) ? thread.messages : [];

  return (
    <section className="mi-thread" id={`mi-thread-${inquiryId}`} aria-label={`Conversation for inquiry ${inquiryId}`}>
      <div className="mi-thread-head">
        <h3><MessagesSquare size={19} /> Conversation</h3>
        <button type="button" className="mi-button"
          onClick={refreshThread} disabled={loading || sending}>
          {loading ? <LoadingSpinner size="small" inheritColor decorative /> : <RefreshCw size={15} />} Refresh Messages
        </button>
      </div>

      {loading ? (
        <p className="mi-thread-note" role="status"><LoadingSpinner size="small" decorative /> Loading private messages...</p>
      ) : loadError ? (
        <div className="mi-thread-feedback error" role="alert">{retrievalMessage(loadError, "Unable to retrieve messages. Please try again.")}</div>
      ) : (
        <>
          <p className="mi-thread-note">
            Only you and this property's owner can view this conversation.
            {thread?.has_older_replies ? " Showing the latest 200 replies." : ""}
          </p>
          <div ref={log} tabIndex={0} className="mi-thread-messages" role="log" aria-label="Inquiry conversation" aria-live="polite">
            {messages.length === 0 ? (
              <div className="mi-chat-empty">No messages yet.</div>
            ) : messages.map((message, index) => {
              const renter = message.sender_role === "renter";
              const day = formatDateTime(message.created_at, "date");
              return (
                <div key={message.kind === "initial_inquiry" ? "initial" : message.id ?? index}>
                  {(!index || day !== formatDateTime(messages[index - 1].created_at, "date")) &&
                    <div className="mi-day">{day}</div>}
                  <div className={`mi-chat-row ${renter ? "renter" : ""}`}>
                    <small>{renter ? "You" : "Property owner"}
                      {message.kind === "initial_inquiry" && " / Original inquiry"}
                    </small>
                    <div className="mi-chat-bubble">{message.message_text}</div>
                    <small>{formatDateTime(message.created_at, "time")}</small>
                  </div>
                </div>
              );
            })}
          </div>

          {thread?.inquiry?.can_reply ? (
            <form className="mi-reply-form" onSubmit={sendReply}>
              <label htmlFor={`mi-reply-${inquiryId}`}>Reply to property owner</label>
              <textarea
                id={`mi-reply-${inquiryId}`}
                value={replyText}
                onChange={(event) => setReplyText(event.target.value)}
                maxLength={1000}
                rows={2}
                placeholder="Type your message to the property owner..."
                disabled={sending || deliveryUncertain}
              />
              <div className="mi-reply-actions">
                <small className="df-muted">{replyText.length}/1000 characters</small>
                <button className="mi-button primary" type="submit"
                  disabled={!canReply || sending || !replyText.trim()}>
                  {sending ? <LoadingSpinner size="small" inheritColor decorative /> : <Send size={15} />} {sending ? "Sending..." : "Send Reply"}
                </button>
              </div>
            </form>
          ) : (
            <p className="mi-thread-closed">
              This inquiry is closed for new replies. The conversation remains visible.
            </p>
          )}
        </>
      )}

      {feedback && (
        <div className={`mi-thread-feedback ${feedback.type === "error" ? "error" : ""}`}
          role={feedback.type === "error" ? "alert" : "status"}>
          {feedback.text}
        </div>
      )}
      {deliveryUncertain && (
        <p className="mi-thread-note">Refresh Messages to confirm whether your reply was saved before trying again.</p>
      )}
    </section>
  );
}


export default function MyInquiries({ account, onBack }) {
  const isRenter = account?.role === "renter";
  const [inquiries, setInquiries] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState(null);
  const [query, setQuery] = useState("");
  const [statusFilter, setStatusFilter] = useState("all");
  const [refreshKey, setRefreshKey] = useState(0);
  const [confirmingId, setConfirmingId] = useState(null);
  const [busyId, setBusyId] = useState(null);
  const [outcomeUncertainId, setOutcomeUncertainId] = useState(null);
  const [openThreadId, setOpenThreadId] = useState(null);

  const refresh = useCallback(() => {
    setConfirmingId(null);
    setOutcomeUncertainId(null);
    setRefreshKey((value) => value + 1);
  }, []);

  useEffect(() => {
    if (!isRenter) {
      setInquiries([]);
      setLoading(false);
      return undefined;
    }

    const controller = new AbortController();
    async function load() {
      setLoading(true);
      setError("");
      try {
        const { response, data } = await apiJson(`${INQUIRIES_PATH}/mine`, {
          method: "GET", signal: controller.signal,
        });
        if (!response.ok) {
          throw new Error(apiError(response, data, "Could not retrieve your rental inquiries."));
        }
        if (!Array.isArray(data?.inquiries)) {
          throw new Error("The server returned an invalid inquiry list.");
        }
        if (!controller.signal.aborted) {
          setInquiries(data.inquiries);
        }
      } catch (caught) {
        if (!controller.signal.aborted) {
          setInquiries([]);
          setError(caught?.message || "Could not connect to the Dormora backend.");
        }
      } finally {
        if (!controller.signal.aborted) setLoading(false);
      }
    }
    load();
    return () => controller.abort();
  }, [isRenter, refreshKey]);

  const totals = useMemo(() => ({
    total: inquiries.length,
    pending: inquiries.filter((row) => row.status === "pending").length,
    accepted: inquiries.filter((row) => row.status === "accepted").length,
    rejected: inquiries.filter((row) => row.status === "rejected").length,
  }), [inquiries]);

  const visible = useMemo(() => {
    const term = query.trim().toLowerCase();
    return inquiries.filter((row) => {
      if (statusFilter !== "all" && row.status !== statusFilter) return false;
      if (!term) return true;
      return `${row.property_name || ""} ${row.property_address || ""}`
        .toLowerCase().includes(term);
    });
  }, [inquiries, query, statusFilter]);

  async function withdrawInquiry(inquiryId) {
    if (!isRenter || busyId !== null || loading || outcomeUncertainId !== null) return;
    const selected = inquiries.find((row) => row.id === inquiryId);
    if (!selected || selected.status !== "pending") return;

    setBusyId(inquiryId);
    setNotice(null);
    try {
      const csrf = await apiJson("/api/csrf", { method: "GET" });
      if (!csrf.response.ok || typeof csrf.data?.csrf_token !== "string" || !csrf.data.csrf_token) {
        setNotice({ type: "error", text: apiError(csrf.response, csrf.data, "Could not get a CSRF token.") });
        return;
      }

      // The POST is intentionally not auto-retried: it may have committed.
      let result;
      try {
        result = await apiJson(`${INQUIRIES_PATH}/${inquiryId}/withdraw`, {
          method: "POST",
          headers: { "X-CSRF-Token": csrf.data.csrf_token },
        });
      } catch {
        setOutcomeUncertainId(inquiryId);
        setNotice({
          type: "error",
          text: "Connection interrupted after sending the request. It may have been saved. Refresh your status before taking any further action.",
        });
        return;
      }

      if (!result.response.ok) {
        setNotice({ type: "error", text: apiError(result.response, result.data, "Unable to withdraw inquiry.") });
      } else {
        setNotice({ type: "success", text: `Inquiry #${inquiryId} was withdrawn successfully.` });
      }
      refresh();
    } catch (caught) {
      setNotice({ type: "error", text: caught?.message || "Unable to process inquiry withdrawal." });
    } finally {
      setBusyId(null);
      setConfirmingId(null);
    }
  }

  const page = useRef(null);
  const [wide, setWide] = useState(false);
  useEffect(() => {
    if (!isRenter) return;
    const observer = new ResizeObserver(([entry]) => setWide(entry.contentRect.width >= 800));
    observer.observe(page.current);
    return () => observer.disconnect();
  }, [isRenter]);

  const item = visible.find(row => row.id === openThreadId) || (wide ? visible[0] : null);
  const pending = item?.status === "pending";
  const dialog = useRef(null);
  useEffect(() => {
    if (confirmingId !== null) dialog.current?.showModal();
  }, [confirmingId]);

  const lastEntry = useRef(null);

  function selectInquiry(id, entry) {
    if (entry) lastEntry.current = entry;
    setOpenThreadId(id);
    if (!wide) requestAnimationFrame(() => {
      if (id === null && lastEntry.current?.isConnected) {
        lastEntry.current.focus();
        return;
      }
      const target = page.current?.querySelector(id === null ? ".mi-search input" : ".mi-return");
      target?.focus({ preventScroll: true });
      page.current?.scrollIntoView({ block: "start" });
    });
  }

  if (!isRenter) {
    return (
      <section className="mi-page">

        <div className="mi-state" role="alert">
          <ShieldCheck size={34} />
          <h3>Renter Account Required</h3>
          <p>Rental inquiry history is available only to registered renters.</p>
        </div>
      </section>
    );
  }

  return (
    <section ref={page} className={`mi-page ${item && !wide ? "reading" : ""}`}>
      <div className="mi-header">
        <div>
          <h1>Your rental inquiries</h1>
          <p>Track requests and chat with property owners.</p>
        </div>
        <svg className="mi-art" width="136" height="84" viewBox="0 0 136 84" aria-hidden="true" fill="none" stroke="currentColor" strokeWidth="2.6" strokeLinejoin="round">
          <circle cx="66" cy="42" r="41" fill="currentColor" opacity=".09"/>
          <path d="M43 65V33L69 12l26 21v32H43Z" fill="var(--card)"/>
          <path d="M36 36 69 9l33 27M61 65V43h16v22" strokeWidth="5"/>
          <rect x="12" y="43" width="46" height="31" rx="5" fill="var(--card)"/>
          <path d="m14 46 21 15 21-15"/>
          <path d="M91 16h29q6 0 6 6v17q0 6-6 6h-16l-10 9v-9h-3q-6 0-6-6V22q0-6 6-6Z" fill="currentColor"/>
          <path d="M96 31h1m8 0h1m8 0h1" stroke="var(--card)" strokeLinecap="round" strokeWidth="4"/>
        </svg>
        <div className="mi-header-actions">
          {typeof onBack === "function" && (
            <button type="button" className="mi-button" onClick={onBack}>
              <ArrowLeft size={16} /> Dashboard
            </button>
          )}
          <button type="button" className="mi-button" onClick={refresh}
            disabled={loading || busyId !== null}>
            {loading ? <LoadingSpinner size="small" inheritColor decorative /> : <RefreshCw size={16} />} Refresh
          </button>
        </div>
      </div>

      <div className="mi-stats" role="group" aria-label="Filter by inquiry status">
        {[
          ["all", "Total inquiries", totals.total, Inbox],
          ["pending", "Pending", totals.pending, Clock3],
          ["accepted", "Accepted", totals.accepted, CheckCircle2],
          ["rejected", "Rejected", totals.rejected, XCircle],
        ].map(([value, label, count, Icon]) => (
          <button type="button" className={`mi-stat ${value}`} key={value}
            aria-pressed={statusFilter === value} onClick={() => setStatusFilter(value)}>
            <Icon size={19} /> {label}<strong>{loading ? <Skeleton width={32} height={20} /> : error ? "—" : count}</strong>
          </button>
        ))}
      </div>

      {notice && (
        <div className={`mi-notice ${notice.type}`} role={notice.type === "error" ? "alert" : "status"}>
          <ShieldCheck size={18} /> <span>{notice.text}</span>
          {outcomeUncertainId !== null && (
            <button type="button" className="mi-button" onClick={refresh}>Refresh status</button>
          )}
        </div>
      )}

      <div className="mi-toolbar">
        <label className="mi-search">
          <Search size={17} />
          <input type="search" aria-label="Search your inquiries"
            placeholder="Search by property name or address" maxLength={100}
            value={query} onChange={(event) => setQuery(event.target.value)} />
          {query && (
            <button type="button" className="mi-clear" aria-label="Clear search"
              onClick={() => setQuery("")}><X size={16} /></button>
          )}
        </label>
        <label className="mi-filter">
          <SlidersHorizontal size={17} />
          <select aria-label="Filter inquiry status" value={statusFilter}
            onChange={(event) => setStatusFilter(event.target.value)}>
            <option value="all">All statuses</option>
            <option value="pending">Pending</option>
            <option value="accepted">Accepted</option>
            <option value="rejected">Rejected</option>
            <option value="withdrawn">Withdrawn</option>
          </select>
        </label>
      </div>

      <p className="mi-results">
        {loading ? "Loading inquiries..." : error ? "Inquiries unavailable"
          : `${visible.length} ${visible.length === 1 ? "inquiry" : "inquiries"} shown`}
      </p>

      {loading ? (
        <SkeletonRegion label="Retrieving your inquiry history from Dormora.">
          <div className="dormora-ui-skeleton-card">
            {[0, 1, 2].map((index) => <SkeletonRecord key={index} />)}
          </div>
        </SkeletonRegion>
      ) : error ? (
        <div className="mi-state" role="alert">
          <XCircle size={33} /><h3>Unable to Load Inquiries</h3>
          <p>{retrievalMessage(error, "Unable to retrieve inquiries. Please try again.")}</p>
          <button type="button" className="mi-button primary" onClick={refresh}>Try Again</button>
        </div>
      ) : visible.length === 0 ? (
        <div className="mi-state">
          <Inbox size={34} />
          <h3>{inquiries.length ? "No Matching Inquiries" : "No Inquiries Yet"}</h3>
          <p>{inquiries.length
            ? "Try another property name or status filter."
            : "When you contact property owners through Discover Dorms, your requests will appear here."}</p>
          {(query || statusFilter !== "all") && (
            <button type="button" className="mi-button" onClick={() => {
              setQuery(""); setStatusFilter("all");
            }}>Clear Filters</button>
          )}
        </div>
      ) : (
        <div className="mi-inbox">
          <nav className="mi-list" aria-label="Rental inquiries">
            {visible.map(row => (
              <button type="button" key={row.id} className="mi-entry"
                aria-current={row.id === item?.id} onClick={event => selectInquiry(row.id, event.currentTarget)}>
                <span className="mi-line"><Building2 size={18} />
                  <strong>{row.property_name || `Property #${row.property_id}`}</strong>
                </span>
                <span className="mi-line"><StatusBadge status={row.status} /> Inquiry #{row.id}</span>
                <span className="mi-preview">{row.message || "No message was included."}</span>
                <small>{formatDateTime(row.created_at)}</small>
              </button>
            ))}
          </nav>
          {item && (
            <article className="mi-card" key={item.id}>
              {!wide && <button type="button" className="mi-button mi-return"
                onClick={() => selectInquiry(null)}><ArrowLeft size={16}/> Back to inquiries</button>}
              <div className="mi-card-head">
                <h2>{item.property_name || `Property #${item.property_id}`}</h2>
                <StatusBadge status={item.status} />
              </div>
              <div className="mi-line"><MapPin size={14} />
                {item.property_address || `Property ID #${item.property_id}`} / Inquiry #{item.id}
              </div>
              <div className="mi-meta">
                <div>
                  <span className="mi-meta-label"><Wallet size={14} /> Monthly rent</span>
                  <span className="mi-meta-value">{formatPeso(item.monthly_rent)}</span>
                </div>
                <div>
                  <span className="mi-meta-label"><CalendarDays size={14} /> Preferred move-in</span>
                  <span className="mi-meta-value">{formatMoveIn(item.preferred_move_in_date)}</span>
                </div>
                <div>
                  <span className="mi-meta-label"><Clock3 size={14} /> Submitted</span>
                  <span className="mi-meta-value">{formatDateTime(item.created_at)}</span>
                </div>
              </div>
              <div className="mi-card-bottom">
                <p>
                  {statusExplanation(item.status)}
                  {item.reviewed_at ? ` Reviewed ${formatDateTime(item.reviewed_at)}.` : ""}
                </p>
                {pending && (
                  <button type="button" className="mi-button"
                    disabled={busyId !== null || outcomeUncertainId !== null}
                    onClick={() => setConfirmingId(item.id)}>
                    <X size={16} /> Withdraw Inquiry
                  </button>
                )}
              </div>
              {pending && confirmingId === item.id && (
                <dialog className="mi-confirm" ref={dialog} aria-label="Confirm withdrawal"
                  onCancel={event => busyId !== null ? event.preventDefault() : setConfirmingId(null)}>
                  <strong>Withdraw Inquiry #{item.id}?</strong>
                  <p>
                    This will change the inquiry to withdrawn. The property owner will
                    no longer be able to accept or reject this request.
                  </p>
                  <div className="mi-confirm-actions">
                    <button type="button" className="mi-button"
                      disabled={busyId !== null} onClick={() => setConfirmingId(null)}>Cancel</button>
                    <button type="button" className="mi-button danger"
                      disabled={busyId !== null || outcomeUncertainId !== null}
                      onClick={() => withdrawInquiry(item.id)}>
                      {busyId === item.id && <LoadingSpinner size="small" inheritColor decorative />}
                      {busyId === item.id ? "Withdrawing..." : "Confirm Withdrawal"}
                    </button>
                  </div>
                </dialog>
              )}
              <InquiryConversation key={refreshKey} inquiryId={item.id} />
            </article>
          )}
        </div>
      )}
      <p className="mi-note">Sending an inquiry or receiving approval does not reserve a room or create a payment.</p>
    </section>
  );
}
