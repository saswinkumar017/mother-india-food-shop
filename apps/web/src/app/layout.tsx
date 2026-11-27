import type { Metadata, Viewport } from "next";
import { DM_Mono, DM_Sans, Fraunces, Noto_Sans_Tamil } from "next/font/google";
import { SiteHeader } from "@/components/site-header";
import { SiteFooter } from "@/components/site-footer";
import { ScrollProgress } from "@/components/scroll-progress";
import { ServiceWorkerRegistration } from "@/components/service-worker-registration";
import { FloatingOrder } from "@/components/floating-order";
import { SessionProvider } from "@/components/session-provider";
import { OfflineBanner } from "@/components/offline-banner";
import { getCampaign } from "@/lib/store";
import "./globals.css";

const editorial = Fraunces({
  variable: "--font-display", subsets: ["latin"], display: "swap",
  style: ["normal", "italic"], axes: ["opsz", "SOFT", "WONK"],
});
const copy = DM_Sans({ variable: "--font-body-copy", subsets: ["latin"], display: "swap", weight: ["400", "500", "700"] });
const mono = DM_Mono({ variable: "--font-mono", subsets: ["latin"], display: "swap", weight: ["400", "500"] });
const tamil = Noto_Sans_Tamil({ variable: "--font-tamil", subsets: ["tamil"], display: "swap", weight: ["400", "500", "700"] });

export const metadata: Metadata = {
  metadataBase: new URL(process.env.NEXT_PUBLIC_SITE_URL ?? "http://localhost:3000"),
  title: { default: "Mother India Food Shop", template: "%s · Mother India Food Shop" },
  description: "Fresh halwa, mysore pak, murukku and bakery sweets. A privilege card for our regulars.",
  applicationName: "Mother India Food Shop",
  manifest: "/manifest.webmanifest",
  icons: { icon: "/images/logo.png", apple: "/images/logo.png" },
  openGraph: {
    title: "Mother India Food Shop",
    description: "Made fresh at the counter. Preorder, collect, and settle monthly with your privilege card.",
    type: "website",
    images: ["/images/hero-festive-sweets.jpg"],
  },
};

export const viewport: Viewport = {
  themeColor: "#fbf4e6",
  width: "device-width",
  initialScale: 1,
};

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  const campaign = getCampaign().payload;
  const theme = campaign?.theme;
  const themeStyle = theme ? {
    "--campaign-primary": theme.primary,
    "--campaign-accent": theme.accent,
    "--campaign-surface": theme.surface,
    "--campaign-on-surface": theme.onSurface,
  } as React.CSSProperties : undefined;

  return (
    <html lang="en" className={`${editorial.variable} ${copy.variable} ${tamil.variable} ${mono.variable}`} style={themeStyle}>
      <body className="min-h-screen bg-cream text-ink">
        <ScrollProgress />
        <OfflineBanner />
        <a href="#main" className="skip-link">Skip to content</a>
        <SessionProvider>
          <SiteHeader />
          <main id="main">{children}</main>
          <SiteFooter />
          <FloatingOrder />
        </SessionProvider>
        <ServiceWorkerRegistration />
      </body>
    </html>
  );
}
