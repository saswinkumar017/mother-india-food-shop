import puppeteer from "puppeteer-core";
import path from "node:path";

const base = process.env.SHOT_BASE_URL ?? "http://localhost:3100";
const out = process.env.SHOT_DIR ?? "C:/Users/aswin-kumar-s/AppData/Local/Temp/opencode";

const browser = await puppeteer.launch({
  executablePath: "C:/Program Files/Google/Chrome/Application/chrome.exe",
  headless: true,
  args: ["--no-sandbox", "--disable-dev-shm-usage", "--no-proxy-server", "--ignore-certificate-errors", "--enable-unsafe-swiftshader", "--use-gl=angle", "--use-angle=swiftshader"],
});

const page = await browser.newPage();
page.on("pageerror", (error) => console.log("pageerror:", error.message.slice(0, 300)));
await page.setViewport({ width: 1440, height: 900, deviceScaleFactor: 1 });
await page.goto(base, { waitUntil: "domcontentloaded", timeout: 60000 });
await new Promise((resolve) => setTimeout(resolve, 2500));
await page.screenshot({ path: path.join(out, "mifs-hero-desktop.png") });

async function shotContaining(text, file) {
  await page.evaluate((needle) => {
    const element = [...document.querySelectorAll("section")].find((section) => section.textContent?.includes(needle));
    element?.scrollIntoView({ block: "center" });
  }, text);
  await new Promise((resolve) => setTimeout(resolve, 2800));
  await page.screenshot({ path: path.join(out, file) });
}

await page.evaluate(() => window.scrollTo(0, 2600));
await new Promise((resolve) => setTimeout(resolve, 1400));
await page.screenshot({ path: path.join(out, "mifs-story-desktop.png") });

await shotContaining("Choose your halwa", "mifs-explorer-desktop.png");
await shotContaining("Every line stays", "mifs-ledger-desktop.png");
await shotContaining("Festivals taste better", "mifs-festival-desktop.png");

await page.evaluate(() => {
  const button = [...document.querySelectorAll("button")].find((candidate) => candidate.textContent?.trim() === "Pongal");
  button?.click();
});
await new Promise((resolve) => setTimeout(resolve, 1200));
await page.screenshot({ path: path.join(out, "mifs-festival-pongal.png") });

const mobile = await browser.newPage();
await mobile.setViewport({ width: 390, height: 844, deviceScaleFactor: 1, isMobile: true, hasTouch: true });
await mobile.goto(base, { waitUntil: "domcontentloaded", timeout: 60000 });
await new Promise((resolve) => setTimeout(resolve, 2500));
await mobile.screenshot({ path: path.join(out, "mifs-hero-mobile.png") });

await browser.close();
console.log("screenshots written to", out);
