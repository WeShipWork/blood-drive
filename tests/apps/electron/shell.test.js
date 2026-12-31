"use strict";
const { test } = require("node:test"), assert = require("node:assert/strict");
const { spawnSync } = require("node:child_process"), fs = require("node:fs"), os = require("node:os"), path = require("node:path");
const { parse } = require("./flags"), { add } = require("./log");

test("the flags of the shell", () => {
  const f = parse(["--at", "-20,30.5", "--size=600,400", "--title=A = B", "--activate", "--url", "http://x/?a=1"]);
  assert.deepEqual([f.at, f.size, f.title, f.activate, f.url], [[-20, 30.5], [600, 400], "A = B", true, "http://x/?a=1"]);
});
test("the flags of others are left alone", () => {
  const f = parse(["--remote-debugging-port=9222", "--force-renderer-accessibility", "-ApplePersistenceIgnoreState", "YES", "/some/folder"]);
  assert.equal(f.title, "Donor Electron");
});
test("mistakes are errors", () => {
  assert.throws(() => parse(["--tilte", "x"]), /unknown flag: --tilte/);
  assert.throws(() => parse(["--log"]), /--log needs a value/);
  assert.throws(() => parse(["--at", "1,"]), /two numbers/);
});
test("a log line", () => {
  const folder = fs.mkdtempSync(path.join(os.tmpdir(), "donor-electron-test-")), file = path.join(folder, "x.log");
  add(file, { seq: 1, key: "\ud83e" }); add(file, { seq: 2, key: "🩸" });
  const text = fs.readFileSync(file, "utf8");
  fs.rmSync(folder, { recursive: true });
  assert.equal(text, '{"seq":1,"key":"\ufffd"}\n{"seq":2,"key":"🩸"}\n');
});
test("a log that cannot be written stops the app", () => {
  const r = spawnSync(process.execPath, ["-e", "require(process.argv[1]).add('/nonexistent/x.log', {}); console.log('went on')", path.join(__dirname, "log.js")], { encoding: "utf8" });
  assert.deepEqual([r.status, r.stdout], [3, ""]);
  assert.match(r.stderr, /^cannot write the log \/nonexistent\/x\.log/);
});
