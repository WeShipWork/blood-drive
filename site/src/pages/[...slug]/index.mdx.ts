import { markdownSourceRoute } from "@cloudflare/nimbus-docs/agent-endpoints";
import { forAgents } from "@/lib/site";

const route = markdownSourceRoute();
export const getStaticPaths = route.getStaticPaths;
export const GET = forAgents(route.GET);
