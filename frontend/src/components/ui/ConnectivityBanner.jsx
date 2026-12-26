import { useEffect, useState } from 'react';
import { ServerOff, Wifi, WifiOff } from 'lucide-react';
import { useConnectivity } from '../../hooks/useConnectivity';

import { useBackendAvailability } from '../../hooks/useBackendAvailability';

// Read-only connectivity feedback; never retries business operations.
export function ConnectivityBanner({ darkMode = false }) {
  const { isOffline } = useConnectivity();
  const { isBackendUnavailable } = useBackendAvailability();
  const [showRestored, setShowRestored] = useState(false);

  useEffect(() => {
    if (isOffline) {
      // Arm the restoration notice only after observing an offline state.
      setShowRestored(true);
      return undefined;
    }
    if (!showRestored) return undefined;
    const timer = window.setTimeout(() => setShowRestored(false), 5000);
    return () => window.clearTimeout(timer);
  }, [isOffline, showRestored]);

  const variant = isOffline ? 'offline' : isBackendUnavailable ? 'server' : showRestored ? 'restored' : null;
  const Icon = variant === 'offline' ? WifiOff : variant === 'server' ? ServerOff : Wifi;
  const title = variant === 'offline' ? 'No internet connection' : variant === 'server' ? 'Unable to reach Dormora' : 'Network connection restored';
  const description = variant === 'offline'
    ? 'Some features may be unavailable. Check your connection before trying again.'
    : variant === 'server'
      ? 'The Dormora service cannot currently be reached. Please try again later.'
      : 'You can retry loading records. Service availability may still vary.';

  return (
    <div
      className={`dormora-connectivity${darkMode ? ' dormora-connectivity--dark' : ''}`}
      role="status"
      aria-live="polite"
      aria-atomic="true"
    >
      {variant && (
        <div className={`dormora-connectivity__banner dormora-connectivity__banner--${variant === 'server' ? 'offline' : variant}`}>
          <Icon className="dormora-connectivity__icon" size={20} aria-hidden="true" />
          <div className="dormora-connectivity__copy">
            <strong>{title}</strong>
            <span>{description}</span>
          </div>
        </div>
      )}
    </div>
  );
}

export default ConnectivityBanner;
