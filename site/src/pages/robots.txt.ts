import { address } from "@/lib/site";

export const prerender = true;

// Without a public address this build is a trial, and search engines stay out of it.
export function GET() {
  const lines = address ? ["User-agent: *", "Allow: /", "", `Sitemap: ${address}/sitemap-index.xml`] : ["User-agent: *", "Disallow: /"];
  return new Response(`${lines.join("\n")}\n`, { headers: { "Content-Type": "text/plain; charset=utf-8" } });
}
