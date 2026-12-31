// Donor Electron: the test page in an Electron shell. The page writes its own log through the server;
// this file writes what happens to the app and its window, in the same format.
"use strict";
const { app, BrowserWindow, screen } = require("electron");
const fs = require("node:fs"), os = require("node:os"), path = require("node:path");
const { parse } = require("./flags"), { add } = require("./log");

let flags;
try { flags = parse(process.argv.slice(1)); } catch (e) { process.stderr.write(`${e.message}\n`); process.exit(2); }

let seq = 0, active = false, win;
function note(kind, event, fields = {}) {
  add(flags.log, { seq: ++seq, time_ms: Date.now(), app: flags.title, pid: process.pid, active, kind, event, ...fields });
}
const frame = () => { const b = win.getBounds(); return [b.x, b.y, b.width, b.height]; };
// getMediaSourceId gives "window:<window id>:0" with the same number that macOS uses.
const about = () => ({ window: flags.title, window_id: Number(win.getMediaSourceId().split(":")[1]), frame: frame() });

// Each run starts empty, and nothing asks for the login keychain.
const data = fs.mkdtempSync(path.join(os.tmpdir(), "donor-electron-"));
app.setPath("userData", data);
app.commandLine.appendSwitch("use-mock-keychain");
app.on("quit", () => { note("app", "quit"); fs.rmSync(data, { recursive: true, force: true }); });
app.on("did-become-active", () => { active = true; note("app", "active"); });
app.on("did-resign-active", () => { active = false; note("app", "inactive"); });
app.on("window-all-closed", () => app.quit());

app.whenReady().then(() => {
  const [x, y] = flags.at, [width, height] = flags.size;
  win = new BrowserWindow({ x, y, width, height, title: flags.title, show: false, webPreferences: { backgroundThrottling: false, spellcheck: false } });
  win.on("page-title-updated", (e) => e.preventDefault());
  for (const [name, event] of [["focus", "key"], ["blur", "resign_key"], ["resize", "resize"], ["move", "move"], ["minimize", "minimize"], ["restore", "restore"], ["close", "close"]]) {
    win.on(name, () => note("window", event, about()));
  }
  win.webContents.on("before-input-event", (_, i) => note("input", i.type === "keyDown" ? "key_down" : "key_up", { key: i.key, code: i.code, repeat: i.isAutoRepeat, modifiers: [["command", i.meta], ["shift", i.shift], ["option", i.alt], ["control", i.control]].filter((m) => m[1]).map((m) => m[0]) }));
  win.webContents.on("did-finish-load", () => note("app", "loaded", { urls: [win.webContents.getURL()] }));
  win.webContents.on("did-fail-load", (_, code, error) => note("app", "load_failed", { error: `${code} ${error}` }));
  if (flags.activate) { win.show(); app.focus({ steal: true }); } else win.showInactive();
  note("app", "ready", { ...about(), scale: screen.getPrimaryDisplay().scaleFactor });
  win.loadURL(flags.url);
});
