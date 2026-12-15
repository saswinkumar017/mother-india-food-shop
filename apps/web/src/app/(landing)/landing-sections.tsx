/* eslint-disable @next/next/no-img-element */
import type { LandingData, LandingProduct } from "./landing-data";
import { rupees } from "./landing-format";
import { Icon, SectionHead, Source } from "./landing-ui";
import { PromoWindow } from "./promos-window";
import type { PromoRow } from "./landing-promos";

const REFERENCE_PHONE_HREF = "tel:+919629870690";
const REFERENCE_PHONE = "+91 96298 70690";

/** The reference prints the live window with an en dash and a closing period. */
function formatHours(hours: string) {
  const trimmed = hours.trim();
  if (!trimmed) return "Daily, 8:00 AM – 9:00 PM.";
  const spaced = trimmed
    .replace(/(\d(?::\d{2})?\s*[AP]M)\s*[-–—]\s*(\d)/i, "$1 – $2")
    .replace(/\s+[-–—]\s+/, " – ");
  return /[.!?]$/.test(spaced) ? spaced : `${spaced}.`;
}

function ProductLine({ product }: { product: LandingProduct }) {
  return (
    <a className="product" href={product.href}>
      <span className="pair">
        <span className="lang-en">{product.name}</span>
        <span className="lang-ta">{product.nameTa}</span>
        <small className="alt-ta" lang="ta">
          {product.nameTa}
        </small>
        <small className="alt-en" lang="en">
          {product.name}
        </small>
      </span>
      <span className="pack">{product.unit}</span>
      <strong>{rupees(product.pricePaise)}</strong>
      <Icon name="next" />
    </a>
  );
}

export function Strip({ hours, discount }: { hours: string; discount: number }) {
  return (
    <div className="strip">
      <div className="wrap">
        <span>
          <Icon name="clock" />
          {formatHours(hours)}
        </span>
        <Icon name="flower" />
        <a className="lang-en" href="/visit">
          <Icon name="pin" />
          Nawab Garden, Woraiyur
        </a>
        <a className="lang-ta" href="/visit">
          <Icon name="pin" />
          நவாப் கார்டன், உறையூர்
        </a>
        <Icon name="flower" />
        <a className="lang-en" href="/account/card">
          <Icon name="card" />
          Regulars get {discount}% off on full settlement
        </a>
        <a className="lang-ta" href="/account/card">
          <Icon name="card" />
          உறுப்பினருக்கு முழுத் தொகை செலுத்தினால் {discount}% தள்ளுபடி
        </a>
      </div>
    </div>
  );
}

export function Story({ data }: { data: LandingData }) {
  return (
    <section className="story section">
      <div className="wrap duo">
        <div className="still">
          <img src="/images/butter.webp" loading="lazy" width="884" height="887" alt={data.storyA.name} />
          <img src="/images/rose.webp" width="884" height="887" loading="lazy" alt={data.storyB.name} />
        </div>
        <div>
          <SectionHead
            en="Try them together"
            ta="சேர்த்துச் சுவைக்க"
            titleEn={
              <>
                Something crisp.
                <br />
                <em>Something cool.</em>
              </>
            }
            titleTa={
              <>
                மொறுமொறுப்பும்
                <br />
                குளிர்ச்சியும்
              </>
            }
          />
          <p>
            <span className="lang-en">
              Pair the buttery crunch of murukku with a glass of cold rose milk.
            </span>
            <span className="lang-ta">வெண்ணெய் முறுக்குடன் ஒரு கிளாஸ் குளிர்ந்த ரோஸ் மில்க்.</span>
          </p>
          <div className="list">
            <ProductLine product={data.storyA} />
            <ProductLine product={data.storyB} />
          </div>
          <Source />
        </div>
      </div>
    </section>
  );
}

export function Ledger({ discount }: { discount: number }) {
  return (
    <section className="section wrap ledger">
      <div>
        <SectionHead
          en="Privilege card"
          ta="சலுகை அட்டை"
          titleEn={
            <>
              For our <em>regulars</em>
            </>
          }
          titleTa="நம் உறுப்பினர்கள்"
        />
        <p>
          <span className="lang-en">
            Approved regulars can pre-order for pickup. Get {discount}% off when you settle your
            outstanding balance in full at the shop. Partial payments do not earn a discount.
          </span>
          <span className="lang-ta">
            உறுப்பினர்கள் முன்பதிவு செய்து கடையில் பெறலாம். கடையில் முழு நிலுவைத் தொகையையும்
            செலுத்தினால் {discount}% தள்ளுபடி கிடைக்கும். பகுதியாகச் செலுத்தினால் தள்ளுபடி கிடையாது.
          </span>
        </p>
        <a className="action solid" href="/account/card">
          <Icon name="card" />
          <span className="lang-en">Privilege card</span>
          <span className="lang-ta">சலுகை அட்டை</span>
        </a>
      </div>
      <div className="card-art">
        <div>
          <Icon name="flower" /> Mother India
        </div>
        <b>{discount}%</b>
        <span>
          <span className="lang-en">Off on full settlement</span>
          <span className="lang-ta">முழுத் தொகைக்கு மட்டும்</span>
        </span>
      </div>
    </section>
  );
}

export function PromosSection({ rows, count }: { rows: PromoRow[]; count: number | null }) {
  return (
    <section className="promos">
      <div className="wrap">
        <h2>
          <span className="lang-en">Offers</span>
          <span className="lang-ta">சலுகைகள்</span>
        </h2>
        <PromoWindow rows={rows} count={count} />
        <a className="action outline" href="/offers">
          <span className="lang-en">View offers</span>
          <span className="lang-ta">சலுகைகளைப் பார்க்க</span>
        </a>
      </div>
    </section>
  );
}

export function Visit({ mapUrl, hours }: { mapUrl: string; hours: string }) {
  return (
    <section className="visit section">
      <img alt="" src="/images/trichy.webp" loading="lazy" width="2172" height="349" />
      <div className="wrap">
        <SectionHead
          en="Woraiyur, Trichy"
          ta="உறையூர், திருச்சி"
          titleEn={
            <>
              Visit the <em>shop</em>
            </>
          }
          titleTa="கடைக்கு வாருங்கள்"
        />
        <address>
          <span className="lang-en">
            15/19, Nawab Garden, Woraiyur, Tiruchirappalli, Tamil Nadu 620003
          </span>
          <span className="lang-ta">
            15/19, நவாப் கார்டன், உறையூர், திருச்சிராப்பள்ளி, தமிழ்நாடு 620003
          </span>
        </address>
        <strong>{formatHours(hours)}</strong>
        <div className="visit-actions">
          <a className="action solid" target="_blank" rel="noopener" href={mapUrl}>
            <Icon name="pin" />
            <span className="lang-en">Get directions</span>
            <span className="lang-ta">வழி காண்க</span>
          </a>
          <a className="action outline" href={REFERENCE_PHONE_HREF}>
            <Icon name="phone" />
            {REFERENCE_PHONE}
          </a>
        </div>
      </div>
    </section>
  );
}

export function AppStrip() {
  return (
    <div className="wrap app-strip">
      <span className="lang-en">Mother India on your phone</span>
      <span className="lang-ta">உங்கள் கைபேசியில் மதர் இந்தியா</span>
      <a className="action solid lang-en" href="/app">
        Get the app
      </a>
      <a className="action solid lang-ta" href="/app">
        செயலி
      </a>
    </div>
  );
}
