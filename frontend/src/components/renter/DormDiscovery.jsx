/**
 * DORMORA — SYSTEM FUNCTIONALITY FILE 23
 * REPLACE: frontend/src/components/renter/DormDiscovery.jsx
 *
 * Published property discovery + authenticated rental inquiry form.
 * Existing authentication and CSRF protections are enforced by FastAPI.
 * This form never reserves a room, assigns a tenant, or takes payment.
 */
import { DORMORA_API_BASE_URL } from "../../services/dormoraApi.js";
import { useEffect, useMemo, useRef, useState } from "react";
import {
  ArrowLeft, ArrowRight, Building2, ChevronLeft, ChevronRight, Maximize2, CheckCircle2,
  DoorOpen, ImageIcon, Info, MapPin, RefreshCw, Search, Send,
  ShieldCheck, SlidersHorizontal, X,
} from "lucide-react";

import { SkeletonPropertyCard } from "../ui/Skeleton";
import { LoadingSpinner } from "../ui/LoadingSpinner";
import { useConnectivity } from "../../hooks/useConnectivity";

import discoveryArt from "../../assets/dorm-discovery.png";
import "../../styles/components/dorm-discovery.css";

const API_BASE = DORMORA_API_BASE_URL;
const DISCOVERY_PATH = "/api/renter/discovery";
const INQUIRY_PATH = "/api/rental-inquiries";

function formatPeso(value) {
  const number = Number(value);
  if (!Number.isFinite(number) || number < 0) return "—";
  return new Intl.NumberFormat("en-PH", {
    style: "currency", currency: "PHP",
    minimumFractionDigits: 0, maximumFractionDigits: 2,
  }).format(number);
}

function todayInManila() {
  return new Intl.DateTimeFormat("en-CA", {
    timeZone: "Asia/Manila", year: "numeric", month: "2-digit", day: "2-digit",
  }).format(new Date());
}

async function apiJson(path, options = {}) {
  const response = await fetch(`${API_BASE}${path}`, {
    method: "GET",
    mode: "cors",
    credentials: "include",
    cache: "no-store",
    redirect: "error",
    headers: { Accept: "application/json", ...options.headers },
    ...options,
  });
  let data = null;
  try { data = await response.json(); } catch { /* Non-JSON response. */ }
  return { response, data };
}

function errorMessage(response, data, fallback) {
  if (response.status === 401) return "Your session expired. Please sign in again.";
  if (response.status === 403) return "This action is not permitted. Check your account or refresh the page.";
  if (response.status === 404) return "This property or endpoint is no longer available.";
  if (response.status === 409) return "You already have a pending inquiry for this property.";
  if (typeof data?.detail === "string" && data.detail) return data.detail;
  if (response.status === 422) return "Please check the inquiry fields and try again.";
  return fallback;
}

async function findPendingInquiry(propertyId, signal) {
  const { response, data } = await apiJson(`${INQUIRY_PATH}/mine`, { signal });
  if (!response.ok) {
    throw new Error(errorMessage(response, data, "Unable to check your existing inquiries."));
  }
  if (!Array.isArray(data?.inquiries)) {
    throw new Error("Unexpected inquiry list returned by the server.");
  }
  return data.inquiries.find(
    (inquiry) => Number(inquiry.property_id) === Number(propertyId) && inquiry.status === "pending"
  ) || null;
}

function PropertyImage({ src, alt }) {
  const [failed, setFailed] = useState(false);
  useEffect(() => setFailed(false), [src]);
  if (!src || failed) {
    return <div className="dd-photo-fallback"><ImageIcon size={36} /><span>No photo available</span></div>;
  }
  return (
    <img className="dd-photo" src={src} alt={alt} loading="lazy"
      referrerPolicy="no-referrer" onError={() => setFailed(true)} />
  );
}

function AvailabilityBadge({ available }) {
  const count = Math.max(0, Number(available) || 0);
  const hasRooms = count > 0;
  return (
    <span className={`dd-card-badge ${hasRooms ? "" : "full"}`}>
      {hasRooms ? <CheckCircle2 size={13} /> : <DoorOpen size={13} />}
      {hasRooms ? `${count} ${count === 1 ? "room" : "rooms"} available` : "No available rooms"}
    </span>
  );
}

