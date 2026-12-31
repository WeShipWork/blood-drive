// encode.mjs FRAMES FIRST WORK OUT.webp: makes the loop of the README.
// img2webp compares each frame with the one before it and skips small changes. In a slow fade these skips add up:
// old red light stays on the dark floor. This compares each block with the picture that the block was last encoded
// from. So a skipped change waits until it is large enough to see, and then the block comes new. Nothing adds up.
import { execFile } from 'node:child_process';
import { mkdirSync, writeFileSync } from 'node:fs';
import { promisify } from 'node:util';
import { B, H, HOLD, W, loop } from './pictures.mjs';
const run = promisify(execFile), [dir, first, work, out] = process.argv.slice(2);
// A block comes new when its average color moved by more than SHIFT, or its pixels by more than CHANGE, out of 255.
const QUALITY = 74, SHIFT = 2, CHANGE = 3.5, HANDS = 3;
mkdirSync(work, { recursive: true });

const last = Buffer.alloc(W * H * 3), parts = [], jobs = new Set();
let n = 0;
for await (const now of loop(dir, Number(first))) {
  const fresh = [], old = []; let x0 = W, y0 = H, x1 = 0, y1 = 0;
  for (let y = 0; y < H; y += B) for (let x = 0; x < W; x += B) {
    const bottom = Math.min(H, y + B), d = [0, 0, 0]; let all = 0;
    for (let j = y; j < bottom; j++) for (let k = (j * W + x) * 3, e = k + B * 3, c = 0; k < e; k++, c = (c + 1) % 3) { const v = now[k] - last[k]; d[c] += v; all += v * v; }
    const size = B * (bottom - y);
    if (n && Math.max(...d.map(Math.abs)) / size <= SHIFT && Math.sqrt(all / size / 3) <= CHANGE) { old.push([x, y, bottom]); continue; }
    fresh.push([x, y, bottom]); x0 = Math.min(x0, x); y0 = Math.min(y0, y); x1 = Math.max(x1, x + B); y1 = Math.max(y1, bottom);
  }
  n++;
  if (!fresh.length) { parts.at(-1).time += HOLD; continue; }
  // The blocks that did not change are transparent, so the picture below them stays. Each one still gets a color,
  // because the encoder smooths the edges between blocks: next to black, each new block would get a seam. A block that
  // touches a new one gets its real pixels, and the others get their average.
  const w = x1 - x0, h = y1 - y0, px = Buffer.alloc(w * h * 4), name = `${work}/part_${String(n).padStart(4, '0')}`;
  const isNew = new Set(fresh.map(([x, y]) => y * W + x)), touches = (x, y) => [-B, 0, B].some(j => [-B, 0, B].some(i => isNew.has((y + j) * W + x + i)));
  const copy = (x, y, bottom, alpha) => { for (let j = y; j < bottom; j++) for (let i = x; i < x + B; i++) { const a = (j * W + i) * 3, b = ((j - y0) * w + i - x0) * 4; px[b] = now[a]; px[b + 1] = now[a + 1]; px[b + 2] = now[a + 2]; px[b + 3] = alpha; } };
  for (const [x, y, bottom] of old) {
    if (x < x0 || x >= x1 || y < y0 || y >= y1) continue;
    if (touches(x, y)) { copy(x, y, bottom, 0); continue; }
    const c = [0, 0, 0], size = B * (bottom - y); for (let j = y; j < bottom; j++) for (let i = x; i < x + B; i++) for (let k = 0; k < 3; k++) c[k] += now[(j * W + i) * 3 + k];
    for (let j = y; j < bottom; j++) for (let i = x; i < x + B; i++) for (let k = 0; k < 3; k++) px[((j - y0) * w + i - x0) * 4 + k] = Math.round(c[k] / size);
  }
  for (const [x, y, bottom] of fresh) {
    copy(x, y, bottom, 255);
    for (let j = y; j < bottom; j++) now.copy(last, (j * W + x) * 3, (j * W + x) * 3, (j * W + x + B) * 3);
  }
  writeFileSync(`${name}.pam`, Buffer.concat([Buffer.from(`P7\nWIDTH ${w}\nHEIGHT ${h}\nDEPTH 4\nMAXVAL 255\nTUPLTYPE RGB_ALPHA\nENDHDR\n`), px]));
  parts.push({ file: `${name}.webp`, time: HOLD, x: x0, y: y0 });
  const job = run('nice', ['-n', '15', 'cwebp', '-quiet', '-exact', '-q', String(QUALITY), '-m', '6', `${name}.pam`, '-o', `${name}.webp`]).then(() => jobs.delete(job)); jobs.add(job);
  if (jobs.size >= HANDS) await Promise.race(jobs);
}
await Promise.all(jobs);
await run('webpmux', [...parts.flatMap(p => ['-frame', p.file, `+${p.time}+${p.x}+${p.y}+0+b`]), '-loop', '0', '-o', out], { maxBuffer: 1 << 26 });
console.log(`${n} pictures in ${parts.length} parts`);
