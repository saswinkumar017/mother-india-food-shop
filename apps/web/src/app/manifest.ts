import type { MetadataRoute } from "next";

export default function manifest(): MetadataRoute.Manifest {
  return {
    name: "Mother India Food Shop",
    short_name: "Mother India",
    description: "Fresh sweets, halwa and savouries. Preorder and manage your privilege card.",
    start_url: "/",
    scope: "/",
    display: "standalone",
    background_color: "#fbf4e6",
    theme_color: "#fbf4e6",
    icons: [
      { src: "/images/logo.png", sizes: "192x192", type: "image/png", purpose: "any" },
      { src: "/images/logo.png", sizes: "512x512", type: "image/png", purpose: "maskable" },
    ],
    shortcuts: [
      { name: "Menu", url: "/menu" },
      { name: "My Card", url: "/account/card" },
      { name: "Admin", url: "/admin" },
    ],
  };
}