function PropertyCard({ property, onView }) {
  return (
    <article className="dd-card">
      <div className="dd-card-photo">
        <PropertyImage src={property.cover_photo_url} alt={`${property.name} property photo`} />
        <AvailabilityBadge available={property.available_rooms} />
      </div>
      <div className="dd-card-content">
        <h3>{property.name}</h3>
        <div className="dd-address"><MapPin size={15} /><span>{property.address}</span></div>
        <p className="dd-description">{property.description || "No description provided."}</p>
        <div className="dd-card-bottom">
          <div className="dd-price"><strong>{formatPeso(property.monthly_rent)}</strong><span>/ month</span></div>
          <button className="dd-button primary" type="button" data-property={property.id} onClick={() => onView(property.id)}>
            View Details <ArrowRight size={15} />
          </button>
        </div>
      </div>
    </article>
  );
}

function InquiryForm({ property }) {
  const [message, setMessage] = useState("");
  const [preferredDate, setPreferredDate] = useState("");
  const [pendingInquiry, setPendingInquiry] = useState(null);
  const [checking, setChecking] = useState(true);
  const [lookupError, setLookupError] = useState("");
  const [submitting, setSubmitting] = useState(false);
  const [feedback, setFeedback] = useState(null);
  const [recheck, setRecheck] = useState(0);
  const hasRooms = Number(property.available_rooms) > 0;
  const earliestDate = todayInManila();

  useEffect(() => {
    const controller = new AbortController();
    setChecking(true);
    setLookupError("");
    (async () => {
      try {
        const existing = await findPendingInquiry(property.id, controller.signal);
        if (!controller.signal.aborted) {
          setPendingInquiry(existing);
          if (existing) setFeedback(null);
        }
      } catch (error) {
        if (!controller.signal.aborted) setLookupError(error.message || "Could not verify inquiry status.");
      } finally {
        if (!controller.signal.aborted) setChecking(false);
      }
    })();
    return () => controller.abort();
  }, [property.id, recheck]);

  async function submitInquiry(event) {
    event.preventDefault();
    if (submitting || checking || pendingInquiry || !hasRooms) return;

    const cleanMessage = message.trim();
    if (cleanMessage.length > 1000) {
      setFeedback({ type: "error", text: "Message must be 1000 characters or fewer." });
      return;
    }
    if (preferredDate && preferredDate < earliestDate) {
      setFeedback({ type: "error", text: "Choose a future move-in date." });
      return;
    }

    setSubmitting(true);
    setFeedback(null);
    let postStarted = false;

    try {
      // Same signed-cookie + X-CSRF-Token flow as Dormora's login forms.
      const csrf = await apiJson("/api/csrf");
      if (!csrf.response.ok || typeof csrf.data?.csrf_token !== "string" || !csrf.data.csrf_token) {
        throw new Error(errorMessage(csrf.response, csrf.data, "Could not obtain a CSRF token. Refresh and try again."));
      }

      postStarted = true;
      const { response, data } = await apiJson(INQUIRY_PATH, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": csrf.data.csrf_token,
        },
        body: JSON.stringify({
          property_id: property.id,
          message: cleanMessage || null,
          preferred_move_in_date: preferredDate || null,
        }),
      });

      if (response.status === 201) {
        setPendingInquiry({ id: data?.id ?? null, property_id: property.id, status: "pending" });
        setFeedback({ type: "success", text: "Your rental inquiry was submitted and is awaiting the property owner's review." });
        return;
      }

      if (response.status === 409) {
        // Database uniqueness prevents a second pending request.
        try {
          const existing = await findPendingInquiry(property.id);
          if (existing) setPendingInquiry(existing);
        } catch { /* Keep the server response; never retry automatically. */ }
        setFeedback({ type: "info", text: errorMessage(response, data, "You already have a pending inquiry.") });
        return;
      }

      // A received HTTP response is a definite rejection, not an unknown outcome.
      setFeedback({
        type: "error",
        text: errorMessage(response, data, "The inquiry could not be submitted."),
      });
    } catch (error) {
      if (postStarted) {
        // A connection failure after POST may have occurred after a DB commit.
        // Check the server before allowing another attempt.
        try {
          const existing = await findPendingInquiry(property.id);
          if (existing) {
            setPendingInquiry(existing);
            setFeedback({ type: "info", text: "A pending inquiry was found. Please review your inquiries before taking further action." });
          } else {
            setFeedback({ type: "uncertain", text: "The connection was interrupted, so submission could not be confirmed. Check your inquiry status before trying again." });
          }
        } catch {
          setFeedback({ type: "uncertain", text: "Submission status is unknown. Do not submit again until you have checked your existing inquiries." });
        }
      } else {
        setFeedback({ type: "error", text: error.message || "Could not connect to Dormora." });
      }
    } finally {
      setSubmitting(false);
    }
  }

  return (
    <section className="dd-inquiry" aria-labelledby="dd-inquiry-title">
      <div className="dd-inquiry-heading"><Send size={21} /><h3 id="dd-inquiry-title">Send a Rental Inquiry</h3></div>
      <p className="dd-inquiry-subtitle">
        Ask the property owner about renting a room. Sending an inquiry does not reserve a room or create a payment.
      </p>

      {checking && (
        <div className="dd-notice" role="status"><LoadingSpinner size="small" decorative /><span>Checking your existing inquiries...</span></div>
      )}
      {!checking && pendingInquiry && (
        <div className="dd-notice" role="status">
          <CheckCircle2 size={18} />
          <div><strong>Inquiry pending</strong><p>You already have a pending inquiry for this property. The owner can review it. You cannot send another pending inquiry.</p></div>
        </div>
      )}
      {!checking && lookupError && !pendingInquiry && (
        <div className="dd-notice" role="alert">
          <Info size={18} /><div><strong>Inquiry status unavailable</strong><p>{lookupError}</p></div>
        </div>
      )}
      {!hasRooms && !pendingInquiry && (
        <div className="dd-notice"><Info size={18} /><span>This property currently has no available rooms, so new inquiries are disabled.</span></div>
      )}

      {feedback && (
        <div className={`dd-notice ${feedback.type === "error" ? "error" : ""}`} role="status">
          {feedback.type === "success" ? <CheckCircle2 size={18} /> : <Info size={18} />}
          <span>{feedback.text}</span>
        </div>
      )}

      {!pendingInquiry && hasRooms && (
        <form className="dd-form" onSubmit={submitInquiry}>
          <label className="dd-field">
            <span>Message to the owner (optional)</span>
            <textarea value={message} onChange={(event) => setMessage(event.target.value)}
              maxLength={1000} disabled={submitting || checking || feedback?.type === "uncertain"}
              placeholder="Hello! I'm interested in this property. May I ask about the available rooms?" />
            <small className="dd-guidance">
              <span>Keep passwords and sensitive account information out of your message.</span>
              <span>{message.length} / 1000</span>
            </small>
          </label>
          <label className="dd-field">
            <span>Preferred move-in date (optional)</span>
            <input type="date" min={earliestDate} value={preferredDate}
              disabled={submitting || checking || feedback?.type === "uncertain"}
              onChange={(event) => setPreferredDate(event.target.value)} />
          </label>
          <div className="dd-form-footer">
            <p>Only the owner of this property can review your inquiry. An accepted inquiry is not yet a room assignment.</p>
            <div className="dd-tools-row">
              {(lookupError || feedback?.type === "uncertain") && (
                <button className="dd-button" type="button" disabled={checking || submitting}
                  onClick={() => setRecheck((value) => value + 1)}>
                  <RefreshCw size={16} /> Check Status
                </button>
              )}
              <button className="dd-button primary" type="submit"
                disabled={checking || submitting || feedback?.type === "uncertain"}>
                {submitting ? <LoadingSpinner size="small" inheritColor decorative /> : <Send size={16} />}
                {submitting ? "Submitting..." : "Send Inquiry"}
              </button>
            </div>
          </div>
        </form>
      )}
    </section>
  );
}

