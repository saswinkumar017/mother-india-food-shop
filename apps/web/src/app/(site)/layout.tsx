import type { Metadata, Viewport } from "next";
import { Baloo_Thambi_2, DM_Mono, DM_Sans, Fraunces, Noto_Sans_Tamil } from "next/font/google";
import { BrandHeader } from "@/components/brand-header";
import { BrandSprite } from "@/components/brand-sprite";
import { SiteFooter } from "@/components/site-footer";
import { ScrollProgress } from "@/components/scroll-progress";
import { ServiceWorkerRegistration } from "@/components/service-worker-registration";
import { FloatingOrder } from "@/components/floating-order";
import { SessionProvider } from "@/components/session-provider";
import { OfflineBanner } from "@/components/offline-banner";
import { getCampaignContent, getShopContent } from "@/lib/public-content";
import { getSiteUrl } from "@/lib/site-url";
import "../globals.css";
import "@/components/site-chrome.css";

const editorial = Fraunces({
  variable: "--font-display", subsets: ["latin"], display: "swap",
  style: ["normal", "italic"], axes: ["opsz", "SOFT", "WONK"],
});
const copy = DM_Sans({ variable: "--font-body-copy", subsets: ["latin"], display: "swap", weight: ["400", "500", "700"] });
const mono = DM_Mono({ variable: "--font-mono", subsets: ["latin"], display: "swap", weight: ["400", "500"] });
const tamil = Noto_Sans_Tamil({ variable: "--font-tamil", subsets: ["tamil"], display: "swap", weight: ["400", "500", "700"] });
// Landing display face: a rounded Tamil+Latin signboard voice (sweet-tin
// lettering), loaded site-wide only for the shared header/footer wordmarks.
const baloo = Baloo_Thambi_2({ variable: "--font-baloo", subsets: ["tamil", "latin"], display: "swap", weight: ["500", "600", "700", "800"] });

const siteUrl = getSiteUrl();
const socialImage = siteUrl ? new URL("/images/hero-festive-sweets.jpg", siteUrl).toString() : undefined;

export const metadata: Metadata = {
  metadataBase: siteUrl,
  title: { default: "Mother India Food Shop", template: "%s · Mother India Food Shop" },
  description: "Fresh halwa, mysore pak, murukku and bakery sweets. Preorder for pickup at the counter.",
  applicationName: "Mother India Food Shop",
  manifest: "/manifest.webmanifest",
  icons: { icon: "/images/logo.png", apple: "/images/logo.png" },
  openGraph: {
    title: "Mother India Food Shop",
    description: "Made fresh at the counter. Preorder for pickup at the counter in Woraiyur, Tiruchirappalli.",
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

export default async function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  const [campaign, shop] = await Promise.all([getCampaignContent(), getShopContent()]);
  const theme = campaign?.theme;
  const themeStyle = theme ? {
    "--campaign-primary": theme.primary,
    "--campaign-accent": theme.accent,
    "--campaign-surface": theme.surface,
    "--campaign-on-surface": theme.onSurface,
  } as React.CSSProperties : undefined;

  // Kept separate from (landing): crossing to `/` performs a full reload. That
  // is the cost of keeping the reference landing chrome out of shop/admin pages.
  return (
    <html lang="en" className={`${editorial.variable} ${copy.variable} ${tamil.variable} ${mono.variable} ${baloo.variable}`} style={themeStyle}>
      <body className="min-h-dvh bg-cream text-ink">
        <BrandSprite />
        <ScrollProgress />
        <OfflineBanner />
        <a href="#main" className="skip-link">Skip to content</a>
        <SessionProvider>
          <BrandHeader variant="site" />
          <main id="main">{children}</main>
          <SiteFooter />
          <FloatingOrder whatsappNumber={shop.whatsappNumber} />
        </SessionProvider>
        <ServiceWorkerRegistration />
      </body>
    </html>
  );
}
