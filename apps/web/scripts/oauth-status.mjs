import puppeteer from "puppeteer-core";

const browser = await puppeteer.connect({ browserURL: "http://localhost:9223", protocolTimeout: 120000 });
const pages = await browser.pages();
for (const page of pages) {
  const url = page.url();
  if (url.startsWith("http://localhost:3000")) {
    console.log("app page:", url, await page.title());
    const text = await page.evaluate(() => document.body.innerText.slice(0, 700));
    console.log("body:", text.replace(/\n+/g, " | "));
  }
}
await browser.disconnect();
