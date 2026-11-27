"use client";

import { useEffect, useState } from "react";

interface BeforeInstallPromptEvent extends Event {
  prompt: () => Promise<void>;
  userChoice: Promise<{ outcome: "accepted" | "dismissed" }>;
}

export function InstallPrompt() {
  const [event, setEvent] = useState<BeforeInstallPromptEvent | null>(null);
  const [installed, setInstalled] = useState(false);

  useEffect(() => {
    const onPrompt = (candidate: Event) => { candidate.preventDefault(); setEvent(candidate as BeforeInstallPromptEvent); };
    const onInstalled = () => { setInstalled(true); setEvent(null); };
    window.addEventListener("beforeinstallprompt", onPrompt);
    window.addEventListener("appinstalled", onInstalled);
    return () => {
      window.removeEventListener("beforeinstallprompt", onPrompt);
      window.removeEventListener("appinstalled", onInstalled);
    };
  }, []);

  if (installed) return <p role="status" className="mt-6 text-sm text-leaf">App installed. Find it on your home screen.</p>;
  if (!event) return null;
  return (
    <button type="button" onClick={async () => { await event.prompt(); await event.userChoice; setEvent(null); }} className="button-primary mt-6">
      Install this app
    </button>
  );
}
