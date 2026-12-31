// Writes one line of the log. It opens the file each time, so a test may delete it between two steps.
"use strict";
const fs = require("node:fs");

function add(file, line) {
  // The other apps write the same sign, U+FFFD, for half of an emoji. Many JSON readers refuse the half itself.
  const text = JSON.stringify(line, (_, v) => (typeof v === "string" ? v.toWellFormed() : v));
  try { fs.appendFileSync(file, text + "\n"); } catch (e) {
    // Without this, Electron shows an error window and goes on with an empty log.
    process.stderr.write(`cannot write the log ${file}: ${e.message}\n`);
    process.exit(3);
  }
}
module.exports = { add };
