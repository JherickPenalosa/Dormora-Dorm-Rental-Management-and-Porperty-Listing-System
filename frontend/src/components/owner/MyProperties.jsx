
/*
 * DORMORA — SYSTEM FUNCTIONALITY FILE 13
 * REPLACE: frontend/src/components/owner/MyProperties.jsx
 *
 * Adds Edit and Publish controls to the working property listing page.
 * Retains photo upload (3–8 images), owner listings, summaries, search,
 * and high-contrast photo overlays for light/dark themes.
 * Uses File 12's POST /{property_id}/edit and /{property_id}/publish endpoints.
 */

import { DORMORA_API_BASE_URL } from "../../services/dormoraApi.js";
import { useCallback, useEffect, useRef, useState } from "react";
import {
  ArrowLeft, Building2, Camera, CheckCircle2, DoorOpen,
  ImagePlus, MapPin, Pencil, Plus, Search, Send, Trash2, X,
} from "lucide-react";

import Skeleton, { SkeletonPropertyCard } from "../ui/Skeleton";
import { LoadingSpinner } from "../ui/LoadingSpinner";
import OwnerFeatureHeader from "./OwnerFeatureHeader.jsx";
import propertyHeaderIllustration from "../../assets/dorm-discovery.png";
import "../../styles/components/my-properties.css";
import "../../styles/components/owner-feature-header.css";

const API_BASE = DORMORA_API_BASE_URL;
const OWNER_URL = `${API_BASE}/api/owner/properties`;
const MAX_PHOTOS = 8;
const MAX_PHOTO_SIZE = 5 * 1024 * 1024;
const PHOTO_TYPES = ["image/jpeg", "image/png", "image/webp"];

const EMPTY_FORM = {
  name: "",
  address: "",
  description: "",
  monthly_rent: "",
  total_rooms: "",
  available_rooms: "",
};

function formatPeso(value) {
  const amount = Number(value);
  if (!Number.isFinite(amount) || amount < 0) return "—";
  return new Intl.NumberFormat("en-PH", {
    style: "currency", currency: "PHP", minimumFractionDigits: 2, maximumFractionDigits: 2,
  }).format(amount);
}

function validateProperty(form, photos, isEditing) {
  if (!form.name.trim()) return "Enter the dorm or property name.";
  if (!form.address.trim()) return "Enter the complete property address.";
  if (!form.description.trim()) return "Enter a property description.";
  const rent = Number(form.monthly_rent);
  const total = Number(form.total_rooms);
  const available = Number(form.available_rooms);
  if (!Number.isFinite(rent) || rent <= 0) return "Monthly rent must be greater than zero.";
  if (!Number.isInteger(total) || total < 1) return "Total rooms must be at least one.";
  if (!Number.isInteger(available) || available < 0 || available > total) {
    return "Available rooms must be between zero and total rooms.";
  }
  if (!isEditing && photos.length < 3) return "Upload at least three property photos.";
  return "";
}

async function getCsrfToken() {
  const response = await fetch(`${API_BASE}/api/csrf`, {
    credentials: "include", cache: "no-store", mode: "cors", redirect: "error",
  });
  if (!response.ok) throw new Error("Could not retrieve the form security token.");
  const body = await response.json();
  if (typeof body?.csrf_token !== "string" || !body.csrf_token) {
    throw new Error("The form security token is missing.");
  }
  return body.csrf_token;
}

async function failureMessage(response, fallback) {
  if (response.status === 401) return "Your session has expired. Sign in again.";
  if (response.status === 403) return "Your account is not permitted to perform this action.";
  if (response.status === 404 || response.status === 405) return "This property action is not connected to FastAPI yet.";
  try {
    const data = await response.json();
    if (typeof data?.detail === "string" && data.detail.length <= 250) return data.detail;
  } catch { /* Use the fallback. */ }
  return fallback;
}

