import puppeteer from "puppeteer-core";

const browser = await puppeteer.connect({ browserURL: "http://localhost:9223", protocolTimeout: 120000 });
const pages = await browser.pages();
const page = pages.find((candidate) => candidate.url().includes("localhost:3000")) ?? pages[0];
console.log("start:", page.url(), await page.title());

if (!page.url().includes("/login")) {
  await page.goto("http://localhost:3000/login", { waitUntil: "domcontentloaded" });
}

await new Promise((resolve) => setTimeout(resolve, 1500));
const clicked = await page.evaluate(() => {
  const buttons = [...document.querySelectorAll("button")];
  const target = buttons.find((button) => (button.textContent ?? "").includes("Continue with Google"));
  if (!target) return false;
  target.click();
  return true;
});
console.log("clicked Google button:", clicked);

await new Promise((resolve) => setTimeout(resolve, 5000));
console.log("after:", page.url(), await page.title());
const body = await page.evaluate(() => document.body.innerText.slice(0, 1000));
console.log("body:", body.replace(/\n+/g, " | "));
await browser.disconnect();
