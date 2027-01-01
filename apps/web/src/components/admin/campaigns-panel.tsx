"use client";

import { useState } from "react";
import { useSession } from "@/components/session-provider";
import { useAdminData } from "@/components/admin/use-admin-data";
import {
  blankCampaignForm,
  buildCampaignPayload,
  campaignDiscountLabel,
  formFromCampaign,
  formatShopSchedule,
  toShopInput,
  type CampaignFormState,
  type DiscountScope,
} from "@/lib/campaign-admin";
import type { Campaign, MenuPayload } from "@/lib/types";

interface CampaignsData { campaigns: Campaign[] }

const SCOPE_LABELS: Array<{ value: DiscountScope; label: string }> = [
  { value: "all", label: "Whole menu" },
  { value: "categories", label: "Selected categories" },
  { value: "products", label: "Selected products" },
];

async function errorMessage(response: Response): Promise<string> {
  try {
    const body = (await response.json()) as { message?: unknown };
    if (typeof body.message === "string" && body.message.trim()) return body.message;
  } catch {
    // Ignore malformed error bodies and fall through to the generic copy.
  }
  return "That change could not be saved. Try again.";
}

export function CampaignsPanel() {
  const { api } = useSession();
  const { data, state, reload } = useAdminData<CampaignsData>("/admin/campaigns");
  const catalog = useAdminData<MenuPayload>("/catalog");
  const [editingId, setEditingId] = useState<string | null>(null);
  const [form, setForm] = useState<CampaignFormState | null>(null);
  const [preview, setPreview] = useState(false);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);

  function patchForm(update: Partial<CampaignFormState>) {
    setForm((current) => (current ? { ...current, ...update } : current));
  }

  function edit(campaign: Campaign) {
    setEditingId(campaign.id);
    setForm(formFromCampaign(campaign));
    setPreview(false);
    setError(null);
    setNotice(null);
  }

  function create() {
    setEditingId(null);
    setForm(blankCampaignForm());
    setPreview(false);
    setError(null);
    setNotice(null);
  }

  /** Pre-fills the approved New Year 2027 skin, keeping the default layout and copy. */
  function newYearPreset() {
    setEditingId(null);
    setForm({
      ...blankCampaignForm(),
      name: "New Year 2027",
      slug: "new-year-2027",
      startsLocal: toShopInput("2026-12-31T00:00:00+05:30"),
      endsLocal: toShopInput("2027-01-02T23:59:00+05:30"),
      theme: {
        primary: "#7e1d2d",
        accent: "#d99a1e",
        surface: "#fbf3e3",
        onSurface: "#2a1a13",
      },
      hero: {
        title: "Vanakkam, Woraiyur!",
        subtitle: "New Year 2027, sweet beginnings at Woraiyur. Festive boxes and a little extra on every order.",
        imageUrl: "/images/banquet-clean.webp",
        ctaLabel: "Explore menu",
        ctaHref: "/menu",
      },
      discountPercent: "",
    });
    setPreview(false);
    setError(null);
    setNotice(null);
  }

  function closeForm() {
    setEditingId(null);
    setForm(null);
    setPreview(false);
    setError(null);
  }

  async function request(path: string, init?: RequestInit): Promise<Response> {
    const response = await api(path, init);
    if (!response.ok) throw new Error(await errorMessage(response));
    return response;
  }

  async function save(publishNow = false) {
    if (!form || busy) return;
    const result = buildCampaignPayload(form);
    if (!result.ok) {
      setError(result.error);
      return;
    }
    setBusy(true);
    setError(null);
    setNotice(null);
    try {
      if (editingId) {
        await request(`/admin/campaigns/${editingId}`, {
          method: "PATCH",
          body: JSON.stringify(result.payload),
        });
        setNotice("Campaign saved.");
      } else {
        await request("/admin/campaigns", {
          method: "POST",
          body: JSON.stringify({ ...result.payload, status: publishNow ? "published" : "draft" }),
        });
        setNotice(
          publishNow
            ? "Campaign created and published."
            : "Draft created. Publish it when it is ready.",
        );
      }
      closeForm();
      reload();
    } catch (caught) {
      setError(caught instanceof Error ? caught.message : "That change could not be saved. Try again.");
    } finally {
      setBusy(false);
    }
  }

  async function lifecycle(id: string, action: "publish" | "unpublish" | "reset") {
    if (busy) return;
    if (action === "reset" && !window.confirm("Reset this campaign? It becomes a draft and its discount is removed. If it is live, customers go back to the shop's normal look and prices.")) {
      return;
    }
    setBusy(true);
    setError(null);
    setNotice(null);
    try {
      await request(`/admin/campaigns/${id}/${action}`, { method: "POST", body: "{}" });
      setNotice(
        action === "publish"
          ? "Campaign published."
          : action === "unpublish"
            ? "Campaign unpublished."
            : "Campaign reset to draft with no discount.",
      );
      if (action === "reset" && editingId === id) closeForm();
      reload();
    } catch (caught) {
      setError(caught instanceof Error ? caught.message : "That change could not be saved. Try again.");
    } finally {
      setBusy(false);
    }
  }

  const percent = form ? Number(form.discountPercent) : 0;
  const validPercent = Number.isFinite(percent) && percent > 0;
  const previewCampaign = form
    ? {
        discountPercent: validPercent ? percent : 0,
        discountProductIds: form.discountScope === "products" ? form.discountProductIds : [],
        discountCategoryIds: form.discountScope === "categories" ? form.discountCategoryIds : [],
      }
    : null;
  let previewSectionCount = 0;
  try {
    const parsed: unknown = JSON.parse(form?.sectionsText.trim() || "[]");
    if (Array.isArray(parsed)) previewSectionCount = parsed.length;
  } catch {
    previewSectionCount = 0;
  }
  const categories = catalog.data?.categories ?? [];
  const products = catalog.data?.products ?? [];

  return (
    <div>
      <div className="flex flex-wrap items-center justify-between gap-4">
        <div>
          <h2 className="font-display text-2xl">Festival campaigns</h2>
          <p className="mt-2 text-sm text-muted">Draft, schedule, publish and reset. A live campaign adds a slim notice bar, subtle theme colours and celebratory cracker accents to the shop homepage without changing its layout, and can lower menu prices by a custom percentage. Schedule times use shop time (Asia/Kolkata).</p>
        </div>
        <div className="flex flex-wrap gap-2">
          <button type="button" onClick={newYearPreset} className="button-secondary !min-h-11 !px-4 !text-xs">New Year 2027 preset</button>
          <button type="button" onClick={create} className="button-primary !min-h-11 !px-4 !text-xs">New campaign</button>
        </div>
      </div>
      {error && <p role="alert" className="mt-4 rounded-xl border border-brand/30 bg-card px-4 py-3 text-sm text-brand">{error}</p>}
      {notice && <p role="status" className="mt-4 rounded-xl border border-line bg-card px-4 py-3 text-sm text-leaf">{notice}</p>}
      {state === "loading" && <div className="mt-6 h-40 animate-pulse rounded-2xl bg-sand" />}
      {state === "error" && (
        <div className="mt-6 flex flex-wrap items-center justify-between gap-4 rounded-[1.25rem] border border-line bg-card p-5">
          <p className="text-sm text-muted">Campaigns could not be loaded.</p>
          <button type="button" onClick={() => reload()} className="button-secondary !min-h-11 !px-4 !text-xs">Try again</button>
        </div>
      )}
      {state === "ready" && (
        <div className="mt-6 space-y-3">
          {(data?.campaigns.length ?? 0) === 0 && (
            <div className="rounded-[1.25rem] border border-dashed border-line bg-card p-8 text-center">
              <p className="font-display text-xl">No campaigns yet</p>
              <p className="mt-2 text-sm text-muted">Create a draft, check the preview, then publish when it is ready.</p>
            </div>
          )}
          {data?.campaigns.map((campaign) => (
            <div key={campaign.id} data-testid={`campaign-row-${campaign.id}`} className="flex flex-wrap items-center gap-3 rounded-[1.25rem] border border-line bg-card p-5">
              <div className="min-w-[220px] flex-1">
                <p className="font-display text-lg">{campaign.name}</p>
                <p className="text-xs text-muted">
                  <span className={campaign.status === "published" ? "font-semibold text-leaf" : "font-semibold"}>
                    {campaign.status === "published" ? "Live" : "Draft"}
                  </span>{" "}
                  - version {campaign.version} - {campaign.sections.length} sections
                </p>
                <p className="mt-1 text-xs text-muted">{formatShopSchedule(campaign)}</p>
                <p className="mt-1 text-xs font-semibold text-brand">{campaignDiscountLabel(campaign)}</p>
              </div>
              <button type="button" onClick={() => edit(campaign)} className="min-h-11 rounded-xl border border-line px-3 text-xs">Edit</button>
              <button
                type="button"
                onClick={() => {
                  setEditingId(campaign.id);
                  setForm(formFromCampaign(campaign));
                  setPreview(!(preview && editingId === campaign.id));
                }}
                className="min-h-11 rounded-xl border border-line px-3 text-xs"
              >
                Preview
              </button>
              {campaign.status === "published" ? (
                <button type="button" disabled={busy} onClick={() => lifecycle(campaign.id, "unpublish")} className="min-h-11 rounded-xl border border-brand/30 px-3 text-xs text-brand disabled:opacity-50">Unpublish</button>
              ) : (
                <button type="button" disabled={busy} onClick={() => lifecycle(campaign.id, "publish")} className="button-primary !min-h-11 !px-4 !text-xs disabled:opacity-50">Publish</button>
              )}
              {(campaign.status === "published" || campaign.discountPercent > 0) && (
                <button type="button" disabled={busy} onClick={() => lifecycle(campaign.id, "reset")} className="min-h-11 rounded-xl border border-brand/30 px-3 text-xs text-brand disabled:opacity-50">Reset</button>
              )}
            </div>
          ))}
        </div>
      )}

      {form && (
        <form
          noValidate
          className="mt-8 space-y-5 rounded-[1.5rem] border border-line bg-card p-6"
          onSubmit={(event) => {
            event.preventDefault();
            save(false);
          }}
        >
          <h3 className="font-display text-xl">{editingId ? `Edit ${form.name || "campaign"}` : "New campaign"}</h3>
          <div className="grid gap-4 sm:grid-cols-2">
            <label className="text-sm font-medium">
              Campaign name
              <input required value={form.name} onChange={(e) => patchForm({ name: e.target.value })} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3" />
            </label>
            <label className="text-sm font-medium">
              Slug
              <input value={form.slug} placeholder="auto from name" onChange={(e) => patchForm({ slug: e.target.value })} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3" />
            </label>
            <label className="text-sm font-medium">
              Starts at (shop time)
              <input type="datetime-local" required value={form.startsLocal} onChange={(e) => patchForm({ startsLocal: e.target.value })} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3" />
            </label>
            <label className="text-sm font-medium">
              Ends at (shop time)
              <input type="datetime-local" required value={form.endsLocal} onChange={(e) => patchForm({ endsLocal: e.target.value })} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3" />
            </label>
            <label className="text-sm font-medium">
              Headline
              <input required value={form.hero.title} onChange={(e) => patchForm({ hero: { ...form.hero, title: e.target.value } })} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3" />
            </label>
            <label className="text-sm font-medium">
              Description / subtitle
              <input value={form.hero.subtitle} onChange={(e) => patchForm({ hero: { ...form.hero, subtitle: e.target.value } })} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3" />
            </label>
            <label className="text-sm font-medium">
              Banner image URL
              <input value={form.hero.imageUrl} onChange={(e) => patchForm({ hero: { ...form.hero, imageUrl: e.target.value } })} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3" />
            </label>
            <label className="text-sm font-medium">
              Button label
              <input required value={form.hero.ctaLabel} onChange={(e) => patchForm({ hero: { ...form.hero, ctaLabel: e.target.value } })} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3" />
            </label>
            <label className="text-sm font-medium">
              Button link
              <input required value={form.hero.ctaHref} onChange={(e) => patchForm({ hero: { ...form.hero, ctaHref: e.target.value } })} className="mt-2 min-h-11 w-full rounded-xl border border-line bg-cream px-3" />
            </label>
            {(["primary", "accent", "surface", "onSurface"] as const).map((key) => (
              <label key={key} className="text-sm font-medium">
                Theme {key}
                <input type="color" value={form.theme[key]} onChange={(e) => patchForm({ theme: { ...form.theme, [key]: e.target.value } })} className="mt-2 h-11 w-full rounded-xl border border-line bg-cream" />
              </label>
            ))}
          </div>

          <fieldset className="rounded-2xl border border-line bg-cream/60 p-4">
            <legend className="px-1 text-sm font-semibold">Campaign discount</legend>
            <p className="text-xs text-muted">Lowers menu prices automatically while the campaign is live. Leave 0 for a theme-only campaign.</p>
            <div className="mt-3 grid gap-4 sm:grid-cols-2">
              <label className="text-sm font-medium">
                Percent off
                <input
                  type="number"
                  min={0}
                  max={100}
                  step={1}
                  value={form.discountPercent}
                  placeholder="0"
                  onChange={(e) => patchForm({ discountPercent: e.target.value })}
                  className="mt-2 min-h-11 w-full rounded-xl border border-line bg-card px-3"
                />
              </label>
              <label className="text-sm font-medium">
                Applies to
                <select
                  value={form.discountScope}
                  disabled={!validPercent}
                  onChange={(e) => patchForm({ discountScope: e.target.value as DiscountScope })}
                  className="mt-2 min-h-11 w-full rounded-xl border border-line bg-card px-3 disabled:opacity-60"
                >
                  {SCOPE_LABELS.map((option) => (
                    <option key={option.value} value={option.value}>{option.label}</option>
                  ))}
                </select>
              </label>
            </div>
            {validPercent && form.discountScope === "categories" && (
              <div className="mt-3">
                <p className="text-xs font-semibold">Choose categories</p>
                {catalog.state === "loading" && <p className="mt-2 text-xs text-muted">Loading categories...</p>}
                {catalog.state === "error" && (
                  <p className="mt-2 text-xs text-brand">
                    Categories could not be loaded. <button type="button" onClick={() => catalog.reload()} className="underline">Try again</button>
                  </p>
                )}
                <div className="mt-2 grid max-h-52 gap-2 overflow-auto rounded-xl border border-line bg-card p-3 sm:grid-cols-2">
                  {categories.map((category) => (
                    <label key={category.id} className="flex items-center gap-2 text-sm">
                      <input
                        type="checkbox"
                        checked={form.discountCategoryIds.includes(category.id)}
                        onChange={(e) => patchForm({
                          discountCategoryIds: e.target.checked
                            ? [...form.discountCategoryIds, category.id]
                            : form.discountCategoryIds.filter((id) => id !== category.id),
                        })}
                      />
                      {category.name}
                    </label>
                  ))}
                </div>
              </div>
            )}
            {validPercent && form.discountScope === "products" && (
              <div className="mt-3">
                <p className="text-xs font-semibold">Choose products</p>
                {catalog.state === "loading" && <p className="mt-2 text-xs text-muted">Loading products...</p>}
                {catalog.state === "error" && (
                  <p className="mt-2 text-xs text-brand">
                    Products could not be loaded. <button type="button" onClick={() => catalog.reload()} className="underline">Try again</button>
                  </p>
                )}
                <div className="mt-2 grid max-h-52 gap-2 overflow-auto rounded-xl border border-line bg-card p-3 sm:grid-cols-2">
                  {products.map((product) => (
                    <label key={product.id} className="flex items-center gap-2 text-sm">
                      <input
                        type="checkbox"
                        checked={form.discountProductIds.includes(product.id)}
                        onChange={(e) => patchForm({
                          discountProductIds: e.target.checked
                            ? [...form.discountProductIds, product.id]
                            : form.discountProductIds.filter((id) => id !== product.id),
                        })}
                      />
                      {product.name}
                    </label>
                  ))}
                </div>
              </div>
            )}
            <p className="mt-3 text-xs text-muted">Offers and campaign discounts never stack: customers pay the lower price. Orders use the server price.</p>
          </fieldset>

          <label className="block text-sm font-medium">
            Sections (JSON - fixed types only)
            <textarea value={form.sectionsText} onChange={(e) => patchForm({ sectionsText: e.target.value })} rows={12} className="mt-2 w-full rounded-xl border border-line bg-cream p-3 font-mono text-xs" />
          </label>

          <div className="flex flex-wrap gap-3">
            <button type="submit" disabled={busy} className="button-primary disabled:opacity-50">
              {editingId ? "Save changes" : "Save draft"}
            </button>
            {!editingId && (
              <button type="button" disabled={busy} onClick={() => save(true)} className="button-secondary disabled:opacity-50">Create &amp; publish</button>
            )}
            <button type="button" onClick={closeForm} className="button-secondary">Cancel</button>
          </div>
        </form>
      )}

      {preview && form && previewCampaign && (
        <div className="mt-8 rounded-[1.5rem] border border-line bg-sand p-6">
          <p className="eyebrow text-brand">Preview</p>
          <h3 className="font-display mt-3 text-3xl">{form.hero.title || form.name || "Campaign preview"}</h3>
          <p className="mt-2 text-sm text-muted">{form.hero.subtitle}</p>
          <p className="mt-4 text-sm">{previewSectionCount} sections will render on the published campaign for every visitor.</p>
          <p className="mt-1 text-sm font-semibold text-brand">{campaignDiscountLabel(previewCampaign)}</p>
        </div>
      )}
    </div>
  );
}
