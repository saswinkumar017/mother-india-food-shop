"use client";

import { Fragment, useEffect, useState } from "react";
import { inWindow, type PromoRow } from "./landing-promos";

export function PromoWindow({ rows, count }: { rows: PromoRow[]; count: number | null }) {
  const [visible, setVisible] = useState(rows);

  useEffect(() => {
    let timer: ReturnType<typeof setTimeout> | undefined;

    const sync = () => {
      const now = Date.now();
      setVisible(rows.filter((row) => inWindow(row, now)));

      const changes = rows
        .flatMap((row) => [Date.parse(row.startsAt), Date.parse(row.endsAt)])
        .filter((ms) => Number.isFinite(ms) && ms > now);
      if (!changes.length) return;
      if (timer) clearTimeout(timer);
      timer = setTimeout(sync, Math.min(2147483647, Math.min(...changes) - now + 1));
    };

    sync();
    document.addEventListener("visibilitychange", sync);
    window.addEventListener("pageshow", sync);
    return () => {
      if (timer) clearTimeout(timer);
      document.removeEventListener("visibilitychange", sync);
      window.removeEventListener("pageshow", sync);
    };
  }, [rows]);

  return (
    <div>
      {visible.map((offer) => (
        <Fragment key={offer.id}>
          <h3>{offer.title}</h3>
          <p>{offer.description}</p>
        </Fragment>
      ))}
      {visible.length === 0 ? (
        <p>
          <span className="lang-en">No current public offers.</span>
          <span className="lang-ta">தற்போது பொதுச் சலுகைகள் இல்லை.</span>
        </p>
      ) : null}
      {count !== null ? (
        <p>
          {`${count} `}
          <span className="lang-en">offers for regulars</span>
          <span className="lang-ta">உறுப்பினர் சலுகைகள்</span>
        </p>
      ) : null}
    </div>
  );
}
