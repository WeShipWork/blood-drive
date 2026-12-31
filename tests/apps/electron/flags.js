// The flags of the Electron shell. They match the native apps.
"use strict";
const VALUES = ["log", "title", "at", "size", "url"], SWITCHES = ["activate"];

/// Electron and macOS add their own flags. Only a "--word" that is close to ours could be a typing error,
/// so an unknown flag is an error unless it has a dash inside, as all flags of Chromium that tests use do.
function parse(args) {
  const f = { log: "/tmp/blood-drive-electron.log", title: "Donor Electron", at: [200, 150], size: [900, 700], url: "http://127.0.0.1:8765/?app=Donor%20Electron", activate: false };
  for (let i = 0; i < args.length; i++) {
    const [, name, , inline] = /^--([^=]+)(=(.*))?$/s.exec(args[i]) ?? [];
    if (!name) { if (/^-\w/.test(args[i]) && args[i + 1] && !args[i + 1].startsWith("-")) i++; continue; }
    if (SWITCHES.includes(name)) { f[name] = true; continue; }
    if (!VALUES.includes(name)) { if (name.includes("-")) continue; throw new Error(`unknown flag: --${name}`); }
    const value = inline ?? args[++i];
    if (value === undefined) throw new Error(`--${name} needs a value`);
    if (name === "at" || name === "size") {
      const pair = value.split(",").map((n) => (n.trim() === "" ? NaN : Number(n)));
      if (pair.length !== 2 || !pair.every(Number.isFinite)) throw new Error(`--${name} must be two numbers with a comma, not ${value}`);
      f[name] = pair;
    } else f[name] = value;
  }
  return f;
}
module.exports = { parse };