function ListingPreview({ property, upload }) {
  const cover = property.cover_photo_url || property.photo_urls?.[0];
  const photo = upload || (/^https?:\/\//.test(cover) ? cover : null);
  const [failed, setFailed] = useState(null);
  const available = property.available_rooms;
  const total = property.total_rooms;
  const valid = available !== "" && available != null && Number.isInteger(+total) && +total > 0 && Number.isInteger(+available) &&
    +available >= 0 && +available <= +total;
  return (
    <>
      <div className="mp-image">
        {photo && photo !== failed
          ? <img src={photo} alt={property.name || "Property preview"} onError={() => setFailed(photo)} />
          : <Building2 size={44} />}
        <span className={`mp-status ${property.status || "draft"}`}>{property.status || "draft"}</span>
      </div>
      <div className="mp-info">
        <h3>{property.name || "Property name"}</h3>
        <p><MapPin size={15} />{property.address || "Property address"}</p>
        <div className="mp-price"><strong>{property.monthly_rent ? formatPeso(property.monthly_rent) : "?"}</strong> / month</div>
        <div className="mp-rooms">
          <DoorOpen size={16} />
          {valid ? `${available} of ${total} ${+total === 1 ? "room" : "rooms"} available` : "Check room counts"}
        </div>
        {valid && <div className="mp-track" aria-hidden="true">
          <div style={{ width: `${100 * available / total}%` }} />
        </div>}
      </div>
    </>
  );
}

export default function MyProperties({ account, onBack }) {
  const isOwner = account?.role === "property_owner";
  const formRef = useRef(null);
  const [properties, setProperties] = useState([]);
  const [loading, setLoading] = useState(true);
  const [loadError, setLoadError] = useState("");
  const [formOpen, setFormOpen] = useState(false);
  const [editingId, setEditingId] = useState(null);
  const [form, setForm] = useState({ ...EMPTY_FORM });
  const [photos, setPhotos] = useState([]);
  const [previewUrls, setPreviewUrls] = useState([]);
  const [formError, setFormError] = useState("");
  const [notice, setNotice] = useState("");
  const [saving, setSaving] = useState(false);
  const [publishingId, setPublishingId] = useState(null);
  const [status, setStatus] = useState("all");
  const [search, setSearch] = useState("");
  const isEditing = editingId !== null;

  const loadProperties = useCallback(async (signal) => {
    setLoading(true);
    setLoadError("");
    try {
      const response = await fetch(OWNER_URL, {
        credentials: "include", cache: "no-store", mode: "cors",
        redirect: "error", signal,
      });
      if (!response.ok) {
        throw new Error(await failureMessage(response, "Could not load properties from FastAPI."));
      }
      const body = await response.json();
      const rows = Array.isArray(body) ? body : body?.properties;
      if (!Array.isArray(rows)) throw new Error("The property response format is not recognized.");
      if (!signal?.aborted) setProperties(rows);
    } catch (error) {
      if (!signal?.aborted && error?.name !== "AbortError") {
        setLoadError(navigator.onLine === false
          ? "Check your internet connection and try again."
          : error instanceof TypeError
            ? "Unable to retrieve properties. Please try again in a moment."
            : error?.message || "Unable to connect to the property service.");
      }
    } finally {
      if (!signal?.aborted) setLoading(false);
    }
  }, []);

  useEffect(() => {
    if (!isOwner) return undefined;
    const controller = new AbortController();
    loadProperties(controller.signal);
    return () => controller.abort();
  }, [isOwner, loadProperties]);

  useEffect(() => {
    const urls = photos.map((file) => URL.createObjectURL(file));
    setPreviewUrls(urls);
    return () => urls.forEach((url) => URL.revokeObjectURL(url));
  }, [photos]);

  function updateField(key, value) {
    setForm((previous) => ({ ...previous, [key]: value }));
    setFormError("");
  }

  function showForm() {
    window.requestAnimationFrame(() => {
      formRef.current?.focus({ preventScroll: true });
      formRef.current?.scrollIntoView({ behavior: "auto", block: "start" });
    });
  }

  function startNew() {
    setEditingId(null);
    setForm({ ...EMPTY_FORM });
    setPhotos([]);
    setFormError("");
    setNotice("");
    setFormOpen(true);
    showForm();
  }

  function startEdit(property) {
    if (property.status === "archived") return;
    setEditingId(property.id);
    setForm({
      name: String(property.name ?? ""),
      address: String(property.address ?? ""),
      description: String(property.description ?? ""),
      monthly_rent: String(property.monthly_rent ?? ""),
      total_rooms: String(property.total_rooms ?? ""),
      available_rooms: String(property.available_rooms ?? ""),
    });
    setPhotos([]);
    setFormError("");
    setNotice("");
    setFormOpen(true);
    showForm();
  }

  function closeForm() {
    if (saving) return;
    setFormOpen(false);
    setEditingId(null);
    setForm({ ...EMPTY_FORM });
    setPhotos([]);
    setFormError("");
  }

  function addPhotos(event) {
    const selected = Array.from(event.target.files || []);
    event.target.value = "";
    const combined = [...photos, ...selected];
    if (combined.length > MAX_PHOTOS) {
      setFormError(`You can upload a maximum of ${MAX_PHOTOS} photos.`);
      return;
    }
    if (selected.some((file) => !PHOTO_TYPES.includes(file.type) || file.size > MAX_PHOTO_SIZE)) {
      setFormError("Use JPG, PNG or WebP images, maximum 5 MB each.");
      return;
    }
    setPhotos(combined);
    setFormError("");
  }

  async function submitListing(event) {
    event.preventDefault();
    if (saving || publishingId !== null || !isOwner) return;
    const error = validateProperty(form, photos, isEditing);
    if (error) { setFormError(error); return; }
    setSaving(true);
    setFormError("");
    setNotice("");
    let requestSent = false;
    try {
      const csrf = await getCsrfToken();
      const payload = new FormData();
      Object.entries(form).forEach(([key, value]) => payload.append(key, String(value).trim()));
      if (!isEditing) photos.forEach((photo) => payload.append("photos", photo));
      const url = isEditing ? `${OWNER_URL}/${editingId}/edit` : OWNER_URL;
      requestSent = true;
      const response = await fetch(url, {
        method: "POST", credentials: "include", mode: "cors", redirect: "error",
        headers: { "X-CSRF-Token": csrf }, body: payload,
      });
      if (!response.ok) {
        requestSent = false;
        throw new Error(await failureMessage(response, "The server rejected this property change."));
      }
      closeFormAfterSave();
      setNotice(isEditing ? "Property details updated successfully." : "Property saved as a draft. Publish it when you are ready.");
      await loadProperties();
    } catch (caught) {
      setFormError(requestSent
        ? "The connection was interrupted. Check the property list before submitting again."
        : caught?.message || "Unable to save the property.");
    } finally {
      setSaving(false);
    }
  }

  function closeFormAfterSave() {
    setFormOpen(false);
    setEditingId(null);
    setForm({ ...EMPTY_FORM });
    setPhotos([]);
  }

  async function publishProperty(property) {
    if (saving || publishingId !== null || !isOwner || property.status !== "draft") return;
    if (!window.confirm(`Publish "${property.name}"? Renters will be able to find this listing in Discover Dorms.`)) return;
    setPublishingId(property.id);
    setNotice("");
    let requestSent = false;
    try {
      const csrf = await getCsrfToken();
      requestSent = true;
      const response = await fetch(`${OWNER_URL}/${property.id}/publish`, {
        method: "POST", credentials: "include", mode: "cors", redirect: "error",
        headers: { "X-CSRF-Token": csrf },
      });
      if (!response.ok) {
        requestSent = false;
        throw new Error(await failureMessage(response, "Could not publish the property."));
      }
      setNotice(`"${property.name}" is now published.`);
      await loadProperties();
    } catch (caught) {
      setNotice(requestSent
        ? "The connection was interrupted. Refresh the listings to check whether publishing succeeded."
        : caught?.message || "Unable to publish the property.");
    } finally {
      setPublishingId(null);
    }
  }

  const editing = properties.find(property => property.id === editingId);
  const filtered = properties.filter((property) => {
    if (status !== "all" && property.status !== status) return false;
    const query = search.trim().toLowerCase();
    return String(property.name ?? "").toLowerCase().includes(query) ||
      String(property.address ?? "").toLowerCase().includes(query);
  });
  const totalRooms = properties.every((p) => Number.isFinite(Number(p.total_rooms)))
    ? properties.reduce((sum, p) => sum + Number(p.total_rooms), 0) : "—";
  const availableRooms = properties.every((p) => Number.isFinite(Number(p.available_rooms)))
    ? properties.reduce((sum, p) => sum + Number(p.available_rooms), 0) : "—";

  if (!isOwner) return <section role="alert">This page is for property-owner accounts only.</section>;

  return (
    <section className="mp-page">
      <OwnerFeatureHeader
        title="Your property portfolio"
        description="Manage listings, monthly rent, and room availability."
        illustration={<img src={propertyHeaderIllustration} alt="" />}
        actions={(
          <>
            {onBack && <button type="button" className="mp-button" onClick={onBack}>
              <ArrowLeft size={17} /> Dashboard
            </button>}
            <button type="button" className="mp-button primary"
              disabled={formOpen || saving || publishingId !== null} onClick={startNew}>
              <Plus size={17} /> Add Property
            </button>
          </>
        )}
      />

      <div className="mp-overview">
        {[
          ["My Listings", loading || loadError ? "—" : properties.length, Building2],
          ["Total Rooms", loading || loadError ? "—" : totalRooms, DoorOpen],
          ["Available Rooms", loading || loadError ? "—" : availableRooms, CheckCircle2],
        ].map(([label, value, Icon]) => (
          <div className="mp-stat" key={label}>
            <div className="mp-stat-heading"><span>{label}</span><Icon size={19} /></div>
            <p className="mp-stat-value">{loading ? <Skeleton variant="title" width="55%" height={26} /> : value}</p>
          </div>
        ))}
      </div>

      {notice && <div className="mp-notice" role="status">{notice}</div>}

      {formOpen && (
        <form ref={formRef} tabIndex={-1} aria-labelledby="mp-title" className="mp-form" onSubmit={submitListing}>
          <div className="mp-form-header">
            <h2 id="mp-title">{isEditing ? "Edit Property" : "New Property Listing"}</h2>
            <button type="button" className="mp-button" aria-label="Close form"
              disabled={saving} onClick={closeForm}><X size={18} /></button>
          </div>
          <div className="mp-editor">
            <div>
              <div className="mp-fields">
                <label className="mp-label wide">Dorm / Property Name
                  <input className="mp-field" required maxLength={120}
                    placeholder="e.g. Greenview Dormitory" value={form.name}
                    onChange={(e) => updateField("name", e.target.value)} />
                </label>
                <label className="mp-label wide">Complete Address
                  <input className="mp-field" required maxLength={250}
                    placeholder="Street, barangay, city" value={form.address}
                    onChange={(e) => updateField("address", e.target.value)} />
                </label>
                <label className="mp-label">Monthly Rent (PHP)
                  <input className="mp-field" type="number" min="1" step="0.01" required
                    placeholder="3500" value={form.monthly_rent}
                    onChange={(e) => updateField("monthly_rent", e.target.value)} />
                </label>
                <label className="mp-label">Total Rooms
                  <input className="mp-field" type="number" min="1" step="1" required
                    placeholder="10" value={form.total_rooms}
                    onChange={(e) => updateField("total_rooms", e.target.value)} />
                </label>
                <label className="mp-label">Available Rooms
                  <input className="mp-field" type="number" min="0" step="1" required
                    placeholder="8" value={form.available_rooms}
                    onChange={(e) => updateField("available_rooms", e.target.value)} />
                </label>
                <label className="mp-label wide">Property Description
                  <textarea rows={5} className="mp-field" required maxLength={1500}
                    placeholder="Describe rooms, facilities, and property rules."
                    value={form.description}
                    onChange={(e) => updateField("description", e.target.value)} />
                  <small>{form.description.length} / 1500 characters</small>
                </label>
              </div>
              {isEditing ? (
                <div className="mp-notice">Existing photos will stay unchanged when you update the property details.</div>
              ) : (
                <div className="mp-photos">
                  <h3><Camera size={16} style={{ verticalAlign: "middle" }} /> Property Photos</h3>
                  <p>Choose 3 to 8 JPG, PNG, or WebP photos, up to 5 MB each.</p>
                  <label className="mp-upload"><ImagePlus size={17} /> Choose Photos
                    <input type="file" accept="image/jpeg,image/png,image/webp"
                      multiple disabled={saving} onChange={addPhotos} />
                  </label>
                  <span className="mp-photo-count">{photos.length} / {MAX_PHOTOS} selected</span>
                  <div className="mp-preview-list">
                    {previewUrls.map((url, index) => (
                      <div className="mp-preview" key={url}>
                        <img src={url} alt={`Property photo ${index + 1}`} />
                        <button type="button" disabled={saving}
                          aria-label={`Remove photo ${index + 1}`}
                          onClick={() => setPhotos((old) => old.filter((_, i) => i !== index))}>
                          <Trash2 size={13} />
                        </button>
                      </div>
                    ))}
                  </div>
                </div>
              )}
            </div>
            <aside className="mp-live">
              <h3>Listing preview</h3>
              <div className="mp-property">
                <ListingPreview property={{ ...editing, ...form }} upload={previewUrls[0]} />
              </div>
            </aside>
          </div>
          {formError && <div className="mp-notice error" role="alert">{formError}</div>}
          <div className="mp-form-actions">
            <button type="button" className="mp-button" disabled={saving} onClick={closeForm}>Cancel</button>
            <button type="submit" className="mp-button primary" disabled={saving || publishingId !== null}>
              {saving && <LoadingSpinner size="small" inheritColor decorative />}
              {saving ? "Saving…" : isEditing ? "Save Changes" : "Save Draft"}
            </button>
          </div>
        </form>
      )}

      <div className="mp-toolbar">
        <h2>Property listings <span aria-live="polite">{loading ? "…" : loadError ? "—" : filtered.length}</span></h2>
        <label className="mp-search"><Search size={16} />
          <input type="search" placeholder="Search by name or address"
            aria-label="Search properties" value={search}
            onChange={(e) => setSearch(e.target.value)} />
        </label>
        <select aria-label="Listing status" value={status} onChange={event => setStatus(event.target.value)}>
          <option value="all">All statuses</option>
          <option value="published">Published</option>
          <option value="draft">Draft</option>
          <option value="archived">Archived</option>
        </select>
      </div>

      {loading ? (
        <div role="status">
          <span className="dormora-ui-visually-hidden">Loading your properties…</span>
          <div className="mp-list" aria-hidden="true">
            {[1, 2, 3].map(id => <SkeletonPropertyCard key={id} />)}
          </div>
        </div>
      ) : loadError ? (
        <div className="mp-empty" role="status">
          <Building2 size={33} /><h3>Listings Not Available</h3><p>{loadError}</p>
          <button type="button" className="mp-button" style={{ marginTop: 16 }}
            onClick={() => loadProperties()}>Try Again</button>
        </div>
      ) : filtered.length === 0 ? (
        <div className="mp-empty"><Building2 size={33} />
          <h3>{properties.length ? "No Matching Properties" : "No Properties Yet"}</h3>
          <p>{properties.length ? "Try another name, address, or status." : "Click Add Property to create your first dorm listing."}</p>
          {properties.length > 0 && <button type="button" className="mp-button"
            onClick={() => { setSearch(""); setStatus("all"); }}>Clear filters</button>}
        </div>
      ) : (
        <div className="mp-list">
          {filtered.map((property) => {
            const isPublishing = publishingId === property.id;
            return (
              <article className="mp-property" key={property.id}>
                <ListingPreview property={property} />
                <div className="mp-card-buttons">
                  <button type="button" className="mp-button"
                    disabled={saving || publishingId !== null || property.status === "archived"}
                    onClick={() => startEdit(property)}>
                    <Pencil size={15} /> Edit
                  </button>
                  {property.status === "draft" && (
                    <button type="button" className="mp-button primary"
                      disabled={saving || publishingId !== null}
                      onClick={() => publishProperty(property)}>
                      {isPublishing ? <LoadingSpinner size="small" inheritColor decorative /> : <Send size={15} />} {isPublishing ? "Publishing…" : "Publish"}
                    </button>
                  )}
                </div>
              </article>
            );
          })}
        </div>
      )}
    </section>
  );
}
