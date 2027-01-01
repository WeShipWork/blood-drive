export default {
  worker: {
    name: "blood-drive",
    compatibilityDate: "2026-12-31",
    domains: ["blood-drive.weship.work"],
    triggers: [
      {
        type: "fetch",
        pattern: "blood-drive.weship.work/*",
        zone: "weship.work",
      },
    ],
    assets: {
      notFoundHandling: "404-page",
    },
  },
};
