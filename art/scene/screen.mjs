// screen.mjs DIR: paints what the old computer shows, one small PNG for each frame.
import { deflateSync } from 'node:zlib';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { LAST, SCREEN, T, UI, WORD, ring, tip } from './story.js';

const glyphs = JSON.parse(readFileSync(new URL('./glyphs.json', import.meta.url), 'utf8'));
const { w: W, h: H } = SCREEN, dir = process.argv[2];
mkdirSync(dir, { recursive: true });
const C = {
  off: [15, 13, 24], snore: [104, 88, 158], ink: [33, 20, 41], sky: [44, 38, 86], sky2: [54, 46, 100],
  paper: [244, 228, 200], paper2: [206, 184, 172], grey: [150, 138, 160], line: [172, 150, 156],
  red: [214, 34, 44], redHi: [255, 128, 112], redLo: [140, 14, 40], green: [40, 150, 96], greenHi: [170, 240, 180], white: [255, 250, 240],
};
const crc = b => { let c = ~0; for (const x of b) { c ^= x; for (let k = 0; k < 8; k++) c = c >>> 1 ^ (c & 1 ? 0xedb88320 : 0); } return ~c >>> 0; };
const chunk = (t, d) => { const b = Buffer.concat([Buffer.from(t), d]), o = Buffer.alloc(b.length + 8); o.writeUInt32BE(d.length); b.copy(o, 4); o.writeUInt32BE(crc(b), b.length + 4); return o; };
const png = px => { const raw = Buffer.alloc(H * (W * 3 + 1)); px.forEach((c, i) => { const y = Math.floor(i / W); c.forEach((v, k) => { raw[y * (W * 3 + 1) + 1 + (i % W) * 3 + k] = v; }); }); const h = Buffer.alloc(13); h.writeUInt32BE(W); h.writeUInt32BE(H, 4); h[8] = 8; h[9] = 2; return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', h), chunk('IDAT', deflateSync(raw)), chunk('IEND', Buffer.alloc(0))]); };

const paint = f => {
  const px = Array.from({ length: W * H }, () => C.off);
  const set = (x, y, c) => { if (x >= 0 && y >= 0 && x < W && y < H) px[y * W + x] = c; };
  const rect = (x, y, w, h, c) => { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) set(x + i, y + j, c); };
  const text = (s, x, y, c) => { for (const ch of s) { const g = glyphs[ch]; g.forEach((r, j) => [...r].forEach((q, i) => { if (q === '#') set(x + i, y + j, c); })); x += g[0].length + 1; } };
  const frame = ({ x, y, w, h }, bar, shadow = true) => { if (shadow) rect(x + 2, y + 2, w, h, C.ink); rect(x, y, w, h, C.ink); rect(x + 1, y + 1, w - 2, h - 2, C.paper); rect(x + 1, y + 1, w - 2, 4, bar); rect(x + 1, y + 5, w - 2, 1, C.ink); };
  if (f < T.on || f >= T.dark) {                                      // asleep: it snores
    const n = Math.floor((f + LAST - T.dark) % LAST / 10) % 4, z = (x, y, s) => { rect(x, y, s, 1, C.snore); rect(x, y + s - 1, s, 1, C.snore); for (let i = 1; i < s - 1; i++) rect(x + s - 1 - i, y + i, 1, 1, C.snore); };
    if (n > 0) z(31, 27, 5); if (n > 1) z(38, 20, 6); if (n > 2) z(46, 11, 8);
    return px;
  }
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) set(x, y, (x + y * 3) % 8 === 0 && y % 2 === 0 ? C.sky2 : C.sky);

  // The agent's window, behind.
  frame(UI.win, C.red); for (const i of [0, 1]) rect(UI.win.x + 2 + i * 3, UI.win.y + 2, 2, 2, C.redHi);
  const a = UI.field, typed = f < T.type ? 0 : Math.min(WORD.length, 1 + Math.floor((f - T.type) / 4)), live = f >= T.field && f < T.tick1;
  rect(a.x, a.y, a.w, a.h, live ? C.red : C.ink); rect(a.x + 1, a.y + 1, a.w - 2, a.h - 2, C.white); text(WORD.slice(0, typed), a.x + 2, a.y + 2, C.ink);
  if (live && (f < T.type + 20 || f % 12 < 7) && typed < WORD.length) rect(a.x + 2 + typed * 6, a.y + 2, 1, 7, C.red);
  UI.ticks.forEach((t, i) => { const on = f >= [T.tick1, T.tick2][i]; rect(t.x, t.y, 8, 8, C.ink); rect(t.x + 1, t.y + 1, 6, 6, on ? C.green : C.white); if (on) for (const [u, v] of [[1, 3], [2, 4], [3, 5], [4, 4], [5, 3], [6, 2]]) { set(t.x + u, t.y + v, C.white); set(t.x + u, t.y + v - 1, C.white); } });
  const s = UI.send, down = f >= T.send && f < T.send + 3, sent = f >= T.sent;
  if (!down) rect(s.x + 1, s.y + 1, s.w, s.h, C.ink); const o = down ? 1 : 0; rect(s.x + o, s.y + o, s.w, s.h, C.ink); rect(s.x + 1 + o, s.y + 1 + o, s.w - 2, s.h - 2, sent ? C.green : down ? C.redLo : C.red); text(sent ? 'SENT' : 'SEND', s.x + 2 + o, s.y + 2 + o, C.white);

  // The person's window, in front, with the person's own pointer. Nothing here changes.
  const m = UI.mine; frame(m, C.grey); for (const i of [0, 1]) rect(m.x + 2 + i * 3, m.y + 2, 2, 2, C.paper2);
  [21, 25, 17, 23, 11].forEach((w, i) => rect(m.x + 3, m.y + 8 + i * 4, w, 2, i === 0 ? C.grey : C.line));
  const arrow = ['X.......', 'XX......', 'XOX.....', 'XOOX....', 'XOOOX...', 'XOOOOX..', 'XOOOOOX.', 'XOOOXXXX', 'XOXOX...', 'XX.XOX..', 'X..XOX..', '....X...'];
  arrow.forEach((r, j) => [...r].forEach((q, i) => { if (q !== '.') set(UI.arrow[0] + i, UI.arrow[1] + j, q === 'X' ? C.ink : C.white); }));

  // A press throws five short rays out from the tip of the drop.
  const k = ring(f); if (k >= 0) { const [x, y] = tip(f), r = 3 + Math.round(k * 4); for (const [u, v] of [[0, -1], [-1, 0], [-1, -1], [1, -1], [-1, 1]]) for (let i = 0; i < (k > 0.6 ? 1 : 3); i++) { const d = Math.round((r + i) * (u && v ? 0.75 : 1)); set(x + u * d, y + v * d, C.red); } }

  // The tube opens from one bright line and closes the same way.
  const open = f < T.on + 6 ? (f - T.on + 1) / 6 : f >= T.off ? 1 - (f - T.off + 1) / 6 : 1;
  if (open < 1) for (let y = 0; y < H; y++) { const d = Math.abs(y + 0.5 - H / 2) / (H / 2); for (let x = 0; x < W; x++) if (d > open) set(x, y, C.off); else if (open < 0.4) set(x, y, C.white); }
  return px;
};
for (let f = 1; f <= LAST; f++) writeFileSync(`${dir}/screen_${String(f).padStart(4, '0')}.png`, png(paint(f)));
