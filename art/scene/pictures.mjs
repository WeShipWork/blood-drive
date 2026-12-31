// pictures.mjs: reads pictures through ffmpeg, one buffer of red, green and blue for each.
import { spawn } from 'node:child_process';
import { LAST } from './story.js';
export const W = 1920, H = 780, B = 16, HOLD = 42;             // the loop shows each picture for 42 ms
export async function* pictures(count, ...input) {
  const size = W * H * 3, p = spawn('ffmpeg', ['-hide_banner', '-loglevel', 'error', '-threads', '2', ...input, '-frames:v', count, '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-'], { stdio: ['ignore', 'pipe', 'inherit'] });
  let parts = [], have = 0;
  for await (let c of p.stdout) {
    while (have + c.length >= size) { const cut = size - have; yield Buffer.concat([...parts, c.subarray(0, cut)], size); c = c.subarray(cut); parts = []; have = 0; }
    if (c.length) { parts.push(c); have += c.length; }
  }
}
// The clean frames in the order of the loop, which starts on frame `first`.
export async function* loop(dir, first) {
  yield* pictures(LAST - first + 1, '-start_number', first, '-i', `${dir}/frame_%04d.png`);
  if (first > 1) yield* pictures(first - 1, '-start_number', 1, '-i', `${dir}/frame_%04d.png`);
}
