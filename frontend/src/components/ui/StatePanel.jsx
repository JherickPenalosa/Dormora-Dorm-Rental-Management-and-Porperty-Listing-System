import { Inbox, SearchX, AlertCircle, WifiOff, ServerOff } from 'lucide-react';
import LoadingButton from './LoadingButton';
import '../../styles/components/ui-states.css';

const states = {
  empty: { icon: Inbox, title: 'No records yet', description: 'Records will appear here when available.' },
  search: { icon: SearchX, title: 'No results found', description: 'Try adjusting your search or filters.' },
  error: { icon: AlertCircle, title: 'Unable to load content', description: 'Something went wrong. Please try again.' },
  offline: { icon: WifiOff, title: 'No internet connection', description: 'Check your network connection and try again.' },
  server: { icon: ServerOff, title: 'Service unavailable', description: 'Dormora could not be reached. Please try again later.' },
};

/** Presentation only. Retry must be an explicitly supplied, safe callback. */
export function StatePanel({
  variant = 'empty', title, description, onRetry, retrying = false,
  retryDisabled = false, retryLabel = 'Try again', className = '',
}) {
  const state = Object.hasOwn(states, variant) ? states[variant] : states.error;
  const Icon = state.icon;
  return (
    <section className={`dormora-ui-loading-panel ${className}`.trim()}>
      <Icon size={36} strokeWidth={1.6} aria-hidden="true" style={{ color: 'var(--muted, #657670)' }} />
      <div role="status">
        <h3 style={{ margin: '0 0 8px', fontSize: '18px', fontWeight: 700 }}>{title ?? state.title}</h3>
        <p className="dormora-ui-loading-label">{description ?? state.description}</p>
      </div>
      {typeof onRetry === 'function' && (
        <LoadingButton type="button" onClick={onRetry} loading={retrying}
          disabled={retryDisabled} loadingLabel="Retrying…"
          style={{ minHeight: 44, padding: '8px 18px', borderRadius: 10, border: '1px solid var(--border, #e1ebe6)', background: 'var(--card, #fff)', color: 'var(--text, #172b29)', font: 'inherit', cursor: retrying || retryDisabled ? 'not-allowed' : 'pointer' }}>
          {retryLabel}
        </LoadingButton>
      )}
    </section>
  );
}

export default StatePanel;
