import { Hero } from "@/components/home/hero";
import { FreshTicker } from "@/components/fresh-ticker";
import { CounterBento } from "@/components/home/counter-bento";
import { CounterStory } from "@/components/home/counter-story";
import { SweetExplorer } from "@/components/home/sweet-explorer";
import { LedgerTicker } from "@/components/home/ledger-ticker";
import { PrivilegeBand } from "@/components/home/privilege-band";
import { FestivalBand } from "@/components/home/festival-band";
import { OffersStrip } from "@/components/home/offers-strip";
import { VisitBand } from "@/components/home/visit-band";
import { WaveDivider } from "@/components/wave-divider";
import { getCampaign, getShop } from "@/lib/store";

export default function HomePage() {
  const campaign = getCampaign().payload;
  const shop = getShop().payload;

  const structuredData = {
    "@context": "https://schema.org",
    "@type": "Bakery",
    name: shop.name,
    telephone: shop.phone,
    address: shop.address,
    openingHours: "Mo-Su 08:00-21:00",
    servesCuisine: "Indian sweets and bakery",
    image: "/images/hero-festive-sweets.jpg",
  };

  return (
    <>
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(structuredData) }} />
      <Hero headline="Fresh from the counter," subtitle={campaign?.hero.subtitle ?? "Halwa, mysore pak and murukku — made fresh at our counter, every single morning."} />
      <FreshTicker />
      <CounterBento />
      <WaveDivider fill="#430b12" />
      <CounterStory />
      <WaveDivider fill="#f4e6ce" />
      <SweetExplorer />
      <PrivilegeBand />
      <LedgerTicker />
      <FestivalBand campaign={campaign} />
      <OffersStrip />
      <VisitBand />
      <section className="mx-auto max-w-7xl px-4 pb-8 sm:px-6">
        <div className="torn-top relative overflow-hidden rounded-[2rem] bg-brand px-6 py-16 text-center text-cream sm:py-20">
          <p className="eyebrow text-marigold">Get the app</p>
          <h2 className="font-display mx-auto mt-4 max-w-2xl text-[clamp(2.2rem,5vw,4rem)] leading-none">Your card, in your pocket.</h2>
          <p className="mx-auto mt-4 max-w-xl text-cream/75">Preorder, check your balance and read your statement — even offline.</p>
          <a href="/app" className="button-primary mt-8 !bg-marigold !text-ink hover:!bg-cream">Install the app →</a>
        </div>
      </section>
    </>
  );
}
