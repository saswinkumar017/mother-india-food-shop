"use client";

import { useCallback, useEffect, useState } from "react";
import { useSession } from "@/components/session-provider";

export function useAdminData<T>(path: string) {
  const { api } = useSession();
  const [data, setData] = useState<T | null>(null);
  const [state, setState] = useState<"loading" | "ready" | "error">("loading");

  const reload = useCallback(() => {
    let live = true;
    api(path)
      .then((response) => { if (!response.ok) throw new Error("load_failed"); return response.json() as Promise<T>; })
      .then((value) => { if (live) { setData(value); setState("ready"); } })
      .catch(() => { if (live) setState("error"); });
    return () => { live = false; };
  }, [api, path]);

  useEffect(() => reload(), [reload]);
  return { data, state, reload };
}
