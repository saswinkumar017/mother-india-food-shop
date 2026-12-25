/// <reference lib="webworker" />
import type { PrecacheEntry, SerwistGlobalConfig } from "serwist";
import { CacheFirst, ExpirationPlugin, NetworkFirst, Serwist, StaleWhileRevalidate } from "serwist";

declare global {
  interface WorkerGlobalScope extends SerwistGlobalConfig {
    __SW_MANIFEST: (PrecacheEntry | string)[] | undefined;
  }
}

declare const self: ServiceWorkerGlobalScope;

/** Only these public documents may enter the shared runtime cache. */
const publicContentPaths = new Set([
  "/api/v1/content/menu",
  "/api/v1/content/offers",
  "/api/v1/content/campaign",
]);
// /api/v1/content/shop is deliberately not cached here: saved shop details
// (including the UPI ID) must reach customers as soon as admin saves them.

const serwist = new Serwist({
  precacheEntries: self.__SW_MANIFEST,
  skipWaiting: true,
  clientsClaim: true,
  navigationPreload: true,
  runtimeCaching: [
    {
      matcher: ({ sameOrigin, url }) => sameOrigin && (
        url.pathname.startsWith("/_next/static/") ||
        /\.(?:js|css|woff2|png|jpe?g|webp|svg|ico)$/.test(url.pathname)
      ),
      handler: new CacheFirst({
        cacheName: "mifs-static",
        plugins: [new ExpirationPlugin({ maxEntries: 200, maxAgeSeconds: 60 * 60 * 24 * 30 })],
      }),
    },
    {
      // Authenticated and dev responses are never cached.
      matcher: ({ request, sameOrigin, url }) => sameOrigin
        && request.method === "GET"
        && publicContentPaths.has(url.pathname)
        && !request.headers.has("authorization")
        && !request.headers.has("x-dev-uid")
        && !request.headers.has("x-demo-role")
        && !request.headers.has("x-demo-uid"),
      handler: new StaleWhileRevalidate({
        cacheName: "mifs-content-public",
        plugins: [new ExpirationPlugin({ maxEntries: 20, maxAgeSeconds: 60 * 60 * 24 * 7 })],
      }),
    },
    {
      // Admin pages and every API URL are excluded from the navigation cache.
      matcher: ({ request, sameOrigin, url }) => sameOrigin
        && request.mode === "navigate"
        && !url.pathname.startsWith("/admin")
        && !url.pathname.startsWith("/api/"),
      handler: new NetworkFirst({
        cacheName: "mifs-pages",
        networkTimeoutSeconds: 3,
        plugins: [new ExpirationPlugin({ maxEntries: 30, maxAgeSeconds: 60 * 60 * 24 * 7 })],
      }),
    },
  ],
  fallbacks: {
    entries: [
      { url: "/~offline", matcher: ({ request }) => request.mode === "navigate" },
    ],
  },
});

serwist.addEventListeners();
