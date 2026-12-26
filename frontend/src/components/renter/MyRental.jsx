
/**
 * DORMORA — SYSTEM FUNCTIONALITY FILE 40
 * CREATE: frontend/src/components/renter/MyRental.jsx
 *
 * Renter-only read-only view of assigned room and rental history.
 * File 41 will connect this component to RoleHome's My Rental navigation.
 *
 * API: GET /api/tenancies/mine (File 36)
 * Security: authenticated session cookie, server-side renter validation.
 * No rent invoices, payments, or tenant mutations are performed here.
 */

import { DORMORA_API_BASE_URL } from "../../services/dormoraApi.js";
import { useEffect, useMemo, useState } from "react";
import {
  ArrowLeft, ChevronRight, MessagesSquare, Building2, CalendarDays, CheckCircle2, Clock3,
  DoorOpen, History, MapPin, RefreshCw, ShieldCheck, Wallet,
} from "lucide-react";

import Skeleton, { SkeletonBanner, SkeletonRecord, SkeletonRegion } from "../ui/Skeleton.jsx";
import { LoadingSpinner } from "../ui/LoadingSpinner.jsx";
import homeArt from "../../assets/renter-home.png";
import { ordinal } from "../../utils/rentalDay";
import "../../styles/components/my-rental.css";

const API_BASE = DORMORA_API_BASE_URL;
const TENANCIES_API = `${API_BASE}/api/tenancies/mine`;

function peso(value) {
  if (value === null || value === undefined || value === "") return "—";
  const number = Number(value);
  if (!Number.isFinite(number) || number < 0) return "—";
  return new Intl.NumberFormat("en-PH", {
    style: "currency", currency: "PHP", minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  }).format(number);
}

function displayDate(value) {
  if (!value) return "Not recorded";
  const match = String(value).match(/^(\d{4})-(\d{2})-(\d{2})/);
  if (!match) return "Not recorded";
  const year = Number(match[1]);
  const month = Number(match[2]);
  const day = Number(match[3]);
  const date = new Date(year, month - 1, day);
  if (date.getFullYear() !== year || date.getMonth() !== month - 1 || date.getDate() !== day) {
    return "Not recorded";
  }
  return new Intl.DateTimeFormat("en-PH", {
    month: "long", day: "numeric", year: "numeric",
  }).format(date);
}

function todayInPhilippines() {
  const parts = new Intl.DateTimeFormat("en-US", {
    timeZone: "Asia/Manila", year: "numeric", month: "2-digit", day: "2-digit",
  }).formatToParts(new Date());
  const part = (type) => parts.find((item) => item.type === type)?.value || "";
  return `${part("year")}-${part("month")}-${part("day")}`;
}

function errorMessage(response, data) {
  if (response.status === 401) return "Your session has expired. Please sign in again.";
  if (response.status === 403) return "This page requires an active renter account.";
  if (response.status === 429) return "Too many requests. Please try again later.";
  if (response.status < 500 && typeof data?.detail === "string") return data.detail;
  return "Could not load rental information. Please try again in a moment.";
}

function retrievalMessage(message) {
  if (typeof navigator !== "undefined" && navigator.onLine === false) {
    return "Check your internet connection and try again.";
  }
  if (/^(failed to fetch|networkerror.*|load failed|network request failed)$/i.test(message || "")) {
    return "Unable to retrieve rental information. Please try again in a moment.";
  }
  return message;
}

function Status({ item, future = false }) {
  const ended = item.status === "ended";
  return (
    <span className={`mr-status ${ended ? "ended" : ""}`}>
      {ended ? <History size={14} /> : future ? <Clock3 size={14} /> : <CheckCircle2 size={14} />}
      {ended ? "Ended" : future ? "Upcoming move-in" : "Active rental"}
    </span>
  );
}

function Detail({ label, value }) {
  return (
    <div>
      <span className="mr-field-label">{label}</span>
      <div className="mr-field-value">{value}</div>
    </div>
  );
}

// Compare calendar dates at UTC midnight after determining today's date in Manila.
function duration(start, today) {
  if (displayDate(start) === "Not recorded") return "Not recorded";
  const from = new Date(start.slice(0, 10));
  const to = new Date(today);
  const days = (a, b) => (b - a) / 86400000;
  const unit = (n, label) => `${n} ${label}${n === 1 ? "" : "s"}`;
  if (from > to) return unit(days(to, from), "day");
  if (+from === +to) return "Moved in today";

  // Clamp anniversaries to the last day of shorter months.
  function anniversary(month) {
    const year = to.getUTCFullYear();
    const last = new Date(Date.UTC(year, month + 1, 0)).getUTCDate();
    return new Date(Date.UTC(year, month, Math.min(last, from.getUTCDate())));
  }
  let month = to.getUTCMonth();
  if (anniversary(month) > to) month--;
  const months = (to.getUTCFullYear() - from.getUTCFullYear()) * 12 + month - from.getUTCMonth();
  const remainder = days(anniversary(month), to);
  return [months && unit(months, "month"), remainder && unit(remainder, "day")].filter(Boolean).join(", ");
}

