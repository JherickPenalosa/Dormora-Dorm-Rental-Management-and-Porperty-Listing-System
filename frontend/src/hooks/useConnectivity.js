
import { useEffect, useState } from "react";

function readOnlineStatus() {
  return typeof navigator === "undefined" ? true : navigator.onLine;
}

// Browser connectivity is a hint, not proof of API availability.
export function useConnectivity() {
  const [isOnline, setIsOnline] = useState(readOnlineStatus);

  useEffect(() => {
    if (typeof window === "undefined") return undefined;

    const syncStatus = () => setIsOnline(readOnlineStatus());

    window.addEventListener("online", syncStatus);
    window.addEventListener("offline", syncStatus);

    // Catch changes between the initial render and listener registration.
    syncStatus();

    return () => {
      window.removeEventListener("online", syncStatus);
      window.removeEventListener("offline", syncStatus);
    };
  }, []);

  return { isOnline, isOffline: !isOnline };
}

export default useConnectivity;
