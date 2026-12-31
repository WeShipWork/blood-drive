import { llmsRoute } from "@cloudflare/nimbus-docs/agent-endpoints";
import { forAgents } from "@/lib/site";

export const GET = forAgents(llmsRoute().GET);