function PhotoGallery({ property }) {
  const [photoIndex, setPhotoIndex] = useState(0);
  const viewer = useRef(null);
  const touchStart = useRef(null);
  const images = Array.isArray(property.photo_urls) && property.photo_urls.length
    ? property.photo_urls : [property.cover_photo_url].filter(Boolean);
  const photo = images[photoIndex];
  const alt = `${property.name} photo ${photoIndex + 1}`;

  function move(delta) {
    if (images.length > 1) setPhotoIndex(index => (index + delta + images.length) % images.length);
  }

  function handleKey(event) {
    if (event.key === "ArrowLeft" || event.key === "ArrowRight") {
      event.preventDefault();
      move(event.key === "ArrowLeft" ? -1 : 1);
    }
  }

  const swipe = {
    onTouchStart(event) {
      touchStart.current = event.touches.length === 1 ? event.touches[0] : null;
    },
    onTouchEnd(event) {
      const start = touchStart.current;
      touchStart.current = null;
      if (!start) return;
      const end = event.changedTouches[0];
      const dx = end.clientX - start.clientX;
      if (Math.abs(dx) > 50 && Math.abs(dx) > Math.abs(end.clientY - start.clientY)) move(dx > 0 ? -1 : 1);
    },
  };

  const controls = images.length > 1 && (
    <>
      <button type="button" className="dd-round dd-prev" aria-label="Previous photo" onClick={() => move(-1)}><ChevronLeft /></button>
      <button type="button" className="dd-round dd-next" aria-label="Next photo" onClick={() => move(1)}><ChevronRight /></button>
      <span className="dd-counter" aria-live="polite">{photoIndex + 1} of {images.length}</span>
    </>
  );
  const thumbs = (
    <>
          {images.length > 1 && (
            <div className="dd-gallery-thumbs">
              {images.map((url, index) => (
                <button key={`${url}-${index}`} className={`dd-photo-thumb ${photoIndex === index ? "active" : ""}`}
                  type="button" aria-label={`View property photo ${index + 1}`}
                  aria-pressed={photoIndex === index} onClick={() => setPhotoIndex(index)}>
                  <PropertyImage src={url} alt={`Thumbnail ${index + 1}`} />
                </button>
              ))}
            </div>
          )}
    </>
  );

  return (
    <>
      <div className="dd-gallery" onKeyDown={handleKey}>
        <div className="dd-frame" {...swipe}>
          <button type="button" className="dd-expand" aria-label="Expand property photo"
            disabled={!photo} onClick={() => viewer.current.showModal()}>
            <PropertyImage key={photo} src={photo} alt={alt} />
            {photo && <span className="dd-round"><Maximize2 size={18} /></span>}
          </button>
          {controls}
        </div>
        {thumbs}
      </div>
      <dialog className="dd-viewer" ref={viewer} aria-label={property.name} onKeyDown={handleKey}
        onClick={event => { if (event.target === viewer.current) viewer.current.close(); }}>
        <div className="dd-viewer-title">
          <strong>{property.name}</strong>
          <button type="button" className="dd-round" aria-label="Close photo viewer" onClick={() => viewer.current.close()}><X /></button>
        </div>
        <div className="dd-frame" {...swipe}>
          <PropertyImage key={photo} src={photo} alt={alt} />
          {controls}
        </div>
        {thumbs}
      </dialog>
    </>
  );
}

