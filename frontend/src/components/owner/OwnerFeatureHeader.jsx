/**
 * Dormora — shared owner feature header (presentation only).
 * Place in frontend/src/components/owner/OwnerFeatureHeader.jsx.
 * Styling is supplied separately by owner-feature-header.css.
 * Callers retain ownership of action handlers and disabled states.
 */
export default function OwnerFeatureHeader({
  title,
  description,
  illustration,
  actions,
}) {
  return (
    <header className="owner-feature-header">
      <div className="owner-feature-header__content">
        <h1 className="owner-feature-header__title">{title}</h1>
        {description && (
          <p className="owner-feature-header__description">{description}</p>
        )}
        {actions && (
          <div className="owner-feature-header__actions">{actions}</div>
        )}
      </div>
      {illustration && (
        <div className="owner-feature-header__illustration" aria-hidden="true">
          {illustration}
        </div>
      )}
    </header>
  );
}
