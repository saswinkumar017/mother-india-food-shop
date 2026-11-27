"use client";

import { useState } from "react";

const presets = [
  { id: "default", label: "Default", primary: "#a5121f", accent: "#e6a41c", surface: "#fbf4e6", onSurface: "#fff8e7" },
  { id: "pongal", label: "Pongal", primary: "#1d5a3a", accent: "#f0c14b", surface: "#f7efd8", onSurface: "#fff8e7" },
  { id: "diwali", label: "Diwali", primary: "#6b0f2a", accent: "#ffb347", surface: "#1a1014", onSurface: "#fff4e0" },
];

export function ThemeSwitcher() {
  const [active, setActive] = useState("default");

  function apply(id: string) {
    const preset = presets.find((item) => item.id === id);
    if (!preset) return;
    setActive(id);
    const style = document.documentElement.style;
    style.setProperty("--campaign-primary", preset.primary);
    style.setProperty("--campaign-accent", preset.accent);
    style.setProperty("--campaign-surface", preset.surface);
    style.setProperty("--campaign-on-surface", preset.onSurface);
  }

  return (
    <div className="mt-9 flex flex-wrap items-center gap-2" aria-label="Campaign theme preview">
      <span className="eyebrow mr-2 opacity-60">Try a campaign</span>
      {presets.map((preset) => (
        <button
          key={preset.id}
          type="button"
          onClick={() => apply(preset.id)}
          aria-pressed={active === preset.id}
          className={`min-h-10 rounded-full border px-4 text-xs font-semibold transition ${active === preset.id ? "border-[var(--campaign-accent)] bg-[var(--campaign-accent)] text-ink" : "border-white/30 hover:bg-white/10"}`}
        >
          {preset.label}
        </button>
      ))}
    </div>
  );
}