function DiscoveryDetail({ property, onBack }) {
  const panel = useRef(null);

  useEffect(() => {
    const element = panel.current;
    // Keep tall forms fully reachable on shorter screens.
    const measure = () => element.toggleAttribute("data-sticky", element.offsetHeight + 112 <= window.innerHeight);
    const observer = new ResizeObserver(measure);
    observer.observe(element);
    window.addEventListener("resize", measure);
    return () => {
      observer.disconnect();
      window.removeEventListener("resize", measure);
    };
  }, []);

  return (
    <article className="dd-detail">
      <header className="dd-detail-heading">
        <button className="dd-back" type="button" onClick={onBack}><ArrowLeft size={17} /> Back to Results</button>
        <h1>{property.name}</h1>
        <div className="dd-address"><MapPin size={16} />{property.address}</div>
        <div className="dd-mobile-summary">
          <div className="dd-price"><strong>{formatPeso(property.monthly_rent)}</strong> / month</div>
          <a href="#dd-inquiry">Inquiry details</a>
        </div>
      </header>
      <PhotoGallery property={property} />
      <div className="dd-about">
          <div className="dd-detail-stats">
            <div className="dd-detail-stat"><Building2 size={23} /><div><strong>{property.total_rooms ?? "—"}</strong><span>Total Rooms</span></div></div>
            <div className="dd-detail-stat"><DoorOpen size={23} /><div><strong>{property.available_rooms ?? "—"}</strong><span>Available Rooms</span></div></div>
          </div>
          <h3>About This Property</h3>
          <p className="dd-full-description">{property.description || "No property description available."}</p>
          <div className="dd-info"><ShieldCheck size={16} />
            Published Dormora property. Viewing a listing or sending an inquiry never charges you or reserves a room.
          </div>
      </div>
      <aside ref={panel} className="dd-panel" id="dd-inquiry">
        <div className="dd-panel-top">
          <div className="dd-price"><strong>{formatPeso(property.monthly_rent)}</strong> / month</div>
          <AvailabilityBadge available={property.available_rooms} />
        </div>
        <InquiryForm key={property.id} property={property} />
      </aside>
    </article>
  );
}

