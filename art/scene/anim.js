// anim.js: the blood, the drop that works on the screen, and the light that follows them.
import { U, K, Sprite, Vox, paint, glow, flow, track, turn, show } from './kit.js';
import { LAST, T, SCREEN, front, power, heart, tip, form } from './story.js';
await ba.session.open({ path: `${params.build}/set.blend` });
const D = bpy.data, S = C.scene, P = D.materials.get('Paint'), ob = n => D.objects.get(n);

// ---------- the bag
const bx = Math.floor(S['bagX']), by = Math.floor(S['bagY']), top = Math.floor(S['bagTop']);
{
  const w = 28, h = 36, shape = new Sprite();
  for (let y = 0; y < h; y++) { const cut = y < 2 ? 2 - y : y > h - 5 ? y - (h - 5) : 0; shape.rect(cut, y, w - cut * 2, 1, K.red); }
  const inside = shape.filter((x, y) => shape.get(x - 2, y) && shape.get(x + 2, y) && shape.get(x, y - 4) && shape.get(x, y + 2));
  const rim = shape.filter((x, y) => !inside.get(x, y)), film = new Sprite();
  for (const [x, y] of rim.m.values()) film.set(x, y, y < 4 ? K.creamLo : x < 2 ? K.creamHi : K.creamLo);
  film.rect(11, 1, 6, 2, K.ink); for (let y = 8; y < 32; y += 4) film.rect(w - 2, y, 2, 1, K.ink); film.outline();
  const v = new Vox(); v.extrude(film, bx, by - 3, by + 3, top);
  const label = new Sprite(); label.panel(7, 12, 15, 15, K.creamHi, K.creamHi, K.creamLo); const g = JSON.parse(fs.read('glyphs.json')); label.text(g, 'A', 9, 16, K.ink); label.rect(16, 19, 4, 1, K.ink).rect(7, 12, 15, 2, K.red);
  v.extrude(label, bx, by - 6, by - 4, top); await v.build('BagFilm', P);
  const q = new Vox();
  for (const [x, y] of inside.m.values()) { const u = (h - y) / h, c = x < 5 ? K.redHi : x > w - 6 ? K.redLo : y > h - 7 ? K.redLo : K.red; for (let k = by - 4; k < by + 3; k++) q.set(bx + x, k, top - y, [...c, u]); }
  await q.build('BagBlood', flow('BagBloodM', 'level'), { jitter: 0.03 });
}
// ---------- the drip chamber and the tube
const cx = bx + 14, cz = top - 36;
{
  const v = new Vox(); v.box(cx - 1, cx + 2, by - 1, by + 2, cz - 3, cz + 1, K.creamLo); v.box(cx - 3, cx + 4, by - 3, by + 3, cz - 4, cz - 2, K.steelHi); v.box(cx - 3, cx + 4, by - 3, by + 3, cz - 15, cz - 13, K.steelHi);
  for (let z = cz - 13; z < cz - 4; z++) for (const x of [cx - 3, cx + 3]) for (let y = by - 1; y < by + 3; y++) v.set(x, y, z, K.creamLo);
  // The clamp, which Mono opens.
  v.box(cx - 4, cx + 5, by - 4, by + 3, cz - 24, cz - 19, [70, 116, 132]); v.box(cx - 2, cx + 3, by - 5, by - 3, cz - 23, cz - 20, [140, 194, 196]);
  await v.build('Chamber', P);
  const pool = new Vox(); pool.box(cx - 2, cx + 3, by - 1, by + 2, cz - 13, cz - 10, [...K.red, 0]); await pool.build('ChamberBlood', flow('ChamberM', 'front'));
  const d = new Vox(); d.box(-1, 1, 0, 2, 0, 2, K.red); const o = await d.build('Drip', paint('DripM', 0.2, 0.9)); const at = f => (f - T.open) % 8;
  o.location = [cx * U, by * U, 0]; track(o, 'location', LAST, f => [(cx + 0.5) * U, by * U, (cz - 5 - Math.floor(Math.min(at(f), 5) ** 2 / 5)) * U]); show(o, [[T.open, T.back]]);
}
{
  const pts = [[cx, by, cz - 15], [cx - 1, by - 1, cz - 34], [cx, by - 8, cz - 50], [cx + 9, by - 17, 11], [cx + 21, by - 19, 15], [cx + 29, by - 15, 27], [cx + 30, by - 4, 33], [22, -18, 32]];
  const cr = (a, b, c, d, t) => a.map((_, i) => 0.5 * (2 * b[i] + (c[i] - a[i]) * t + (2 * a[i] - 5 * b[i] + 4 * c[i] - d[i]) * t * t + (3 * b[i] - a[i] - 3 * c[i] + d[i]) * t ** 3));
  const line = []; for (let i = 0; i < pts.length - 1; i++) for (let k = 0; k < 60; k++) line.push(cr(pts[Math.max(0, i - 1)], pts[i], pts[i + 1], pts[Math.min(pts.length - 1, i + 2)], k / 60));
  const len = [0]; for (let i = 1; i < line.length; i++) len.push(len[i - 1] + Math.hypot(...line[i].map((v, k) => v - line[i - 1][k])));
  const v = new Vox();
  line.forEach((p, i) => { const u = len[i] / len.at(-1), [x, y, z] = p.map(Math.round); for (let a = -1; a < 2; a++) for (let b = -1; b < 2; b++) for (let c = -1; c < 2; c++) if (Math.abs(a) + Math.abs(b) + Math.abs(c) < 3 && !v.has(x + a, y + b, z + c)) v.set(x + a, y + b, z + c, [...(c === 1 || a === -1 ? [226, 26, 34] : [176, 6, 20]), u]); });
  await v.build('Tube', flow('TubeM', 'front', { wave: true }), { jitter: 0.04 });
  const q = new Vox(); q.box(19, 26, -19, -16, 29, 36, K.steelHi); q.box(20, 25, -20, -18, 30, 35, K.ink2); await q.build('Plug', P);
}

