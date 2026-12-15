/* eslint-disable @next/next/no-img-element */
/* eslint-disable @next/next/no-html-link-for-pages */
import type { ReactNode } from "react";

import { BrandIcon as Icon } from "@/components/brand-icon";

export { Icon };

export function Bi({ en, ta, className }: { en: ReactNode; ta: ReactNode; className?: string }) {
  return (
    <>
      <span className={className ? `lang-en ${className}` : "lang-en"} lang="en">
        {en}
      </span>
      <span className={className ? `lang-ta ${className}` : "lang-ta"} lang="ta">
        {ta}
      </span>
    </>
  );
}

export function LandingLogo() {
  return (
    <a className="logo" href="/" aria-label="Mother India Food Shop">
      <img width="55" height="55" alt="" src="/images/logo.png" />
      <span>
        Mother India
        <small>FOOD SHOP</small>
      </span>
    </a>
  );
}

export const SHOP_SOURCE =
  "https://www.swiggy.com/city/trichy/mother-india-food-shop-thillai-nagar-rest1495226?query=Healthy+Food&source=collection&subSource=seo_dish_city";

export function Source({ className = "source" }: { className?: string }) {
  return (
    <a className={className} href={SHOP_SOURCE} rel="noopener" target="_blank">
      <span className="lang-en">
        <u>Swiggy prices</u> · In-store rates may differ.
      </span>
      <span className="lang-ta">
        <u>ஸ்விக்கி விலை</u> · கடை விலை மாறலாம்.
      </span>
    </a>
  );
}

export function SectionHead({
  en,
  ta,
  titleEn,
  titleTa,
}: {
  en: string;
  ta: string;
  titleEn: ReactNode;
  titleTa: ReactNode;
}) {
  return (
    <>
      <div className="kicker">
        <Icon name="flower" /> <span className="lang-en">{en}</span>
        <span className="lang-ta">{ta}</span>
      </div>
      <h2>
        <span className="lang-en">{titleEn}</span>
        <span className="lang-ta">{titleTa}</span>
      </h2>
    </>
  );
}
