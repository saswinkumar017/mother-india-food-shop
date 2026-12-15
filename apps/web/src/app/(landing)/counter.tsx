"use client";
/* eslint-disable @next/next/no-img-element */
/* eslint-disable @next/next/no-html-link-for-pages */

import { useState } from "react";
import type { LandingGroup } from "./landing-data";
import { rupees } from "./landing-format";
import { useLanguage } from "./landing-language";
import { Icon, Source } from "./landing-ui";

export function Counter({ groups, itemCount }: { groups: LandingGroup[]; itemCount: number }) {
  const [chosen, setChosen] = useState(0);
  const ta = useLanguage() === "ta";
  const tr = (en: string, tamil: string) => (ta ? tamil : en);
  const group = groups[chosen];
  const lead = group.lead;

  function choose(next: number) {
    setChosen((next + groups.length) % groups.length);
  }

  return (
    <section className="counter" id="counter" aria-labelledby="counter-title">
      <div className="wrap hero-inner">
        <div className="index">
          <h2 id="counter-title">
            <span className="lang-en">From the counter</span>
            <span className="lang-ta">நம் கடையில்</span>
            <svg aria-hidden="true">
              <use href="#rays" />
            </svg>
          </h2>
          <Source />
          <div className="rate-index" role="group" aria-label={tr("Preview a category", "வகையைத் தேர்வு செய்யுங்கள்")}>
            {groups.map((item, index) => (
              <button
                key={item.id}
                type="button"
                data-group={index}
                aria-pressed={index === chosen}
                aria-controls="focus-photo"
                onPointerEnter={(event) => {
                  if (event.pointerType === "mouse" && !event.buttons) choose(index);
                }}
                onFocus={() => choose(index)}
                onClick={() => choose(index)}
                onKeyDown={(event) => {
                  if (event.key !== "ArrowDown" && event.key !== "ArrowUp") return;
                  event.preventDefault();
                  const next = (index + (event.key === "ArrowDown" ? 1 : -1) + groups.length) % groups.length;
                  document.querySelectorAll<HTMLButtonElement>(".rate-index [data-group]")[next]?.focus();
                }}
              >
                <span className="sketch">
                  <Icon name={item.icon} />
                </span>
                <span className="cat-label">
                  <strong>
                    <span className="lang-en">{item.en}</span>
                    <span className="lang-ta">{item.ta}</span>
                  </strong>
                  <span>
                    <span className="alt-ta" lang="ta">
                      {item.ta}
                    </span>
                    <span className="alt-en" lang="en">
                      {item.en}
                    </span>{" "}
                    <i>·</i> {item.items.length}{" "}
                    <span className="lang-en">items</span>
                    <span className="lang-ta">வகைகள்</span>
                  </span>
                </span>
                <span className="amount">
                  <small>
                    <span className="lang-en">From</span>
                    <span className="lang-ta">முதல்</span>
                  </small>
                  {rupees(item.minPricePaise)}
                </span>
                <Icon name="next" />
              </button>
            ))}
          </div>
          <div className="hero-actions">
            <a className="action solid" href="/menu">
              <Icon name="book" />
              <span className="lang-en">View all {itemCount} items</span>
              <span className="lang-ta">{itemCount} வகைகளையும் பார்க்க</span>
            </a>
          </div>
        </div>
        <div className="feature">
          <div id="focus-photo" aria-live="polite" aria-atomic="true">
            <a
              className="feature-link"
              href={lead.href}
              aria-label={`${ta ? lead.nameTa : lead.name} · ${rupees(lead.pricePaise)} / ${lead.unit}`}
            >
              <img
                className="feature-photo"
                alt=""
                loading="eager"
                fetchPriority="low"
                src={group.photo}
                {...(group.compact
                  ? {
                      srcSet: `${group.compact} 790w, ${group.photo} 1402w`,
                      sizes: "(max-width:730px) 100vw, 50vw",
                    }
                  : {})}
              />
              <div className="caption">
                <span className="caption-ta alt-ta" lang="ta">
                  {lead.nameTa}
                </span>
                <span className="caption-ta alt-en" lang="en">
                  {lead.name}
                </span>
                <strong>
                  <span className="lang-en">{lead.name}</span>
                  <span className="lang-ta">{lead.nameTa}</span>
                </strong>
                <span className="price">
                  {rupees(lead.pricePaise)} <i>/</i> {lead.unit}
                </span>
              </div>
            </a>
          </div>
          <div className="photo-controls">
            <button type="button" data-step="-1" aria-label={tr("Previous category", "முந்தைய வகை")} onClick={() => choose(chosen - 1)}>
              <Icon name="prev" />
            </button>
            <button type="button" data-step="1" aria-label={tr("Next category", "அடுத்த வகை")} onClick={() => choose(chosen + 1)}>
              <Icon name="next" />
            </button>
          </div>
        </div>
      </div>
    </section>
  );
}
