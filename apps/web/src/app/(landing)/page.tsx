import { getMenuContent, getOffersContent, getShopContent } from "@/lib/public-content";
import { buildLandingData } from "./landing-data";
import { publicPromoRows } from "./landing-promos";
import { AppStrip, PromosSection, Story, Strip, Visit } from "./landing-sections";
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
  const rows = publicPromoRows(offers.offers);

  return (
    <>
      <Welcome mapUrl={mapUrl} />
      <Counter groups={data.groups} itemCount={data.products.length} />
      <Strip hours={shop.hours} />
      <Story data={data} />
      <PromosSection rows={rows} />
      <Visit mapUrl={mapUrl} hours={shop.hours} />
      <AppStrip />
    </>
  );
}