export default function DormDiscovery({ account, onBack }) {
  const isRenter = account?.role === "renter";
  const { isOffline } = useConnectivity();
  const [search, setSearch] = useState("");
  const [sortOrder, setSortOrder] = useState("newest");
  const [availableOnly, setAvailableOnly] = useState(false);
  const [properties, setProperties] = useState([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");
  const [reloadCount, setReloadCount] = useState(0);
  const [selectedId, setSelectedId] = useState(null);
  const [selectedProperty, setSelectedProperty] = useState(null);
  const [detailLoading, setDetailLoading] = useState(false);
  const [detailError, setDetailError] = useState("");

  useEffect(() => {
    if (!isRenter) { setLoading(false); return undefined; }
    const controller = new AbortController();
    const timer = window.setTimeout(async () => {
      setLoading(true);
      setError("");
      try {
        const params = new URLSearchParams({ search: search.trim(), limit: "50" });
        const { response, data } = await apiJson(`${DISCOVERY_PATH}?${params.toString()}`, { signal: controller.signal });
        if (!response.ok) throw new Error(errorMessage(response, data, "Unable to load dorm listings."));
        if (!Array.isArray(data?.properties)) throw new Error("Unexpected property list from the server.");
        if (!controller.signal.aborted) setProperties(data.properties);
      } catch (caught) {
        if (!controller.signal.aborted) setError(caught.message || "Could not connect to Dormora.");
      } finally {
        if (!controller.signal.aborted) setLoading(false);
      }
    }, search.trim() ? 350 : 0);
    return () => { window.clearTimeout(timer); controller.abort(); };
  }, [isRenter, search, reloadCount]);

  useEffect(() => {
    if (!isRenter || selectedId === null) return undefined;
    const controller = new AbortController();
    setDetailLoading(true);
    setDetailError("");
    setSelectedProperty(null);
    (async () => {
      try {
        const { response, data } = await apiJson(`${DISCOVERY_PATH}/${selectedId}`, { signal: controller.signal });
        if (!response.ok) throw new Error(errorMessage(response, data, "Unable to load property details."));
        if (!data?.property || typeof data.property !== "object") throw new Error("Unexpected property details returned by the server.");
        if (!controller.signal.aborted) setSelectedProperty(data.property);
      } catch (caught) {
        if (!controller.signal.aborted) setDetailError(caught.message || "Unable to load property details.");
      } finally {
        if (!controller.signal.aborted) setDetailLoading(false);
      }
    })();
    return () => controller.abort();
  }, [isRenter, selectedId]);

  const visibleProperties = useMemo(() => {
    const results = properties.filter((property) => !availableOnly || Number(property.available_rooms) > 0);
    if (sortOrder === "price-low") results.sort((a, b) => Number(a.monthly_rent) - Number(b.monthly_rent));
    else if (sortOrder === "price-high") results.sort((a, b) => Number(b.monthly_rent) - Number(a.monthly_rent));
    else if (sortOrder === "rooms") results.sort((a, b) => Number(b.available_rooms) - Number(a.available_rooms));
    return results;
  }, [properties, availableOnly, sortOrder]);

  function viewProperty(id) {
    setSelectedId(id);
    window.scrollTo({ top: 0, behavior: "instant" });
  }

  function returnToResults() {
    setSelectedId(null);
    setSelectedProperty(null);
    setDetailError("");
    requestAnimationFrame(() => {
      const button = document.querySelector(`.dd-page [data-property="${CSS.escape(String(selectedId))}"]`);
      button?.focus({ preventScroll: true });
      button?.scrollIntoView({ block: "center", behavior: "instant" });
    });
  }

  if (!isRenter) {
    return <section className="dd-page"><div className="dd-state" role="alert">
      <Building2 size={36} /><h3>Renter Access Required</h3><p>This page is available to registered renter accounts.</p>
    </div></section>;
  }

  if (selectedId !== null) {
    return <section className="dd-page">
      {detailLoading ? (
        <div className="dd-state" role="status"><LoadingSpinner size="large" decorative /><h3>Loading Property Details</h3><p>Retrieving the latest information from Dormora.</p></div>
      ) : detailError ? (
        <div className="dd-state" role="alert"><Building2 size={33} /><h3>Property Unavailable</h3><p>{isOffline ? "Check your internet connection, then return to results and try again." : (detailError === "Failed to fetch" ? "Unable to retrieve property details. Return to results and try again." : detailError)}</p>
          <button className="dd-button" type="button" onClick={returnToResults}><ArrowLeft size={16} /> Back to Results</button></div>
      ) : selectedProperty ? (
        <DiscoveryDetail key={selectedProperty.id} property={selectedProperty} onBack={returnToResults} />
      ) : null}
    </section>;
  }

  return (
    <section className="dd-page">
      <div className="dd-intro">
        <div>
          <h1>Find your next space.</h1>
          <p>Compare monthly rent, explore photos, and ask owners about available rooms.</p>
          {onBack && <button className="dd-back" type="button" onClick={onBack}><ArrowLeft size={16} /> Dashboard</button>}
        </div>
        <img src={discoveryArt} alt="" />
      </div>
      <div className="dd-toolbar">
        <label className="dd-search"><Search size={18} /><input type="search" value={search} onChange={(event) => setSearch(event.target.value)}
          placeholder="Search by property name or location" aria-label="Search dorm properties" maxLength={100} />
          {search && <button type="button" aria-label="Clear search" onClick={() => setSearch("")}><X size={16} /></button>}</label>
        <label className="dd-select-wrap"><SlidersHorizontal size={17} />
          <select className="dd-select" value={sortOrder} onChange={(event) => setSortOrder(event.target.value)} aria-label="Sort properties">
            <option value="newest">Newest Listings</option><option value="price-low">Lowest Price</option>
            <option value="price-high">Highest Price</option><option value="rooms">Most Available Rooms</option>
          </select>
        </label>
      </div>
      <div className="dd-filter-row" aria-live="polite">
        <p>{loading ? "Loading published listings..." : error ? "Listings unavailable" : `${visibleProperties.length} ${visibleProperties.length === 1 ? "property" : "properties"} found`}</p>
        <label className="dd-filter"><input type="checkbox" checked={availableOnly} onChange={(event) => setAvailableOnly(event.target.checked)} /> Available rooms only</label>
        <button className="dd-button" type="button" onClick={() => setReloadCount(value => value + 1)} disabled={loading} aria-busy={loading}>{loading ? <LoadingSpinner size="small" inheritColor decorative /> : <RefreshCw size={16} />} Refresh</button>
      </div>
      {loading ? (
        <div className="dd-grid" aria-hidden="true">{[1,2,3].map(id => <SkeletonPropertyCard key={id} />)}</div>
      ) : error ? (
        <div className="dd-state" role="alert"><Building2 size={36} /><h3>Unable to Load Dorms</h3><p>{isOffline ? "Check your internet connection and try again." : (error === "Failed to fetch" ? "Unable to retrieve dorm listings. Please try again in a moment." : error)}</p>
          <button className="dd-button primary" type="button" onClick={() => setReloadCount((value) => value + 1)}><RefreshCw size={16} /> Try Again</button></div>
      ) : visibleProperties.length === 0 ? (
        <div className="dd-state"><Search size={36} /><h3>{search.trim() || availableOnly ? "No matching properties" : "No properties published yet"}</h3>
          <p>{search.trim() || availableOnly ? "No published properties match your search or filters." : "No properties have been published yet. Check back when owners publish their listings."}</p>
          {(search || availableOnly) && <button className="dd-button" type="button" onClick={() => { setSearch(""); setAvailableOnly(false); }}>Clear Filters</button>}</div>
      ) : (
        <div className="dd-grid">{visibleProperties.map((property) => <PropertyCard key={property.id} property={property} onView={viewProperty} />)}</div>
      )}
    </section>
  );
}
