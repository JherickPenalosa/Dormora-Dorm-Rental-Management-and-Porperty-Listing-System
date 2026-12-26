
import { useEffect, useState } from "react";
import { DORMORA_API_BASE_URL } from "../services/dormoraApi";
import { useConnectivity } from "./useConnectivity";

const CHECK_INTERVAL = 30000;
const TIMEOUT = 5000;

// Read-only API reachability check; never retries business operations.
export function useBackendAvailability() {
  const { isOnline } = useConnectivity();
  const [status, setStatus] = useState("checking");

  useEffect(() => {
    if (!isOnline) {
      setStatus("checking");
      return;
    }

    let active = true;
    let nextCheck;
    let timeout;
    let controller;
    let failures = 0;
    setStatus("checking");

    async function check() {
      controller = new AbortController();
      timeout = setTimeout(() => controller.abort(), TIMEOUT);

      try {
        const response = await fetch(`${DORMORA_API_BASE_URL}/api/health`, {
          method: "GET",
          credentials: "omit",
          cache: "no-store",
          headers: { Accept: "application/json" },
          signal: controller.signal,
        });

        if (!response.ok) throw new Error("Health request failed");

        const data = await response.json();

        if (data?.status !== "healthy" || data.service !== "Dormora API") {
          throw new Error("Unexpected health response");
        }

        if (active) {
          failures = 0;
          setStatus("available");
        }
      } catch {
        if (active) {
          failures += 1;

          if (failures >= 2) setStatus("unavailable");
        }
      } finally {
        clearTimeout(timeout);

        if (active) nextCheck = setTimeout(check, failures === 1 ? 3000 : CHECK_INTERVAL);
      }
    }

    void check();

    return () => {
      active = false;
      clearTimeout(nextCheck);
      clearTimeout(timeout);
      controller?.abort();
    };
  }, [isOnline]);

  const backendStatus = isOnline ? status : "offline";

  return {
    backendStatus,
    isBackendUnavailable: backendStatus === "unavailable"
  };
}

export default useBackendAvailability;
