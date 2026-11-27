/// <reference lib="webworker" />
import type { PrecacheEntry, SerwistGlobalConfig } from "serwist";
import { CacheFirst, ExpirationPlugin, NetworkFirst, Serwist, StaleWhileRevalidate } from "serwist";

declare global {
  interface WorkerGlobalScope extends SerwistGlobalConfig {
    __SW_MANIFEST: (PrecacheEntry | string)[] | undefined;
  }
}

declare const self: ServiceWorkerGlobalScope;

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
      matcher: ({ sameOrigin, url }) => sameOrigin && url.pathname.startsWith("/api/v1/content/"),
      handler: new StaleWhileRevalidate({
        cacheName: "mifs-content",
        plugins: [new ExpirationPlugin({ maxEntries: 20, maxAgeSeconds: 60 * 60 * 24 * 7 })],
      }),
    },
    {
      // Admin pages and /api/* mutations are never cached.
      matcher: ({ request, sameOrigin, url }) => sameOrigin && request.mode === "navigate" && !url.pathname.startsWith("/admin"),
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
