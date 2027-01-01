/* eslint-disable @next/next/no-img-element */
/* eslint-disable @next/next/no-html-link-for-pages */
import type { LandingCampaignView } from "@/lib/campaign-landing";
import { Icon } from "./landing-ui";

const BURST_RAYS = Array.from({ length: 10 }, (_, index) => (index * Math.PI * 2) / 10);

function CrackerBurst({ className }: { className: string }) {
  return (
    <svg className={`cracker-burst ${className}`} viewBox="0 0 120 120" aria-hidden="true">
      <circle cx="60" cy="60" r="3.5" fill="currentColor" />
      {BURST_RAYS.map((angle, index) => {
        const x1 = 60 + Math.cos(angle) * 13;
        const y1 = 60 + Math.sin(angle) * 13;
        const x2 = 60 + Math.cos(angle) * (index % 2 === 0 ? 46 : 36);
        const y2 = 60 + Math.sin(angle) * (index % 2 === 0 ? 46 : 36);
        return (
          <g key={index}>
            <line x1={x1} y1={y1} x2={x2} y2={y2} stroke="currentColor" strokeWidth="2.6" strokeLinecap="round" />
            <circle cx={60 + Math.cos(angle) * 54} cy={60 + Math.sin(angle) * 54} r="2.2" fill="currentColor" />
          </g>
        );
      })}
    </svg>
  );
}

export function Welcome({ mapUrl, campaign }: { mapUrl: string; campaign?: LandingCampaignView | null }) {
  return (
    <section className="welcome" id="home" aria-labelledby="welcome">
      <div className="wrap stage">
        <div className="intro">
          {campaign && <span className="campaign-tag">{campaign.badge}</span>}
          <h1 id="welcome">
            <svg className="rays" aria-hidden="true">
              <use href="#rays" />
            </svg>
            <span className="lang-en">Vanakkam,</span>
            <span className="lang-ta">வணக்கம்,</span>
            <span className="place lang-en">
              <span>Woraiyur!</span>
              <svg viewBox="0 0 350 28" preserveAspectRatio="none" aria-hidden="true">
                <path d="M4 23C88-1 275-6 344 16q10 5-2 5C245 7 150 8 5 27q-10-1-1-4Z" />
                <path d="M106 22Q245 7 322 23q5 4-3 3-110-9-213-1Z" />
              </svg>
            </span>
            <span className="place lang-ta">
              <span>உறையூர்!</span>
              <svg viewBox="0 0 350 28" preserveAspectRatio="none" aria-hidden="true">
                <path d="M4 23C88-1 275-6 344 16q10 5-2 5C245 7 150 8 5 27q-10-1-1-4Z" />
                <path d="M106 22Q245 7 322 23q5 4-3 3-110-9-213-1Z" />
              </svg>
            </span>
          </h1>
          <p>
            <span className="lang-en">
              Traditional sweets, crunchy savouries and chilled rose milk from our shop in Nawab Garden, Trichy.
            </span>
            <span className="lang-ta">
              திருச்சி, நவாப் கார்டனில் உள்ள நம் கடையில் இனிப்புகள், கார வகைகள், குளிர்ந்த ரோஸ் மில்க்.
            </span>
          </p>
          <div className="welcome-actions">
            <a className="welcome-btn primary" href="/menu">
              <Icon name="book" />
              <span className="lang-en">Explore menu</span>
              <span className="lang-ta">மெனு பார்க்க</span>
            </a>
            <a className="welcome-btn secondary map" target="_blank" rel="noopener" href={mapUrl}>
              <Icon name="pin" />
              <span className="lang-en">Get directions</span>
              <span className="lang-ta">வழி காண்க</span>
            </a>
          </div>
        </div>
        <div className="spread">
          {campaign && (
            <div className="crackers" aria-hidden="true">
              <CrackerBurst className="burst-one" />
              <CrackerBurst className="burst-two" />
              <CrackerBurst className="burst-three" />
              <span className="cracker-spark spark-one" />
              <span className="cracker-spark spark-two" />
              <span className="cracker-spark spark-three" />
            </div>
          )}
          <img
            className="hero-food"
            fetchPriority="high"
            src="/images/banquet-clean.webp"
            alt="Laddus in a brass bowl, butter murukku and rose milk with a Made with love in Trichy seal"
            width="679"
            height="488"
          />
        </div>
      </div>
    </section>
  );
}
