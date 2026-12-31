import { llmsSectionRoute } from "@cloudflare/nimbus-docs/agent-endpoints";
import { forAgents } from "@/lib/site";

const route = llmsSectionRoute();
export const getStaticPaths = route.getStaticPaths;
export const GET = forAgents(route.GET);
