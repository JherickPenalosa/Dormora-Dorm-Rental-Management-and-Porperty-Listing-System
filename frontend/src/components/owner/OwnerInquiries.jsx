/**
 * DORMORA — SYSTEM FUNCTIONALITY FILE 32
 *
 * REPLACE: frontend/src/components/owner/OwnerInquiries.jsx
 *
 * Read, reply to, and review rental inquiries received by a property owner.
 * Uses the authenticated File 21 API and Dormora's signed CSRF endpoint.
 * No tenancy, room allocation, or payment changes are performed here.
 *
 * Preserves the File 24 accept/reject, filters, and existing page layout.
 */

import Skeleton, { SkeletonRegion, SkeletonRecord } from "../ui/Skeleton.jsx";
import LoadingSpinner from "../ui/LoadingSpinner.jsx";
import OwnerFeatureHeader from "./OwnerFeatureHeader.jsx";
import "../../styles/components/owner-feature-header.css";
import { DORMORA_API_BASE_URL } from "../../services/dormoraApi.js";
import "../../styles/components/owner-inquiries.css";
import { useCallback, useEffect, useMemo, useRef, useState } from "react";
import {
  ArrowLeft,
  Building2,
  CalendarDays,
  Check,
  CheckCircle2,
  Clock3,
  Inbox,
  MapPin,
  MessageSquareText,
  RefreshCw,
  Send,
  MessagesSquare,
  Search,
  ShieldCheck,
  UserRound,
  X,
  XCircle,
} from "lucide-react";

const API_BASE = DORMORA_API_BASE_URL;
const INQUIRIES_PATH = "/api/rental-inquiries";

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
    // Do not display untrusted HTML or server tracebacks.
  }

  return { response, data };
}

function retrievalMessage(error, fallback) {
  if (typeof navigator !== "undefined" && navigator.onLine === false) {
    return "Check your internet connection and try again.";
  }
  if (error instanceof TypeError) return fallback;
  return error?.message || fallback;
}

function errorMessage(response, data, fallback) {
  if (response.status === 401) return "Your session has expired. Please sign in again.";
  if (response.status === 403) return "Access was denied. Check your property-owner session or CSRF token.";
  if (response.status === 404) return "This inquiry is no longer available.";
  if (response.status === 409) return "This inquiry has already been reviewed or is no longer pending. Refresh the list.";
  if (response.status === 429) return "Too many requests. Please try again later.";
  if (typeof data?.detail === "string" && response.status < 500) return data.detail;
  return fallback;
}

function formatDate(value) {
  if (!value) return "Not specified";
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return String(value);
  return date.toLocaleString("en-PH", {
    year: "numeric", month: "short", day: "numeric",
    ...(String(value).includes("T") ? { hour: "numeric", minute: "2-digit" } : {}),
  });
}

function formatMoveInDate(value) {
  if (!value) return "Not specified";
  const parts = String(value).split("-");
  if (parts.length !== 3) return String(value);
  const [year, month, day] = parts.map(Number);
  if (!year || !month || !day) return String(value);
  const date = new Date(year, month - 1, day);
  return date.toLocaleDateString("en-PH", { year: "numeric", month: "short", day: "numeric" });
}

function StatusBadge({ status }) {
  const current = ["pending", "accepted", "rejected", "withdrawn"].includes(status)
    ? status : "unknown";
  const Icon = current === "accepted" ? CheckCircle2
    : current === "rejected" ? XCircle : Clock3;
  return (
    <span className={`oi-badge ${current}`}>
      <Icon size={13} /> {current}
    </span>
  );
}


