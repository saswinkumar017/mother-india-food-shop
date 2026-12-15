import { getMenuContent, getOffersContent, getShopContent } from "@/lib/public-content";
import { buildLandingData } from "./landing-data";
import { publicPromoRows } from "./landing-promos";
import { AppStrip, Ledger, PromosSection, Story, Strip, Visit } from "./landing-sections";
import { Counter } from "./counter";
import { Welcome } from "./welcome";

const FALLBACK_MAP = "https://maps.google.com/?q=Woraiyur+Tiruchirappalli+Mother+India+Food+Shop";

export default async function LandingPage() {
  const [menu, shop, offers] = await Promise.all([
    getMenuContent(),
    getShopContent(),
    getOffersContent(),
  ]);

  const data = buildLandingData(menu);
  const mapUrl = shop.mapUrl || FALLBACK_MAP;
  const discount = Number.isFinite(shop.discountRateBps) ? Math.round(shop.discountRateBps / 100) : 10;
  const rows = publicPromoRows(offers.offers);
  const memberCount =
    Number.isSafeInteger(offers.memberOfferCount) && offers.memberOfferCount >= 0
      ? offers.memberOfferCount
      : null;

  return (
    <>
      <Welcome mapUrl={mapUrl} />
      <Counter groups={data.groups} itemCount={data.products.length} />
      <Strip hours={shop.hours} discount={discount} />
      <Story data={data} />
      <Ledger discount={discount} />
      <PromosSection rows={rows} count={memberCount} />
      <Visit mapUrl={mapUrl} hours={shop.hours} />
      <AppStrip />
    </>
  );
}
