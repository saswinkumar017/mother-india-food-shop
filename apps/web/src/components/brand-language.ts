"use client";

import { useEffect, useState } from "react";

export type LandingLanguage = "en" | "ta";

const LANGUAGE_EVENT = "mi-language";

/** Reads the pre-paint language choice, then follows the header toggle. */
export function useLanguage(): LandingLanguage {
  const [lang, setLang] = useState<LandingLanguage>("en");

  useEffect(() => {
    const read = () => setLang(document.documentElement.lang === "ta" ? "ta" : "en");
    read();
    window.addEventListener(LANGUAGE_EVENT, read);
    return () => window.removeEventListener(LANGUAGE_EVENT, read);
  }, []);

  return lang;
}

export function announceLanguage(lang: LandingLanguage) {
  document.documentElement.lang = lang;
  window.dispatchEvent(new Event(LANGUAGE_EVENT));
}
