import "../../styles/components/ui-states.css";

const variants = new Set(["text", "title", "button", "avatar", "image", "illustration"]);

// Decorative primitive: the surrounding loading region owns the announcement.
export default function Skeleton({ variant = "text", width, height, className = "" }) {
  const shape = variants.has(variant) ? variant : "text";
  return (
    <span
      aria-hidden="true"
      className={`dormora-ui-skeleton dormora-ui-skeleton--${shape} ${className}`.trim()}
      style={{ width, height }}
    />
  );
}

// Use once per loading region, not once per placeholder.
export function SkeletonRegion({ children, label = "Loading content…", className = "" }) {
  return (
    <div className={className}>
      <span role="status" className="dormora-ui-visually-hidden">{label}</span>
      <div aria-hidden="true">{children}</div>
    </div>
  );
}

export function SkeletonBanner({ actions = 2, illustration = true }) {
  return (
    <div className="dormora-ui-skeleton-banner" aria-hidden="true">
      <div className="dormora-ui-skeleton-stack">
        <Skeleton variant="title" />
        <Skeleton width="90%" />
        <Skeleton width="55%" />
        {actions > 0 && (
          <div className="dormora-ui-skeleton-row">
            {Array.from({ length: actions }, (_, index) => (
              <Skeleton key={index} variant="button" />
            ))}
          </div>
        )}
      </div>
      {illustration && <Skeleton variant="illustration" />}
    </div>
  );
}

export function SkeletonStatCard() {
  return (
    <div className="dormora-ui-skeleton-card" aria-hidden="true">
      <Skeleton width="75%" />
      <Skeleton variant="title" width="45%" />
    </div>
  );
}

export function SkeletonPropertyCard() {
  return (
    <div className="dormora-ui-skeleton-card" aria-hidden="true">
      <Skeleton variant="image" />
      <Skeleton variant="title" width="80%" height={22} />
      <Skeleton width="90%" />
      <Skeleton width="60%" />
      <Skeleton variant="button" />
    </div>
  );
}

export function SkeletonRecord({ avatar = false }) {
  return (
    <div className="dormora-ui-skeleton-row" aria-hidden="true">
      {avatar && <Skeleton variant="avatar" />}
      <div className="dormora-ui-skeleton-stack" style={{ flex: "1 1 0" }}>
        <Skeleton width="70%" />
        <Skeleton width="45%" />
      </div>
    </div>
  );
}
