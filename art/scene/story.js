// story.js: what happens in each frame. The scene and the screen painter both read this file, so they agree.
export const LAST = 240, FPS = 24;
export const T = {
  open: 8,       // the clamp opens and blood leaves the bag
  arrive: 46,    // blood reaches the computer
  on: 50,         // the picture opens from a line
  swell: 62,     // a drop grows at the top of the screen
  fall: 72, land: 79, wake: 85,
  field: 98,     // the drop presses the text field
  type: 104,     // five letters, one each 4 frames
  tick1: 136, tick2: 149, send: 164, sent: 167,
  back: 206,     // the blood goes back to the bag
  off: 224, dark: 230,
};
const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
const ease = t => { t = clamp(t); return t * t * (3 - 2 * t); };
export const WORD = 'HELLO';
// The screen is 78 by 50 pixels. y goes down.
export const SCREEN = { w: 78, h: 50 };
export const UI = {
  mine: { x: 44, y: 3, w: 31, h: 28 },                       // the person's window, in front
  arrow: [61, 17],                                           // the person's pointer: it never moves
  win: { x: 3, y: 7, w: 47, h: 40 },                         // the agent's window, behind
  field: { x: 7, y: 15, w: 34, h: 11 },
  ticks: [{ x: 7, y: 28 }, { x: 7, y: 37 }],
  send: { x: 19, y: 33, w: 27, h: 11 },
};
// How far the blood has come: 0 is the bag, 1 is the computer.
export const front = f => f < T.back ? ease((f - T.open) / (T.arrive - T.open)) : 1 - ease((f - T.back) / (T.off - T.back));
export const power = f => f < T.arrive ? 0 : f < T.off ? 1 : 0;
export const heart = f => { let s = 0; for (let k = T.open; k < T.back; k += 24) if (f >= k) s += Math.exp(-(f - k) / 4); return Math.min(1, s); };
// Where the tip of the drop is, in screen pixels.
const stops = [[T.wake, 56, 35], [T.wake + 4, 56, 35], [T.field - 1, 15, 22], [T.type - 1, 15, 22], [T.type + 5, 34, 25], [T.type + 20, 34, 25], [T.tick1 - 1, 11, 32], [T.tick1 + 3, 11, 32], [T.tick2 - 1, 11, 41], [T.tick2 + 3, 11, 41], [T.send - 1, 43, 42], [LAST, 43, 42]];
export const tip = f => {
  if (f < T.land) return [60, Math.round(7 + 33 * clamp((f - T.fall) / (T.land - T.fall)) ** 2)];
  let i = 0; while (i < stops.length - 2 && f > stops[i + 1][0]) i++;
  const [a, x0, y0] = stops[i], [b, x1, y1] = stops[i + 1], t = ease((f - a) / (b - a)), arc = Math.sin(Math.PI * t) * Math.hypot(x1 - x0, y1 - y0) * 0.12;
  return [Math.round(x0 + (x1 - x0) * t), Math.round(y0 + (y1 - y0) * t - arc)];
};
const presses = [T.field, T.tick1, T.tick2, T.send];
export const pressing = f => presses.some(p => f >= p && f < p + 3);
export const ring = f => { for (const p of [T.land, ...presses]) if (f >= p && f < p + 8) return (f - p) / 8; return -1; };
export const form = f => f < T.swell || f >= T.off ? 'none' : f < T.fall ? 'swell' : f < T.land ? 'fall' : f < T.wake ? 'splat' : pressing(f) ? 'press' : 'point';
