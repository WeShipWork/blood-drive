import { llmsFullRoute } from "@cloudflare/nimbus-docs/agent-endpoints";
import { forAgents } from "@/lib/site";

export const GET = forAgents(llmsFullRoute().GET);