/**
 * File 32: Private conversation for a single inquiry.
 * Mounted only when its owner explicitly opens it.
 * The server enforces that the account actually owns this property.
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
          throw new Error(errorMessage(response, data, "Could not load this conversation."));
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
          setLoadError(retrievalMessage(error, "Unable to load this conversation. Please try again."));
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
        throw new Error(errorMessage(csrf.response, csrf.data, "Unable to obtain a CSRF token."));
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
            : errorMessage(response, data, "Could not send your reply."),
        });
        if (response.status === 409) setReloadKey((value) => value + 1);
        return;
      }

      setReplyText("");
      setFeedback({ type: "success", text: "Reply saved. The renter can see it in the conversation." });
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

  const canReply = Boolean(thread?.inquiry?.can_reply) && !deliveryUncertain;
  const messages = Array.isArray(thread?.messages) ? thread.messages : [];

  return (
    <section className="oi-thread" id={`oi-thread-${inquiryId}`} aria-label={`Conversation for inquiry ${inquiryId}`}>
      <div className="oi-thread-head">
        <h3><MessagesSquare size={19} /> Conversation</h3>
        <button type="button" className="oi-btn"
          onClick={refreshThread} disabled={loading || sending}>
          {loading ? <LoadingSpinner size="small" inheritColor decorative /> : <RefreshCw size={15} />} Refresh Messages
        </button>
      </div>

      {loading ? (
        <p className="oi-thread-note" role="status"><LoadingSpinner size="small" decorative /> Loading private messages...</p>
      ) : loadError ? (
        <div className="oi-thread-feedback error" role="alert">{loadError}</div>
      ) : (
        <>
          <p className="oi-thread-note">
            Only you and this property's renter can view this conversation.
            {thread?.has_older_replies ? " Showing the latest 200 replies." : ""}
          </p>
          <div className="oi-thread-messages" role="log" aria-label="Inquiry conversation" aria-live="polite">
            {messages.length === 0 ? (
              <div className="oi-chat-empty">No text messages yet. Send a reply to begin.</div>
            ) : messages.map((message, index) => {
              const owner = message.sender_role === "property_owner";
              return (
                <div className={`oi-chat-row ${owner ? "owner" : ""}`}
                  key={message.kind === "initial_inquiry" ? "initial" : `reply-${message.id ?? index}`}>
                  <span className="oi-chat-label">
                    {owner ? "You · Property Owner" : "Renter"}
                    {message.kind === "initial_inquiry" ? " · Original inquiry" : ""}
                    {message.created_at ? ` · ${formatDate(message.created_at)}` : ""}
                  </span>
                  <div className="oi-chat-bubble">{message.message_text}</div>
                </div>
              );
            })}
          </div>

          {thread?.inquiry?.can_reply ? (
            <form className="oi-reply-form" onSubmit={sendReply}>
              <label htmlFor={`oi-reply-${inquiryId}`}>Reply to renter</label>
              <textarea
                id={`oi-reply-${inquiryId}`}
                value={replyText}
                onChange={(event) => setReplyText(event.target.value)}
                maxLength={1000}
                rows={3}
                placeholder="Type your message to the renter..."
                disabled={sending || deliveryUncertain}
              />
              <div className="oi-reply-actions">
                <small className="df-muted">{replyText.length}/1000 characters</small>
                <button className="oi-btn primary" type="submit"
                  disabled={!canReply || sending || !replyText.trim()}>
                  {sending ? <LoadingSpinner size="small" inheritColor decorative /> : <Send size={15} />} {sending ? "Sending..." : "Send Reply"}
                </button>
              </div>
            </form>
          ) : (
            <p className="oi-thread-closed">
              This inquiry is closed for new replies. The conversation remains visible.
            </p>
          )}
        </>
      )}

      {feedback && (
        <div className={`oi-thread-feedback ${feedback.type === "error" ? "error" : ""}`}
          role={feedback.type === "error" ? "alert" : "status"}>
          {feedback.text}
        </div>
      )}
      {deliveryUncertain && (
        <p className="oi-thread-note">Refresh Messages to confirm whether your reply was saved before trying again.</p>
      )}
    </section>
  );
}

export default function OwnerInquiries({ account, onBack }) {
  const isOwner = account?.role === "property_owner";
  const [inquiries, setInquiries] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [notice, setNotice] = useState(null);
  const [query, setQuery] = useState("");
  const [statusFilter, setStatusFilter] = useState("all");
  const [refreshKey, setRefreshKey] = useState(0);
  const [confirming, setConfirming] = useState(null);
  const [busyId, setBusyId] = useState(null);
  const [openThreadId, setOpenThreadId] = useState(null);

  const refresh = useCallback(() => setRefreshKey((value) => value + 1), []);

  useEffect(() => {
    if (!isOwner) {
      setInquiries([]);
      setLoading(false);
      return undefined;
    }
    const controller = new AbortController();
    async function load() {
      setLoading(true);
      setError("");
      try {
        const { response, data } = await apiJson(`${INQUIRIES_PATH}/owner`, {
          method: "GET", signal: controller.signal,
        });
        if (!response.ok) {
          throw new Error(errorMessage(response, data, "Could not load rental inquiries."));
        }
        if (!Array.isArray(data?.inquiries)) {
          throw new Error("The server returned an invalid inquiry list.");
        }
        if (!controller.signal.aborted) setInquiries(data.inquiries);
      } catch (caught) {
        if (!controller.signal.aborted) {
          setError(retrievalMessage(caught, "Unable to retrieve rental inquiries. Please try again."));
        }
      } finally {
        if (!controller.signal.aborted) setLoading(false);
      }
    }
    load();
    return () => controller.abort();
  }, [isOwner, refreshKey]);

  const counts = useMemo(() => ({
    total: inquiries.length,
    pending: inquiries.filter((row) => row.status === "pending").length,
    accepted: inquiries.filter((row) => row.status === "accepted").length,
    rejected: inquiries.filter((row) => row.status === "rejected").length,
  }), [inquiries]);

  const visible = useMemo(() => {
    const searchText = query.trim().toLowerCase();
    return inquiries.filter((item) => {
      if (statusFilter !== "all" && item.status !== statusFilter) return false;
      if (!searchText) return true;
      return `${item.property_name || ""} ${item.renter_username || ""}`
        .toLowerCase().includes(searchText);
    });
  }, [inquiries, query, statusFilter]);

  async function submitDecision(inquiryId, decision) {
    if (busyId !== null || !isOwner || !["accepted", "rejected"].includes(decision)) return;
    const target = inquiries.find((item) => item.id === inquiryId);
    if (!target || target.status !== "pending") return;

    setBusyId(inquiryId);
    setNotice(null);
    try {
      // A new signed CSRF cookie/header pair for each state-changing request.
      const csrf = await apiJson("/api/csrf", { method: "GET" });
      if (!csrf.response.ok || typeof csrf.data?.csrf_token !== "string" || !csrf.data.csrf_token) {
        throw new Error(errorMessage(csrf.response, csrf.data, "Could not obtain a CSRF token."));
      }

      const { response, data } = await apiJson(
        `${INQUIRIES_PATH}/${inquiryId}/review`,
        {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            "X-CSRF-Token": csrf.data.csrf_token,
          },
          body: JSON.stringify({ decision }),
        },
      );

      if (!response.ok) {
        setNotice({ type: "error", text: errorMessage(response, data, "Could not review this inquiry.") });
      } else {
        setNotice({
          type: "success",
          text: decision === "accepted"
            ? "Inquiry accepted. This does not assign a room or create a tenancy."
            : "Inquiry rejected successfully.",
        });
      }
    } catch (caught) {
      // The POST may have reached PostgreSQL; never auto-repeat the decision.
      setNotice({
        type: "error",
        text: `${caught?.message || "Connection problem."} The request may have been processed. Review the refreshed status before trying again.`,
      });
    } finally {
      setConfirming(null);
      setBusyId(null);
      refresh();
    }
  }

  const [selectedId, setSelectedId] = useState(null);
  const cardRef = useRef(null);
  const selected = visible.find((row) => row.id === selectedId) || visible[0];

  function choose(id) {
    if (id === selected?.id && cardRef.current?.offsetWidth) return;
    setSelectedId(id);
    setOpenThreadId(null);
    setConfirming(null);
    requestAnimationFrame(() => {
      const target = id === null ? document.querySelector('.oi-entry[aria-current="true"]') : cardRef.current;
      target?.focus({ preventScroll: true });
      target?.scrollIntoView({ block: "nearest" });
    });
  }

  function filterBy(status, search) {
    if (status === statusFilter && search === query) return;
    setStatusFilter(status);
    setQuery(search);
    setSelectedId(null);
    setConfirming(null);
    setOpenThreadId(null);
  }

  function renderInquiry(item) {
    const isPending = item.status === "pending";
    const openConfirmation = confirming?.id === item.id ? confirming : null;
    return (
      <article key={item.id} className="oi-card" tabIndex={-1} ref={cardRef} aria-label={`Inquiry #${item.id}`}>
        <button type="button" className="oi-btn oi-return" onClick={() => choose(null)}>
          <ArrowLeft size={16} /> All inquiries
        </button>
        <div className="oi-card-top">
          <div>
            <h2>{item.property_name || `Property #${item.property_id}`}</h2>
            <div className="oi-card-meta">
              <MapPin size={14} /> Property ID #{item.property_id} · Inquiry #{item.id}
            </div>
          </div>
          <StatusBadge status={item.status} />
        </div>

        <div className="oi-details">
          <div>
            <div className="oi-detail-label"><UserRound size={14} /> Renter</div>
            <div className="oi-detail-value">{item.renter_username || "Unknown renter"}</div>
          </div>
          <div>
            <div className="oi-detail-label"><CalendarDays size={14} /> Preferred move-in</div>
            <div className="oi-detail-value">{formatMoveInDate(item.preferred_move_in_date)}</div>
          </div>
          <div>
            <div className="oi-detail-label"><Clock3 size={14} /> Received</div>
            <div className="oi-detail-value">{formatDate(item.created_at)}</div>
          </div>
        </div>

        <div className="oi-message">
          <h3><MessageSquareText size={15} /> Renter's message</h3>
          <p>{item.message || "No message was provided."}</p>
        </div>

        <div className="oi-footer">
          <small>
            {item.reviewed_at
              ? `Reviewed: ${formatDate(item.reviewed_at)}`
              : "Reviewing an inquiry does not assign a room or create rent records."}
          </small>
          <div className="oi-actions">
            <button type="button" className="oi-btn"
              aria-expanded={openThreadId === item.id}
              aria-controls={`oi-thread-${item.id}`}
              onClick={() => setOpenThreadId((current) => current === item.id ? null : item.id)}>
              <MessagesSquare size={16} />
              {openThreadId === item.id ? "Hide Conversation" : "View Conversation"}
            </button>
            {isPending && (
              <>
                <button type="button" className="oi-btn reject"
                  disabled={busyId !== null}
                  onClick={() => setConfirming({ id: item.id, decision: "rejected" })}>
                  <X size={16} /> Reject
                </button>
                <button type="button" className="oi-btn primary"
                  disabled={busyId !== null}
                  onClick={() => setConfirming({ id: item.id, decision: "accepted" })}>
                  <Check size={16} /> Accept
                </button>
              </>
            )}
          </div>
        </div>

        {openConfirmation && isPending && (
          <div className="oi-confirm" onKeyDown={(event) => { if (event.key === "Escape" && busyId === null) setConfirming(null); }} role="group"
            aria-label={`Confirm ${openConfirmation.decision} inquiry ${item.id}`}>
            <strong>
              {openConfirmation.decision === "accepted" ? "Accept this inquiry?" : "Reject this inquiry?"}
            </strong>
            <p>
              {openConfirmation.decision === "accepted"
                ? "The renter will see an accepted status. This will not reserve a room or create a tenancy."
                : "The renter will see a rejected status. This inquiry cannot be reviewed again."}
            </p>
            <div className="oi-confirm-actions">
              <button type="button" className="oi-btn"
                autoFocus disabled={busyId !== null} onClick={() => setConfirming(null)}>
                Cancel
              </button>
              <button type="button" className={openConfirmation.decision === "accepted" ? "oi-btn primary" : "oi-btn reject"}
                disabled={busyId !== null}
                onClick={() => submitDecision(item.id, openConfirmation.decision)}>
                {busyId === item.id && <LoadingSpinner size="small" inheritColor decorative />}
                {busyId === item.id ? "Saving..." : `Confirm ${openConfirmation.decision === "accepted" ? "Acceptance" : "Rejection"}`}
              </button>
            </div>
          </div>
        )}

        {openThreadId === item.id && (
          <InquiryConversation key={`${item.id}-${refreshKey}`} inquiryId={item.id} />
        )}
      </article>
    );
  }

  if (!isOwner) {
    return (
      <section className="oi-page">
        <div className="oi-state" role="alert">
          <Building2 size={33} />
          <h3>Property Owner Access Required</h3>
          <p>Incoming rental inquiries are available only to registered property owners.</p>
        </div>
      </section>
    );
  }

  return (
    <section className="oi-page">
      <div className="oi-head" style={{ display: "block" }}>
        <OwnerFeatureHeader
          title="Rental Inquiries"
          description="Review requests and reply to renters interested in your properties."
          illustration={(
          <svg color="var(--primary)" width="136" height="84" viewBox="0 0 136 84" aria-hidden="true" fill="none" stroke="currentColor" strokeWidth="2.6" strokeLinejoin="round">
          <circle cx="66" cy="42" r="41" fill="currentColor" opacity=".09"/>
          <path d="M43 65V33L69 12l26 21v32H43Z" fill="var(--card)"/>
          <path d="M36 36 69 9l33 27M61 65V43h16v22" strokeWidth="5"/>
          <rect x="12" y="43" width="46" height="31" rx="5" fill="var(--card)"/>
          <path d="m14 46 21 15 21-15"/>
          <path d="M91 16h29q6 0 6 6v17q0 6-6 6h-16l-10 9v-9h-3q-6 0-6-6V22q0-6 6-6Z" fill="currentColor"/>
          <path d="M96 31h1m8 0h1m8 0h1" stroke="var(--card)" strokeLinecap="round" strokeWidth="4"/>
          </svg>
          )}
          actions={(
            <>
              {typeof onBack === "function" && (
                <button type="button" className="oi-btn" onClick={onBack}>
                  <ArrowLeft size={16} /> Dashboard
                </button>
              )}
              <button type="button" className="oi-btn" onClick={refresh} disabled={loading || busyId !== null}>
                {loading ? <LoadingSpinner size="small" inheritColor decorative /> : <RefreshCw size={16} />} Refresh
              </button>
            </>
          )}
        />
      </div>

      <div className="oi-summary" aria-label="Inquiry statistics">
        {[
          ["all", "Total Inquiries", counts.total, Inbox],
          ["pending", "Pending", counts.pending, Clock3],
          ["accepted", "Accepted", counts.accepted, CheckCircle2],
          ["rejected", "Rejected", counts.rejected, XCircle],
        ].map(([status, label, number, Icon]) => (
          <button type="button" className={`oi-summary-item ${status}`} key={label}
            aria-pressed={statusFilter === status} onClick={() => filterBy(status, query)}>
            <span><Icon size={17} /> {label}</span>
            <strong>{loading ? <Skeleton variant="title" width="36px" height="24px" /> : error ? "—" : number}</strong>
          </button>
        ))}
      </div>

      {notice && (
        <div className={`oi-notice ${notice.type === "error" ? "error" : ""}`}
          role={notice.type === "error" ? "alert" : "status"}>
          <ShieldCheck size={18} /><span>{notice.text}</span>
        </div>
      )}

      <div className="oi-tools">
        <label className="oi-search">
          <Search size={17} />
          <input
            type="search"
            aria-label="Search inquiries by property or renter"
            placeholder="Search by property or renter username"
            value={query}
            maxLength={100}
            onChange={(event) => filterBy(statusFilter, event.target.value)}
          />
        </label>
        <label className="oi-filter">
          Status
          <select
            value={statusFilter}
            onChange={(event) => filterBy(event.target.value, query)}
            aria-label="Filter inquiries by status"
          >
            <option value="all">All</option>
            <option value="pending">Pending</option>
            <option value="accepted">Accepted</option>
            <option value="rejected">Rejected</option>
            <option value="withdrawn">Withdrawn</option>
          </select>
        </label>
      </div>

      <p className="oi-results">
        {loading ? "Loading inquiries..." : error ? "Inquiries unavailable" : `${visible.length} ${visible.length === 1 ? "inquiry" : "inquiries"} shown`}
      </p>

      {loading ? (
        <SkeletonRegion label="Loading rental inquiries…">
          <div className="dormora-ui-skeleton-card">
            {Array.from({ length: 3 }, (_, index) => (
              <SkeletonRecord key={index} avatar />
            ))}
          </div>
        </SkeletonRegion>
      ) : error ? (
        <div className="oi-state" role="alert">
          <XCircle size={32} />
          <h3>Unable to Load Inquiries</h3>
          <p>{error}</p>
          <button type="button" className="oi-btn primary" onClick={refresh}>Try Again</button>
        </div>
      ) : visible.length === 0 ? (
        <div className="oi-state">
          <Inbox size={34} />
          <h3>{inquiries.length === 0 ? "No Rental Inquiries Yet" : "No Matching Inquiries"}</h3>
          <p>{inquiries.length === 0
            ? "When renters submit inquiries for your properties, you can review them here."
            : "Try another property name, renter username, or status filter."}</p>
          {(query || statusFilter !== "all") && (
            <button className="oi-btn" type="button" onClick={() => filterBy("all", "")}>Clear filters</button>
          )}
        </div>
      ) : (
        <div className={selected.id === selectedId ? "oi-list viewing" : "oi-list"}>
          <nav className="oi-queue" aria-label="Rental requests">
            {visible.map((row) => (
              <button type="button" key={row.id} className="oi-entry"
                aria-current={selected.id === row.id} onClick={() => choose(row.id)}>
                <span className="oi-entry-head">
                  <strong>{row.renter_username || "Unknown renter"}</strong>
                  <StatusBadge status={row.status} />
                </span>
                <span>{row.property_name || `Property #${row.property_id}`}</span>
                <span className="oi-preview">{row.message || "No message provided"}</span>
                <small>#{row.id} &middot; {formatDate(row.created_at)}</small>
              </button>
            ))}
          </nav>
          {renderInquiry(selected)}
        </div>
      )}

      <p className="oi-footnote">
        Rental inquiries are expressions of interest only. Accepted inquiries will require
        separate tenant assignment and rent-tracking steps.
      </p>
    </section>
  );
}
