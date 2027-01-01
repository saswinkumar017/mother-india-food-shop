import { landingCampaignView } from "@/lib/campaign-landing";
import { getCampaignContent, getMenuContent, getOffersContent, getShopContent } from "@/lib/public-content";
import { buildLandingData } from "./landing-data";
import { publicPromoRows } from "./landing-promos";
import { AppStrip, PromosSection, Story, Strip, Visit } from "./landing-sections";
import { Counter } from "./counter";
import { Welcome } from "./welcome";

const FALLBACK_MAP = "https://maps.google.com/?q=Woraiyur+Tiruchirappalli+Mother+India+Food+Shop";

export default async function LandingPage() {
  const [menu, shop, offers, campaign] = await Promise.all([
    getMenuContent(),
    getShopContent(),
    getOffersContent(),
    getCampaignContent(),
  ]);

  const data = buildLandingData(menu);
  const campaignView = landingCampaignView(campaign);
  const mapUrl = shop.mapUrl || FALLBACK_MAP;
  const rows = publicPromoRows(offers.offers);

  return (
    <>
      <Welcome mapUrl={mapUrl} campaign={campaignView} />
      <Counter groups={data.groups} itemCount={data.products.length} />
      <Strip hours={shop.hours} />
      <Story data={data} />
      <PromosSection rows={rows} />
      <Visit mapUrl={mapUrl} hours={shop.hours} />
      <AppStrip />
    </>
  );
}