// ---------- the drop: the agent's own pointer
const ROW = {
  point: ['WWWWW.........', 'WRRRWWW.......', 'WRRRRRWWW.....', 'WRRRRRRRWW....', '.WRRRRRRRRW...', '.WRRHRRRRRRW..', '.WRHHRRRRRRRW.', '..WRHHRRRRRRW.', '..WRHHRRRRRRRW', '..WRRHRRRRRRRW', '...WRRRRRRRRDW', '....WRRRRRRDW.', '.....WWRRDDW..', '.......WWWW...'],
  press: ['WWWW.......', 'WRRRWW.....', 'WRRRRRWW...', 'WRRRRRRRW..', '.WRRHRRRRW.', '.WRHHRRRRRW', '..WRHRRRRRW', '..WRRRRRRDW', '...WRRRRRDW', '....WRRDDW.', '.....WWWW..'],
  fall: ['....W....', '...WRW...', '...WRW...', '..WRRRW..', '..WRRRW..', '.WRRRRRW.', '.WRRRRRW.', 'WRHRRRRRW', 'WRHRRRRRW', 'WRHHRRRDW', 'WRRRRRRDW', '.WRRRRDW.', '..WWWWW..'],
  splat: ['...R............R...', 'R......WWWWWW......R', '....WWWRRRRRRWWW....', '..WWRRHHHRRRRRRRWW..', '.WRRRRRRRRRRRRRRDDW.', '..WWWWWWWWWWWWWWWW..'],
  swell1: ['WRRRRRRRW', '.WRRRRRW.', '..WWWWW..'],
  swell2: ['WRRRRRRRW', 'WRHRRRRRW', 'WRHRRRRDW', 'WRRRRRRDW', '.WRRRRDW.', '..WWWWW..'],
};
const PIVOT = { point: [0, 0], press: [0, 0], fall: [4, 6], splat: [10, 5], swell1: [4, 0], swell2: [4, 0] };
const pal = { W: [255, 246, 236], R: [214, 0, 14], H: [255, 130, 112], D: [140, 0, 24] }, wet = paint('DropM', 0.25, 0.7);
const sx = Math.floor(S['screenX']), sy = Math.floor(S['screenY']), sz = Math.floor(S['screenZ']);
for (const [name, rows] of Object.entries(ROW)) {
  const s = new Sprite(); s.rows(-PIVOT[name][0], -PIVOT[name][1], rows, pal); const v = new Vox(); v.extrude(s, 0, -2, 0, -1);
  const o = await v.build(`Drop_${name}`, wet, { jitter: 0 }), is = f => { const k = form(f); return k === 'swell' ? name === (f < T.swell + 5 ? 'swell1' : 'swell2') : k === name; };
  track(o, 'location', LAST, f => { const [x, y] = form(f) === 'swell' ? [60, 0] : tip(f); return [(sx + x) * U, sy * U, (sz - y) * U]; });
  const runs = []; for (let f = 1; f <= LAST; f++) if (is(f) && !(f > 1 && is(f - 1))) { let e = f; while (e < LAST && is(e + 1)) e++; runs.push([f, e + 1]); }
  show(o, runs);
}

