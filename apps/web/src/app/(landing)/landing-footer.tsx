/* eslint-disable @next/next/no-html-link-for-pages */
import { LandingLogo } from "./landing-ui";

const EXPLORE = [
  { href: "/menu", en: "Our menu", ta: "மெனு" },
  { href: "/offers", en: "Offers", ta: "சலுகைகள்" },
  { href: "/visit", en: "Visit us", ta: "முகவரி" },
  { href: "/app", en: "Get the app", ta: "செயலி" },
];

export function LandingFooter() {
  return (
    <footer>
      <div className="wrap base">
        <LandingLogo />
        <div>
          {EXPLORE.map((item) => (
            <a key={item.href} href={item.href}>
              <span className="lang-en">{item.en}</span>
              <span className="lang-ta">{item.ta}</span>
            </a>
          ))}
          <a href="/account/card">
            <span className="lang-en">Privilege card</span>
            <span className="lang-ta">சலுகை அட்டை</span>
          </a>
        </div>
      </div>
      <div className="wrap credit">
        <span>© Mother India Food Shop</span>
        <span>
          <span className="lang-en">Preview · Illustrative food images</span>
          <span className="lang-ta">முன்னோட்டம் · மாதிரி உணவுப் படங்கள்</span>
        </span>
      </div>
    </footer>
  );
}