function RentalImage({ photo }) {
  const [failed, setFailed] = useState(false);
  return photo && !failed
    ? <img className="mr-photo" src={photo} alt="Rental property" onError={() => setFailed(true)} />
    : <img className="mr-art" src={homeArt} alt="" />;
}

export default function MyRental({ account, onBack, onNavigate }) {
  const isRenter = account?.role === "renter";
  const [records, setRecords] = useState([]);
  const [loading, setLoading] = useState(isRenter);
  const [error, setError] = useState("");
  const [revision, setRevision] = useState(0);

  useEffect(() => {
    if (!isRenter) {
      setRecords([]);
      setLoading(false);
      return undefined;
    }

    const controller = new AbortController();
    setLoading(true);
    setError("");

    async function loadRental() {
      try {
        const response = await fetch(TENANCIES_API, {
          method: "GET", credentials: "include", mode: "cors",
          cache: "no-store", redirect: "error", signal: controller.signal,
        });
        let body = null;
        try { body = await response.json(); } catch { /* Do not display HTML errors. */ }

        if (!response.ok) throw new Error(errorMessage(response, body));
        if (!Array.isArray(body?.tenancies)) {
          throw new Error("The backend returned an unexpected rental response.");
        }
        if (!controller.signal.aborted) setRecords(body.tenancies);
      } catch (caught) {
        if (!controller.signal.aborted) {
          setRecords([]);
          setError(caught instanceof Error ? caught.message : "Unable to load rental information.");
        }
      } finally {
        if (!controller.signal.aborted) setLoading(false);
      }
    }

    loadRental();
    return () => controller.abort();
  }, [isRenter, revision]);

  const { current, history } = useMemo(() => {
    return {
      current: records.find((row) => row.status === "active") || null,
      history: records.filter((row) => row.status === "ended"),
    };
  }, [records]);

  const today = todayInPhilippines();
  const upcomingMoveIn = current?.move_in_date?.slice(0, 10) > today;
  const dueDay = ordinal(Number(current?.rent_due_day));

  return (
    <section className="mr-page" aria-label="My Rental">
      <div className="mr-head">
        {onBack && <button className="mr-btn" type="button" onClick={onBack}>
          <ArrowLeft size={16} /> Dashboard
        </button>}
        {isRenter && <button className="mr-btn" type="button" disabled={loading}
          onClick={() => setRevision(value => value + 1)}>
          {loading ? <LoadingSpinner size="small" inheritColor decorative /> : <RefreshCw size={16} />} Refresh
        </button>}
      </div>
      {!isRenter ? (
        <div className="mr-state" role="alert">
          <ShieldCheck size={32} />
          <h2>Renter access required</h2>
          <p>This page is for authenticated renter accounts only.</p>
        </div>
      ) : loading ? (
        <SkeletonRegion label="Retrieving your tenancy records from Dormora.">
          <div style={{ marginTop: 15 }}>
            <SkeletonBanner actions={0} />
          </div>
          <div className="mr-stats">
            {["Assigned room", "Agreed monthly rent", "Rent due day", "Rental duration"].map(label => (
              <div className="mr-stat" key={label}>
                <span>{label}</span>
                <strong><Skeleton variant="title" width="70%" height={23} /></strong>
              </div>
            ))}
          </div>
          <div className="mr-columns">
            <div className="mr-card dormora-ui-skeleton-stack">
              <h2>Rental information</h2>
              {[0, 1, 2, 3].map(index => <SkeletonRecord key={index} />)}
            </div>
            <div className="mr-card dormora-ui-skeleton-stack">
              <h2>Quick actions</h2>
              {[0, 1, 2].map(index => <Skeleton key={index} variant="button" width="100%" />)}
            </div>
          </div>
          <div className="mr-card dormora-ui-skeleton-stack" style={{ marginTop: 16 }}>
            <h2>Rental history</h2>
            {[0, 1].map(index => <SkeletonRecord key={index} />)}
          </div>
        </SkeletonRegion>
      ) : error ? (
        <div className="mr-state" role="alert">
          <Building2 size={32} />
          <h2>Unable to load your rental</h2>
          <p>{retrievalMessage(error)}</p>
          <button className="mr-btn primary" type="button"
            onClick={() => setRevision((value) => value + 1)}>
            <RefreshCw size={16} /> Try Again
          </button>
        </div>
      ) : (
        <>
          {!current ? (
            <div className="mr-state">
              <RentalImage />
              <h1>No active rental yet</h1>
              <p>Your rental details will appear here once a property owner assigns you a room.</p>
              <div className="mr-links">
                <button className="mr-btn primary" onClick={() => onNavigate("discover")}>Discover Dorms</button>
                <button className="mr-btn" onClick={() => onNavigate("my-inquiries")}>My Inquiries</button>
              </div>
            </div>
          ) : (
            <>
              <header className="mr-hero">
                <div>
                  <Status item={current} future={upcomingMoveIn} />
                  <h1>{current.property_name || `Property #${current.property_id}`}</h1>
                  <p><MapPin size={16} />{current.property_address || "Address not recorded"}</p>
                  <div className="mr-links">
                    <strong><DoorOpen size={16} />{current.room_label || "Room not recorded"}</strong>
                    <span>{upcomingMoveIn ? "Move-in" : "Move-in date"} {displayDate(current.move_in_date)}</span>
                  </div>
                </div>
                <RentalImage key={current.cover_photo_url} photo={current.cover_photo_url} />
              </header>

              <div className="mr-stats">
                {[
                  [DoorOpen, "Assigned room", current.room_label || "Not recorded"],
                  [Wallet, "Agreed monthly rent", peso(current.monthly_rent)],
                  [CalendarDays, "Rent due day", current.rent_due_day ? `${dueDay} of each month` : "Not recorded"],
                  [Clock3, upcomingMoveIn ? "Until move-in" : "Rental duration", duration(current.move_in_date, today)],
                ].map(([Icon, label, value]) => (
                  <div className="mr-stat" key={label}>
                    <span><Icon size={18} />{label}</span>
                    <strong>{value}</strong>
                  </div>
                ))}
              </div>

              <div className="mr-columns">
                <section className="mr-card">
                  <h2><Building2 size={20} /> Rental information</h2>
                  <div className="mr-details">
                    <Detail label="Move-in date" value={displayDate(current.move_in_date)} />
                    <Detail label="Rental status" value={upcomingMoveIn ? "Active, move-in scheduled" : "Active"} />
                    <Detail label="Tenancy reference" value={`#${current.id}`} />
                    <Detail label="Accepted inquiry reference" value={current.inquiry_id ? `#${current.inquiry_id}` : "Not recorded"} />
                  </div>
                </section>
                <nav className="mr-card" aria-label="Rental shortcuts">
                  <h2>Quick actions</h2>
                  {[
                    ["rent-payments", "View Rent Payments", Wallet],
                    ["payment-history", "Payment History", History],
                    ["my-inquiries", "My Inquiries", MessagesSquare],
                  ].map(([page, label, Icon]) => (
                    <button type="button" className="mr-btn" key={page} onClick={() => onNavigate(page)}>
                      <Icon size={18} />{label}<ChevronRight size={16} />
                    </button>
                  ))}
                </nav>
              </div>
              <p className="mr-note"><ShieldCheck size={18} />
                Your monthly rent is the agreed rate. Check Rent Payments for recorded charges and outstanding balances.
              </p>
            </>
          )}

          <section className="mr-card">
            <h2><History size={20} /> Rental history</h2>
            <ol className="mr-history">
              {[...(current ? [current] : []), ...history].map(item => (
                <li key={item.id}>
                  <div className="mr-row">
                    <h3>{item.property_name || `Property #${item.property_id}`}</h3>
                    <Status item={item} future={item === current && upcomingMoveIn} />
                  </div>
                  {item.property_address && <p>{item.property_address}</p>}
                  <div className="mr-links">
                    <strong>{item.room_label}</strong>
                    <span>Tenancy #{item.id}</span>
                    <span>{peso(item.monthly_rent)} / month</span>
                    <span>{item === current && upcomingMoveIn ? "Scheduled for " : ""}
                      {displayDate(item.move_in_date)}
                      {item !== current ? ` to ${displayDate(item.move_out_date)}` : !upcomingMoveIn && " to present"}
                    </span>
                  </div>
                </li>
              ))}
            </ol>
            {!history.length && <p className="mr-empty">No previous rentals yet. Completed stays will appear here.</p>}
          </section>
        </>
      )}
    </section>
  );
}