// ---------- what follows the blood
turn('front', LAST, f => front(f) * 1.002 - 0.001);
turn('level', LAST, f => 0.86 - 0.2 * front(f));
turn('pulse', LAST, f => ((f - T.open) / 24 % 1 + 1) % 1);
const burst = f => [T.on, T.land, T.sent].reduce((s, k) => s + (f >= k ? Math.exp(-(f - k) / 7) : 0), 0);
const beat = f => Math.round(Math.min(1.4, 0.7 * heart(f) + burst(f)) * 4) / 4;
turn('sign', LAST, f => 0.8 + 0.7 * beat(f)); turn('drive', LAST, f => 1 + 0.35 * beat(f)); turn('fill', LAST, f => front(f) * 1.1 - 0.05); turn('roof', LAST, f => 0.4 + (power(f) ? 0.5 + beat(f) : 0));
turn('screen', LAST, f => f < T.on || f >= T.dark ? 0.55 : f < T.on + 4 ? 2.4 : 1.12);
turn('port', LAST, f => 0.02 + 1.6 * power(f));
{ const v = new Vox(); v.box(21, 24, -21, -20, 31, 34, K.red); for (const x of [60, 84]) v.box(x, x + 2, -17, -16, 28, 29, K.red); await v.build('PortLamp', glow('PortM', [255, 30, 34], 'port'), { jitter: 0 }); }
const glowLight = ob('ScreenGlow').data; track(glowLight, 'energy', LAST, f => f < T.on || f >= T.dark ? 0 : f < T.on + 4 ? 14 : 7);
track(ob('SignGlow').data, 'energy', LAST, f => 0.3 + front(f) * (3.4 + 2.8 * beat(f)));
track(ob('StreetGlow').data, 'energy', LAST, f => 0.2 + front(f) * (1.4 + 1.2 * beat(f)));

// ---------- Mono watches, and he jumps when the drop wakes up
const act = [[T.fall, T.tick1]], idle = [[0, T.fall], [T.tick1]];
show(ob('Mono'), idle); show(ob('MonoAct'), act);
const m0 = [...ob('Mono').location]; track(ob('MonoAct'), 'location', LAST, f => [m0[0] - 0.03, m0[1], 0.01 * Math.round(5 * Math.max(0, 1 - Math.abs(f - T.land - 2) / 4))]);
track(ob('Mono'), 'scale', LAST, f => [1, 1, 1 + 0.006 * (Math.floor((f - 1) / 20) % 2)]);

S.frame_start = 1; S.frame_end = LAST;
await ba.session.save({ path: `${params.build}/scene.blend` });
return D.objects.length;
