// The order of the docs. The tools come from the list that ./drive contract writes.
import tools from "./src/generated/tools.json" with { type: "json" };

const page = (label: string, link: string) => ({ label, link: `/docs/${link}` });

export const sidebar = [
  page("What Blood Drive is", ""),
  {
    label: "Start",
    items: [page("Install", "start/install/"), page("Your first task", "start/first-task/"), page("Connect your agent", "start/connect/")],
  },
  {
    label: "Use it",
    items: [
      page("How a turn works", "use/turn/"),
      page("Several steps at once", "use/steps/"),
      page("Scripts", "use/scripts/"),
      page("Web pages and vision", "use/web-and-vision/"),
      page("Recordings", "use/recordings/"),
      page("Cursor and own display", "use/cursor-and-display/"),
    ],
  },
  {
    label: "Keep control",
    items: [page("Limit an agent", "control/limits/"), page("What stays yours", "control/safety/"), page("Settings", "control/settings/")],
  },
  {
    label: "Systems",
    items: [page("macOS", "systems/macos/"), page("Linux", "systems/linux/"), page("Windows", "systems/windows/")],
  },
  {
    label: "Help",
    items: [page("Fix a problem", "help/problems/"), page("Beside Cua Driver", "help/cua-driver/")],
  },
  {
    label: "Tools",
    items: [
      page("All tools", "tools/"),
      ...tools.map(({ group, tools }) => ({ label: group, collapsed: true, items: tools.map((tool) => page(tool, `tools/${tool}/`)) })),
    ],
  },
];
