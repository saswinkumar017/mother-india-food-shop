"use client";

import { useState } from "react";
import { useSession } from "@/components/session-provider";
import { useAdminData } from "@/components/admin/use-admin-data";
import type { Campaign } from "@/lib/types";

interface CampaignsData { campaigns: Campaign[] }

export function CampaignsPanel() {
  const { api } = useSession();
  const { data, state, reload } = useAdminData<CampaignsData>("/admin/campaigns");
  const [selected, setSelected] = useState<Campaign | null>(null);
  const [sections, setSections] = useState("");
  const [preview, setPreview] = useState<"guest" | "regular" | null>(null);

  function edit(campaign: Campaign) {
    setSelected(campaign);
    setSections(JSON.stringify(campaign.sections, null, 2));
  }

  async function save() {
    if (!selected) return;
    let parsed: Campaign["sections"] = selected.sections;
    try { parsed = JSON.parse(sections) as Campaign["sections"]; } catch { return; }
    await api(`/admin/campaigns/${selected.id}`, { method: "PATCH", body: JSON.stringify({ ...selected, sections: parsed }) });
    reload();
  }

  async function publish(id: string, action: "publish" | "unpublish") {
    await api(`/admin/campaigns/${id}/${action}`, { method: "POST" });
    reload();
  }

  return (
    <div>
      <h2 className="font-display text-2xl">Festival campaigns</h2>
      <p className="mt-2 text-sm text-muted">Draft → preview as guest/regular → publish. Unpublish reverts every client to the default theme.</p>
      {state === "loading" && <div className="mt-6 h-40 animate-pulse rounded-2xl bg-sand" />}
      {state === "ready" && (
        <div className="mt-6 space-y-3">
          {data?.campaigns.map((campaign) => (
            <div key={campaign.id} className="flex flex-wrap items-center gap-4 rounded-[1.25rem] border border-line bg-card p-5">
              <div className="flex-1"><p className="font-display text-lg">{campaign.name}</p><p className="text-xs text-muted">{campaign.status} · version {campaign.version} · {campaign.sections.length} sections</p></div>
              <button type="button" onClick={() => edit(campaign)} className="min-h-11 rounded-xl border border-line px-3 text-xs">Edit</button>
              <button type="button" onClick={() => { setSelected(campaign); setSections(JSON.stringify(campaign.sections, null, 2)); setPreview(preview === "guest" ? null : "guest"); }} className="min-h-11 rounded-xl border border-line px-3 text-xs">Preview guest</button>
              <button type="button" onClick={() => { setSelected(campaign); setSections(JSON.stringify(campaign.sections, null, 2)); setPreview(preview === "regular" ? null : "regular"); }} className="min-h-11 rounded-xl border border-line px-3 text-xs">Preview regular</button>
              {campaign.status === "published"
                ? <button type="button" onClick={() => publish(campaign.id, "unpublish")} className="min-h-11 rounded-xl border border-brand/30 px-3 text-xs text-brand">Unpublish</button>
                : <button type="button" onClick={() => publish(campaign.id, "publish")} className="button-primary !min-h-11 !px-4 !text-xs">Publish</button>}
            </div>
          ))}
        </div>
      )}

      {selected && (
        <form className="mt-8 space-y-4 rounded-[1.5rem] border border-line bg-card p-6" onSubmit={(event) => { event.preventDefault(); save(); }}>
          <h3 className="font-display text-xl">Edit {selected.name}</h3>
          <div className="grid gap-4 sm:grid-cols-2">
            <label className="text-sm font-medium">Headline<input value={selected.hero.title} onChange={(e) => setSelected({ ...selected, hero: { ...selected.hero, title: e.target.value } })} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3" /></label>
            <label className="text-sm font-medium">Subtitle<input value={selected.hero.subtitle} onChange={(e) => setSelected({ ...selected, hero: { ...selected.hero, subtitle: e.target.value } })} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3" /></label>
            {(["primary", "accent", "surface", "onSurface"] as const).map((key) => (
              <label key={key} className="text-sm font-medium">{key}<input type="color" value={selected.theme[key]} onChange={(e) => setSelected({ ...selected, theme: { ...selected.theme, [key]: e.target.value } })} className="mt-2 h-11 w-full rounded-xl border border-line bg-cream" /></label>
            ))}
          </div>
          <label className="block text-sm font-medium">Sections (JSON — fixed types only)<textarea value={sections} onChange={(e) => setSections(e.target.value)} rows={12} className="mt-2 w-full rounded-xl border border-line bg-cream p-3 font-mono text-xs" /></label>
          <button type="submit" className="button-primary">Save campaign</button>
        </form>
      )}

      {preview && selected && (
        <div className="mt-8 rounded-[1.5rem] border border-line bg-sand p-6">
          <p className="eyebrow text-brand">Preview as {preview}</p>
          <h3 className="font-display mt-3 text-3xl">{selected.hero.title}</h3>
          <p className="mt-2 text-sm text-muted">{selected.hero.subtitle}</p>
          <p className="mt-4 text-sm">{preview === "regular" ? `${selected.sections.length} sections including ${selected.sections.filter((section) => section.type === "regularOffers").length} member-offer block(s).` : "Public sections only. Member-offer blocks are hidden."}</p>
        </div>
      )}
    </div>
  );
}
