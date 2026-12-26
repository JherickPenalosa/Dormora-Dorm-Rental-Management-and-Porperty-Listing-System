import '../../styles/components/ui-states.css';

/** Visual loading indicator; the caller owns the request lifecycle. */
export function LoadingSpinner({
  size = 'medium',
  label = 'Loading…',
  inheritColor = false,
  decorative = false,
  className = '',
}) {
  const classes = [
    'dormora-ui-spinner',
    size === 'small' && 'dormora-ui-spinner--small',
    size === 'large' && 'dormora-ui-spinner--large',
    inheritColor && 'dormora-ui-spinner--inherit',
    className,
  ].filter(Boolean).join(' ');

  const indicator = <span className={classes} aria-hidden="true" />;

  if (decorative) return indicator;

  return (
    <span role="status">
      {indicator}
      <span className="dormora-ui-visually-hidden">{label}</span>
    </span>
  );
}

/** Standalone feedback for a region that is waiting for data. */
export function LoadingPanel({
  label = 'Loading your records…',
  className = '',
}) {
  return (
    <div
      className={['dormora-ui-loading-panel', className].filter(Boolean).join(' ')}
      role="status"
    >
      <LoadingSpinner size="large" decorative />
      <p className="dormora-ui-loading-label">{label}</p>
    </div>
  );
}

export default LoadingSpinner;
