// The name, the repository and the address of the site come from site.json, and from no other place.
import site from "../../site.json";

export const { name, tagline, repository, pictures } = site;
/** The public address, or "" as long as nobody chose one. */
export const address = site.address.replace(/\/$/, "");
/** Nimbus needs an address to build. This one stands in, and no page shows it. */
export const standIn = "http://localhost:4321";

/** Pages for agents hold whole addresses. Without a public address their links start at the root of the site. */
export function forAgents(route: (context: any) => Response | Promise<Response>) {
  return async (context: any) => {
    const reply = await route(context);
    if (address || !reply.ok) return reply;
    return new Response((await reply.text()).replaceAll(standIn, ""), { status: reply.status, headers: reply.headers });
  };
}
