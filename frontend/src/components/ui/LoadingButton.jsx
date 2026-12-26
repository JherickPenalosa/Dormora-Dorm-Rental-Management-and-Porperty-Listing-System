import { LoadingSpinner } from './LoadingSpinner';

/** Presentation only: the caller owns loading, validation and request safety. */
export function LoadingButton({
  loading = false,
  loadingLabel = 'Loading…',
  disabled = false,
  type = 'button',
  children,
  ...buttonProps
}) {
  return (
    <button
      {...buttonProps}
      type={type}
      disabled={disabled || loading}
      aria-busy={loading || buttonProps['aria-busy']}
    >
      {loading ? (
        <>
          <LoadingSpinner size="small" inheritColor decorative />{' '}
          {loadingLabel}
        </>
      ) : children}
    </button>
  );
}

export default LoadingButton;
