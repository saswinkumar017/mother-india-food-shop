"use client";

import { useEffect, useState } from "react";

export function ServiceWorkerRegistration() {
  const [update, setUpdate] = useState<ServiceWorker | null>(null);

  useEffect(() => {
    if (!("serviceWorker" in navigator) || process.env.NODE_ENV !== "production") return;
    navigator.serviceWorker.register("/sw.js").then((registration) => {
      registration.addEventListener("updatefound", () => {
        const worker = registration.installing;
        worker?.addEventListener("statechange", () => {
          if (worker.state === "installed" && navigator.serviceWorker.controller) setUpdate(worker);
        });
      });
    }).catch(() => undefined);
  }, []);

  if (!update) return null;
  return (
    <div role="status" className="fixed bottom-20 left-4 z-50 flex items-center gap-3 rounded-full border border-line bg-card px-5 py-3 text-sm shadow-warm">
      <span>New version available</span>
      <button type="button" onClick={() => { update.postMessage({ type: "SKIP_WAITING" }); window.location.reload(); }} className="font-semibold text-brand underline underline-offset-4">Update</button>
    </div>
  );
}
