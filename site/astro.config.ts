import { defineConfig } from "astro/config";
import tailwindcss from "@tailwindcss/vite";
import nimbus, { defineConfig as defineNimbusConfig } from "@cloudflare/nimbus-docs";
import { tableScroll } from "@cloudflare/nimbus-docs/markdown";
import { readFile, writeFile } from "node:fs/promises";
import site from "./site.json" with { type: "json" };
import { sidebar } from "./sidebar.ts";

if (!site.address)
  console.warn("site.json names no address yet: the build leaves out canonical links and the sitemap, and robots.txt keeps search engines away.");

const nimbusConfig = defineNimbusConfig({
  site: site.address || "http://localhost:4321",
  title: site.name,
  description: site.tagline,
  locale: "en",
  github: site.repository,
  socialImageAlt: "A pixel workshop at night: a blood bag feeds a computer through a tube.",
  sidebar: { items: sidebar },
  agents: { discovery: false },
});

// Nimbus writes whole addresses into the file of headers too. Without a public address they start at the root of the site.
const plainHeaders = {
  name: "plain-headers",
  hooks: {
    "astro:build:done": async ({ dir }: { dir: URL }) => {
      const file = new URL("_headers", dir);
      await writeFile(file, (await readFile(file, "utf8")).replaceAll("http://localhost:4321", ""));
    },
  },
};

export default defineConfig({
  // nimbus:adapter
  output: "static",
  vite: { plugins: [tailwindcss()] },
  prefetch: { prefetchAll: false, defaultStrategy: "hover" },
  integrations: [
    nimbus(nimbusConfig, {
      sitemap: site.address ? undefined : false,
      rules: { "nimbus/frontmatter-shape": "error", "nimbus/internal-link": "error" },
      markdown: {
        // A wide table scrolls by itself, so the page never does.
        hastPlugins: [tableScroll()],
        // `## Limits {#limits}` gives a heading a fixed address.
        features: { headingAttributes: true },
      },
    }),
    ...(site.address ? [] : [plainHeaders]),
  ],
});
