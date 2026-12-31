// loss.mjs HERO.webp FRAMES FIRST: compares the finished loop with the clean frames, and stops when it shows damage.
// A WebP encoder skips a pixel that changes only a little. In a slow fade these skips add up, and old light stays
// on the floor as blotches. So this looks at the average color of each block of 16 by 16 pixels: noise and sharp
// edges cancel out there, and left-over light does not.
import { B, H, HOLD, W, loop, pictures } from './pictures.mjs';
import { LAST } from './story.js';
const [hero, dir, first] = process.argv.slice(2), LIMIT = { mean: 2, blotch: 5 };
const clean = loop(dir, Number(first)), made = pictures(LAST, '-i', hero, '-vf', `fps=1000/${HOLD}:round=near`);

const rows = [];
for (let i = 0; i < LAST; i++) {
  const a = (await clean.next()).value, b = (await made.next()).value;
  if (!a || !b) throw new Error(`picture ${i} is missing in ${a ? hero : dir}`);
  let sum = 0, count = 0; const all = [];
  for (let y = 0; y + B <= H; y += B) for (let x = 0; x < W; x += B) {
    const d = [0, 0, 0];
    for (let j = y; j < y + B; j++) for (let k = (j * W + x) * 3, e = k + B * 3; k < e; k += 3) { d[0] += b[k] - a[k]; d[1] += b[k + 1] - a[k + 1]; d[2] += b[k + 2] - a[k + 2]; }
    const m = Math.max(...d.map(Math.abs)) / (B * B); sum += m; count++; all.push(m);
  }
  all.sort((p, q) => p - q);
  rows.push({ frame: (Number(first) - 1 + i) % LAST + 1, at: i * HOLD / 1000, mean: sum / count, /* the worst of 99 in 100 blocks */ blotch: all[Math.floor(all.length * 0.99)] });
}
const worst = k => rows.reduce((p, q) => q[k] > p[k] ? q : p);
for (const k of ['mean', 'blotch']) { const r = worst(k); console.log(`${k}: at most ${r[k].toFixed(2)} of 255, at ${r.at.toFixed(2)} s (frame ${r.frame}); the limit is ${LIMIT[k]}`); }
if (Object.entries(LIMIT).some(([k, most]) => worst(k)[k] > most)) { console.error('The loop shows damage.'); process.exitCode = 1; }
