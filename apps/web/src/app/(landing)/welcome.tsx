/* eslint-disable @next/next/no-img-element */
/* eslint-disable @next/next/no-html-link-for-pages */
import { Icon } from "./landing-ui";

const STAMP_EDGE =
  "M" +
  Array.from({ length: 480 }, (_, index) => {
    const angle = (2 * Math.PI * index) / 480;
    const radius = 69.2 + 2.5 * Math.cos(angle * 22);
    return `${(72 + Math.cos(angle) * radius).toFixed(2)},${(72 + Math.sin(angle) * radius).toFixed(2)}`;
  }).join("L") +
  "Z";

export function Welcome({ mapUrl }: { mapUrl: string }) {
  return (
    <>
      <section className="welcome" id="home" aria-labelledby="welcome">
        <img src="/images/trichy.webp" alt="" className="sky" />
        <div className="wrap stage">
          <div className="intro">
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
            <div className="sun" />
            <div className="food-shadow" />
            <img
              className="hero-food"
              fetchPriority="high"
              src="/images/banquet.webp"
              alt="Laddus in a brass bowl, butter murukku and rose milk on a banana leaf"
              srcSet="/images/banquet-small.webp 786w, /images/banquet.webp 1536w"
              sizes="(max-width: 760px) 94vw, 54vw"
              width="1536"
              height="1024"
            />
            <svg className="stamp" viewBox="0 0 144 144" aria-hidden="true">
              <defs>
                <path d="M24 75a48 48 0 1 1 96 0" id="top-arc" />
                <path d="M15 68a57 57 0 0 0 114 0" id="bottom-arc" />
              </defs>
              <path className="stamp-edge" d={STAMP_EDGE} />
              <circle cx="72" cy="72" r="62" fill="none" stroke="currentColor" strokeWidth="1.15" />
              <g fill="currentColor">
                <text>
                  <textPath href="#top-arc" startOffset="50%">
                    MADE WITH
                  </textPath>
                </text>
                <text>
                  <textPath href="#bottom-arc" startOffset="50%">
                    IN TRICHY
                  </textPath>
                </text>
                <path d="M43 65C42 50 60 45 72 61 83 43 104 49 101 65 99 79 83 88 72 99 64 91 44 78 43 65Z" />
                <use href="#spark" width="12" height="15" x="14" y="64" />
                <use href="#spark" width="12" height="15" x="118" y="64" />
              </g>
            </svg>
            <svg className="shine one" aria-hidden="true">
              <use href="#spark" />
            </svg>
            <svg className="shine two" aria-hidden="true">
              <use href="#spark" />
            </svg>
            <svg className="shine three" aria-hidden="true">
              <use href="#spark" />
            </svg>
            <svg className="shine four" aria-hidden="true">
              <use href="#spark" />
            </svg>
          </div>
        </div>
      </section>
      <div className="trim" aria-hidden="true" />
    </>
  );
}
