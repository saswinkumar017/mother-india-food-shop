"use client";

import { useState } from "react";
import { useAdminData } from "@/components/admin/use-admin-data";
import type { AuditEntry } from "@/lib/types";

interface AuditData { entries: AuditEntry[] }

export function AuditPanel() {
  const [entity, setEntity] = useState("");
  const { data, state } = useAdminData<AuditData>(`/admin/audit${entity ? `?entity=${entity}` : ""}`);
  return (
    <div>
      <h2 className="font-display text-2xl">Audit log</h2>
      <p className="mt-2 text-sm text-muted">Read-only. Every admin mutation is recorded with an actor and a device.</p>
      <select value={entity} onChange={(e) => setEntity(e.target.value)} aria-label="Filter by entity" className="mt-5 min-h-11 rounded-xl border border-line bg-card px-3">
        <option value="">All entities</option>{["product", "offer", "campaign", "customer", "order", "ledger", "settings"].map((item) => <option key={item} value={item}>{item}</option>)}
      </select>
      {state === "loading" && <div className="mt-5 h-40 animate-pulse rounded-2xl bg-sand" />}
      {state === "ready" && (
        <div className="mt-5 overflow-hidden rounded-[1.5rem] border border-line bg-card">
          {data?.entries.length === 0 && <p className="p-6 text-sm text-muted">No audit entries yet.</p>}
          {data?.entries.map((entry) => (
            <div key={entry.id} className="flex flex-wrap gap-x-6 gap-y-1 border-b border-line p-4 text-sm last:border-0">
              <span className="font-mono text-xs text-muted">{new Date(entry.at).toLocaleString("en-IN")}</span>
              <span className="font-medium">{entry.action}</span>
              <span className="text-muted">{entry.summary}</span>
              <span className="ml-auto text-xs text-muted">{entry.actorName} · {entry.device}</span>
            </div>
          ))}
        </div>
      )}
    </div>
  );
}
