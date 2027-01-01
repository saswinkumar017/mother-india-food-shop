import type { Metadata, Viewport } from "next";
import "./landing.css";
import { BrandHeader } from "@/components/brand-header";
import { SessionProvider } from "@/components/session-provider";
import { landingCampaignView } from "@/lib/campaign-landing";
import { getCampaignContent } from "@/lib/public-content";
import { getSiteUrl } from "@/lib/site-url";
import { LandingFooter } from "./landing-footer";
import { LandingSprite } from "./landing-sprite";

const siteUrl = getSiteUrl();
const socialImage = siteUrl ? new URL("/images/banquet-clean.webp", siteUrl).toString() : undefined;

export const metadata: Metadata = {
  metadataBase: siteUrl,
  title: "Mother India Food Shop · Woraiyur, Trichy",
  description:
    "Traditional sweets, crunchy savouries and chilled rose milk from our shop in Nawab Garden, Trichy.",
  applicationName: "Mother India Food Shop",
  manifest: "/manifest.webmanifest",
  icons: { icon: "/images/logo.png", apple: "/images/logo.png" },
  openGraph: {
    title: "Mother India Food Shop · Woraiyur, Trichy",
    description:
      "Traditional sweets, crunchy savouries and chilled rose milk from our shop in Nawab Garden, Trichy.",
    type: "website",
    ...(socialImage ? { images: [socialImage] } : {}),
  },
};

export const viewport: Viewport = {
  themeColor: "#fbf4e6",
  width: "device-width",
  initialScale: 1,
  viewportFit: "cover",
};

const LANGUAGE_SCRIPT = `try{if(localStorage.getItem("mi-language")==="ta"){document.documentElement.lang="ta"}}catch(e){}`;

// This root layout deliberately stays separate from (site): the landing owns
// the reference fonts, CSS and sprite. Moving between `/` and a (site) route
// therefore performs a full document reload and remounts SessionProvider. The
// isolation is worth the reload until the two layouts can be merged safely.
export default async function LandingLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  const campaign = landingCampaignView(await getCampaignContent());
  const themeStyle = campaign
    ? ({
        "--campaign-primary": campaign.theme.primary,
        "--campaign-accent": campaign.theme.accent,
        "--campaign-surface": campaign.theme.surface,
        "--campaign-on-surface": campaign.theme.onSurface,
      } as React.CSSProperties)
    : undefined;

  return (
    <html
      lang="en"
      suppressHydrationWarning
      data-campaign={campaign ? "active" : undefined}
      data-celebration={campaign?.celebration}
      style={themeStyle}
    >
      <body>
        <script dangerouslySetInnerHTML={{ __html: LANGUAGE_SCRIPT }} />
        <LandingSprite />
        <a className="skip" href="#main">
          <span className="lang-en">Skip to content</span>
          <span className="lang-ta">உள்ளடக்கத்திற்குச் செல்க</span>
        </a>
        <SessionProvider>
          {campaign && (
            <div className="campaign-bar" role="region" aria-label={campaign.badge}>
              <div className="wrap">
                <p>
                  <strong>{campaign.badge}</strong>
                  {" - "}
                  <span className="lang-en">{campaign.barText}</span>
                  <span className="lang-ta">{campaign.barText}</span>
                </p>
                <a className="campaign-bar-link" href={campaign.barCtaHref}>
                  <span className="lang-en">{campaign.barCtaLabel}</span>
                  <span className="lang-ta">மெனு பார்க்க</span>
                </a>
              </div>
            </div>
          )}
          <BrandHeader variant="landing" />
          <main id="main" tabIndex={-1}>
            {children}
          </main>
          <LandingFooter />
        </SessionProvider>
      </body>
    </html>
  );
}
