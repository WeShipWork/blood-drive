// set.js: the workshop on blood donation night. Every object here is painted by this file,
// except Mono, the WeShipWork mascot, who comes from mono.json and gets a white coat.
import { U, K, hex, rand, Sprite, Vox, paint, glow, flow, node, dial, math, light, aim, bloom } from './kit.js';
import { SCREEN } from './story.js';
import { coat, COAT_ROWS } from './coat.js';
import { stamp } from './signs.js';
const D = bpy.data, S0 = () => C.scene;
const glyphs = JSON.parse(fs.read('glyphs.json')), mono = JSON.parse(fs.read('mono.json'));
await ba.session.reset({ width: 1920, height: 780, fps: 24 });
const P = paint('Paint'), S = C.scene;

// ---------- the room: a wall with a wide door, and one floor that runs out into the street
const WALL = 44, DOOR = { x0: -172, x1: -14, top: 100 };
{
  const v = new Vox();
  for (let x = DOOR.x1; x < 200; x++) for (let z = 0; z < 150; z++) {
    const dado = z < 34, seam = dado && (x - DOOR.x1) % 14 === 0;
    v.set(x, WALL, z, z === 34 || z === 35 ? K.wallHi : seam ? K.ink : dado ? ((x + z) % 2 === 0 && z > 28 ? K.wallHi : K.wallLo) : K.wall);
  }
  for (let x = -240; x < DOOR.x1; x++) for (let z = DOOR.top; z < 150; z++) v.set(x, WALL, z, K.wall);
  await v.build('Wall', P, { jitter: 0.08 });

  // The frame of the door: steel posts, a beam with the name of the shop, and the rolled shutter.
  const beam = new Sprite(); beam.panel(0, 0, 176, 15, [96, 62, 78], [150, 98, 96], K.ink2);
  for (let x = 4; x < 176; x += 14) beam.rect(x, 2, 1, 1, K.amber).rect(x, 12, 1, 1, K.amber);
  beam.text(glyphs, 'WESHIPWORK WORKSHOP', 36, 4, [255, 214, 160]); beam.outline();
  const post = new Sprite(); post.panel(0, 0, 8, 101, K.steelLo, K.steel, K.steelDk); for (let y = 10; y < 100; y += 18) post.rect(3, y, 2, 2, K.ink); post.outline();
  const slat = new Sprite(); for (let y = 0; y < 5; y++) slat.rect(0, y, 158, 1, [K.steelHi, K.steel, K.steelLo, K.steelLo, K.steelDk][y % 5]); slat.rect(0, 5, 158, 1, K.ink).rect(70, 5, 18, 2, K.ink);
  const d = new Vox();
  d.extrude(slat, DOOR.x0, 40, 43, DOOR.top - 1); d.extrude(beam, DOOR.x0 - 8, 34, 44, DOOR.top + 13); d.extrude(post, DOOR.x1 - 4, 36, 46, 100);
  await d.build('Door', P);
}
{
  const v = new Vox();
  for (let x = -240; x < 200; x++) for (let y = -130; y < WALL + 2; y++) { const b = Math.floor((x + 240) / 19); v.set(x, y, -1, (x + 240) % 19 === 0 ? [30, 20, 38] : b % 2 ? [66, 44, 64] : [58, 39, 60]); }
  await v.build('Floor', paint('FloorPaint', 0.34), { jitter: 0.1 });
  const s = new Vox();
  for (let x = -300; x < 60; x++) for (let y = WALL + 2; y < 330; y++) { const kerb = y < WALL + 8, line = (y > 82 && y < 86 && x > -226 && x < -26) || (y >= 86 && y < 160 && ((x > -226 && x < -222) || (x > -30 && x < -26))), wet = rand(Math.floor(x / 9) + Math.floor(y / 7) * 31) > 0.8; s.set(x, y, kerb ? -1 : -2, kerb ? K.steelDk : line ? [150, 142, 176] : wet ? [40, 38, 74] : [52, 48, 82]); }
  await s.build('Street', paint('StreetPaint', 0.16), { jitter: 0.12 });
}

// ---------- the night outside
{
  const s = new Sprite(), W = 230, H = 86;
  for (let y = 0; y < H; y++) s.rect(0, y, W, 1, [[34, 30, 78], [40, 34, 88], [52, 40, 100], [68, 48, 112], [90, 58, 122]][Math.min(4, Math.floor(y / 17))]);
  for (let y = 17; y < H; y += 17) for (let x = 0; x < W; x += 2) s.set(x + (y % 2), y - 1, s.get(x, y));
  for (let i = 0; i < 46; i++) s.set(Math.floor(rand(i) * W), Math.floor(rand(i + 99) * 44), i % 4 ? [150, 140, 200] : [255, 238, 200]);
  s.disc(38, 43, 5, [255, 233, 170]).disc(35.5, 41, 4.2, [52, 40, 100]);
  const house = (x, w, h, c, seed) => { s.rect(x, H - h, w, h, c).rect(x, H - h, w, 1, c.map(q => q + 26)); for (let j = 4; j < h - 3; j += 7) for (let i = 3; i < w - 4; i += 6) if (rand(seed + i * 7 + j * 13) > 0.52) s.rect(x + i, H - h + j, 3, 3, rand(seed + i + j) > 0.3 ? [255, 190, 104] : [120, 190, 200]); };
  [[0, 14, 40, 1], [12, 20, 26, 2], [32, 14, 33, 11], [46, 28, 37, 3], [70, 16, 66, 4], [90, 28, 46, 5], [114, 20, 60, 6], [130, 34, 38, 7], [160, 20, 62, 8], [178, 30, 48, 9], [204, 26, 56, 10]].forEach(([x, w, h, n]) => house(x, w, h, n % 2 ? [40, 32, 72] : [30, 25, 58], n * 31));
  const v = new Vox(); v.extrude(s, 0, 0, 1, H); const o = await v.build('City', paint('CityPaint', 0.9, 0.5), { scale: 2.1, jitter: 0.02 }); o.location = [-3.9, 3.4, -0.1];
}

// ---------- the donation van
{
  const v = new Vox(), DEEP = 46;
  const cab = y => y < 36 ? 15 - Math.floor((y - 16) / 2) : y < 40 ? 5 - (y - 36) : 1;
  const body = new Sprite();
  for (let y = 16; y < 60; y++) body.rect(cab(y), y, 34 - cab(y), 1, y < 18 ? K.creamHi : y < 42 ? K.cream : y < 46 ? K.red : y < 56 ? K.creamLo : K.creamDk);
  body.panel(31, 2, 96, 58, K.cream, K.creamHi, K.creamDk); body.rect(32, 3, 94, 2, K.creamHi).rect(32, 50, 94, 5, K.red).rect(32, 55, 94, 4, K.creamDk).rect(31, 2, 1, 58, K.creamLo);
  for (let y = 21; y < 35; y++) body.rect(cab(y) + 3, y, 25 - cab(y), 1, y < 23 ? [255, 226, 160] : [255, 196, 112]);       // the cab light is on
  body.rect(17, 21, 2, 14, K.ink).rect(28, 38, 0, 0, K.ink).rect(23, 38, 5, 2, K.ink); for (let y = 36; y < 58; y++) body.set(18, y, K.creamDk);
  body.rect(1, 46, 3, 5, [255, 240, 190]).rect(0, 55, 8, 4, K.steelLo).rect(123, 46, 3, 5, [255, 80, 70]);
  body.panel(34, 4, 90, 45, [58, 20, 46], [92, 34, 62], K.ink);                                  // the board that holds the name
  for (const cx of [17, 104]) body.disc(cx, 61, 11, K.ink);
  const shell = body.filter((x, y) => y < 60); shell.outline(); v.extrude(shell, 0, 0, DEEP, 70);
  const wheel = new Sprite(); wheel.disc(0, 0, 9, K.ink).disc(0, 0, 8, [54, 44, 70]).disc(0, 0, 5, K.steelLo).disc(0, 0, 4, K.steelHi).disc(0, 0, 2.3, K.steelDk);
  for (const cx of [17, 104]) { v.extrude(wheel, cx, -2, 8, 9); v.extrude(wheel, cx, 34, 44, 9); }
  const VAN = { origin: [0, 0, 0], scale: 1.3 }, van = await v.build('Van', paint('VanPaint', 0.42), { ...VAN, jitter: 0.03 });
  const at = [-1.97, 1.06, 0]; van.location = at;
  const put = async (name, sprite, mat, y0, y1) => { const q = new Vox(); q.extrude(sprite, 0, y0, y1, 70); const o = await q.build(name, mat, { ...VAN, jitter: 0 }); o.location = at; return o; };
  const glow2 = paint('HaloW', 0.6, 0.5), a = new Sprite(), b = new Sprite(); a.text(glyphs, 'BLOOD', 37, 7, K.red, 3, 2); for (const p of a.m.values()) p[2] = [255, 14, 22, (28 - p[1]) / 21]; b.text(glyphs, 'DRIVE', 47, 32, K.creamHi, 2, 3); b.rect(37, 38, 8, 2, K.creamHi).rect(113, 38, 8, 2, K.creamHi);
  // BLOOD fills with blood from below: the fourth number is the height of each voxel.
  const sh = new Sprite(); for (const s of [a, b]) for (const [x, y] of s.m.values()) sh.set(x + 1, y + 1, K.ink2);
  // The light of the letters on the board: three bands, as a pixel painter does it.
  const halo = (s, bands, rise) => { const h = new Sprite(); for (let y = 6; y < 47; y++) for (let x = 36; x < 122; x++) { let d = 9; for (let j = -4; j < 5; j++) for (let i = -4; i < 5; i++) if (s.get(x + i, y + j)) d = Math.min(d, Math.hypot(i, j)); const c = bands[d <= 1.5 ? 0 : d <= 2.9 ? 1 : d <= 4.2 ? 2 : 3]; if (c && !s.get(x, y)) h.set(x, y, rise ? [...c, Math.max(0, Math.min(0.99, (28 - y) / 21))] : c); } return h; };
  const ha = halo(a, [[150, 8, 30], [104, 8, 32], [74, 10, 38]], true), hb = halo(b, [[142, 74, 58], [98, 44, 54], [70, 28, 50]], false);
  await put('HaloB', hb.filter((x, y) => !ha.get(x, y) || y > 30), glow2, -1, 0);
  await put('HaloA', ha.filter((x, y) => y <= 30 || !hb.get(x, y)), flow('HaloM', 'fill', { empty: [58, 20, 46], lit: 'sign', dim: 0.2, rough: 0.6 }), -1, 0);
  await put('NameShade', sh.filter((x, y) => !a.get(x, y) && !b.get(x, y)), P, -2, -1);
  await put('NameA', a, flow('NeonBlood', 'fill', { empty: [112, 26, 52], lit: 'sign', dim: 0.5, rough: 0.4 }), -3, 0); await put('NameB', b, glow('NeonDrive', [255, 226, 190], 'drive'), -3, 0);
  // A drop turns on the roof, where a police car has its lamp.
  const lamp = new Sprite(); lamp.rows(14, 6, ['...X...', '...X...', '..XXX..', '..XXX..', '.XXXXX.', '.XXXXX.', '.XXXXX.', '..XXX..'], { X: K.red });
  const l = new Vox(); l.revolve(lamp, 0, 20, 70, 4); const lo = await l.build('RoofDrop', glow('RoofM', [255, 30, 36], 'roof'), { ...VAN, jitter: 0 }); lo.location = at;
  const foot = new Vox(); foot.box(13, 22, 16, 25, 54, 57, K.ink); (await foot.build('RoofFoot', P, VAN)).location = at;
}

// ---------- the bench and the old computer
const TOP = 25;                                       // the height of the bench top
const PC = { x: 14, y: -16 };                         // left edge of the case, and its front
{
  const v = new Vox(), x0 = 2, x1 = 118;
  for (let x = x0; x < x1; x++) for (let y = -34; y < 36; y++) v.set(x, y, TOP - 1, (y + 34) % 12 === 0 ? [120, 62, 52] : K.wood[Math.floor((y + 34) / 12) % 4]);
  const f = new Sprite(); f.rect(0, 0, x1 - x0, 7, K.wood[0]).rect(0, 0, x1 - x0, 1, K.woodHi).rect(0, 3, x1 - x0, 1, K.wood[1]).rect(0, 6, x1 - x0, 1, K.woodLo);
  for (const [x, w] of [[8, 30], [52, 18], [82, 26]]) f.rect(x, 4, w, 1, K.woodHi); f.outline(); v.extrude(f, x0, -35, -32, TOP - 1);
  const leg = new Sprite(); leg.panel(0, 0, 10, 18, K.woodLo, K.wood[1], K.woodDk); leg.outline();
  for (const x of [x0 + 3, x1 - 13]) { v.extrude(leg, x, -32, -22, TOP - 9); v.extrude(leg, x, 24, 32, TOP - 9); }
  const box = new Sprite(); box.panel(0, 0, 40, 15, [92, 64, 100], [150, 108, 140], [58, 40, 74]).rect(0, 4, 40, 1, K.ink).rect(16, 7, 8, 4, K.amber); box.outline(); v.extrude(box, 34, -24, 4, 14);
  const cool = new Sprite(); cool.panel(0, 0, 26, 14, K.red, K.redHi, K.redLo).rect(0, 3, 26, 1, K.ink).rect(1, 0, 24, 3, K.cream); stamp(cool, 10, 5, { X: K.cream, H: K.creamHi }); cool.outline(); v.extrude(cool, 80, -22, 2, 13);
  await v.build('Bench', P);
}
const TUBE_IN = [PC.x + 8, PC.y - 1, TOP + 7];
{
  const v = new Vox(), { x, y } = PC, W = 94;
  // The case that lies flat under the screen, with two drives.
  const c = new Sprite(); c.panel(0, 0, W, 14, K.bone, K.boneHi, K.boneDk).rect(1, 12, W - 2, 1, K.boneLo);
  for (const dx of [44, 68]) { c.panel(dx, 3, 21, 8, K.boneLo, K.boneDk, K.boneHi).rect(dx + 2, 6, 17, 1, K.ink).rect(dx + 8, 5, 5, 3, K.ink2).rect(dx + 2, 9, 2, 1, K.red); }
  for (let i = 0; i < 9; i++) c.rect(20 + i * 2, 4, 1, 6, K.boneDk);
  c.disc(8.5, 7, 4.6, K.ink).disc(8.5, 7, 3.2, K.steelLo); c.outline(); v.extrude(c, x, y, y + 44, TOP + 14);
  // The screen: a deep bone box with a stepped mouth.
  const m = new Sprite(), H = 66; m.panel(0, 0, W - 2, H, K.bone, K.boneHi, K.boneDk).rect(1, 1, W - 4, 1, K.boneHi).rect(1, H - 3, W - 4, 2, K.boneLo).rect(W - 5, 2, 2, H - 4, K.boneLo);
  const sx = 7, sy = 6; m.rect(sx - 3, sy - 2, SCREEN.w + 6, SCREEN.h + 4, K.boneDk).rect(sx - 2, sy - 3, SCREEN.w + 4, SCREEN.h + 6, K.boneDk).rect(sx - 2, sy - 1, SCREEN.w + 4, SCREEN.h + 2, K.ink).rect(sx - 1, sy - 2, SCREEN.w + 2, SCREEN.h + 4, K.ink);
  m.rect(7, 61, 9, 2, K.redLo).rect(7, 61, 9, 1, K.red).rect(19, 61, 14, 1, K.boneDk); for (const i of [0, 1, 2]) m.rect(66 + i * 5, 61, 3, 2, K.boneDk); m.outline();
  for (const dx of [0, 1]) for (const dy of [0, 1]) m.set(-1 + dx * (W), -1 + dy * (H + 1), null);
  const mouth = (a, b) => a >= sx && a < sx + SCREEN.w && b >= sy && b < sy + SCREEN.h;
  const zt = TOP + 14 + H + 2; v.extrude(m.filter((a, b) => !mouth(a, b)), x + 1, y - 2, y + 4, zt);
  const back = (a, b, q, r, s, t, col) => v.box(x + a, x + b, y + q, y + r, zt - t, zt - s, col);
  back(1, W - 1, 4, 22, 2, H, K.boneLo); back(10, W - 10, 22, 44, 8, H - 4, K.boneDk);
  for (let k = 6; k < 20; k += 3) for (let z = zt - 50; z < zt - 14; z++) for (const a of [1, W - 2]) v.set(x + a, y + k, z, K.boneDk);
  await v.build('Computer', P);
  // The picture itself: 78 by 50 pixels, painted by screen.mjs, one file for each frame.
  const x0 = x + 1 + sx, z1 = zt - sy + 1, q = new Vox(), me = D.objects.new('Screen', D.meshes.new('Screen')); S.collection.objects.link(me);
  const a = [x0 * U, (x0 + SCREEN.w) * U], b = [(z1 - SCREEN.h) * U, z1 * U], yy = (y + 0.5) * U;
  await bulk.mesh_upload({ object: 'Screen', positions: new Float32Array([a[0], yy, b[0], a[1], yy, b[0], a[1], yy, b[1], a[0], yy, b[1]]), face_vertices: new Int32Array([0, 1, 2, 3]), face_sizes: new Int32Array([4]), uvs: new Float32Array([0, 0, 1, 0, 1, 1, 0, 1]) });
  const [mat, t, p] = node('ScreenM'), im = t.nodes.new('ShaderNodeTexImage'); im.image = D.images.load(`${params.build}/screen/screen_0001.png`); im.image.source = 'SEQUENCE'; im.interpolation = 'Closest';
  Object.assign(im.image_user, { frame_duration: 240, frame_start: 1, frame_offset: 0, use_auto_refresh: true });
  const uv = t.nodes.new('ShaderNodeUVMap'), sep = t.nodes.new('ShaderNodeSeparateXYZ'); t.links.new(uv.outputs.get('UV'), im.inputs.get('Vector')); t.links.new(uv.outputs.get('UV'), sep.inputs.get('Vector'));
  // A dark thread between the pixels, as on a real tube.
  const thread = (s, n) => math(t, 'GREATER_THAN', math(t, 'FRACT', math(t, 'MULTIPLY', s, n)), 0.12);
  const grid = math(t, 'MULTIPLY', thread(sep.outputs.get('X'), SCREEN.w), thread(sep.outputs.get('Y'), SCREEN.h));
  t.links.new(im.outputs.get('Color'), p.inputs.get('Emission Color')); t.links.new(math(t, 'MULTIPLY', dial(t, 'screen'), math(t, 'ADD', math(t, 'MULTIPLY', grid, 0.3), 0.7)), p.inputs.get('Emission Strength'));
  p.inputs.get('Base Color').default_value = [0.01, 0.008, 0.02, 1]; p.inputs.get('Roughness').default_value = 0.45; me.data.materials.append(mat);
  S['screenX'] = x0 + 0.01; S['screenZ'] = z1 + 0.01; S['screenY'] = y + 0.01;
}
{
  // The keyboard, and the person's mouse with a cookie and a juice box: the rules of a blood drive.
  const v = new Vox();
  v.box(30, 86, -33, -19, TOP, TOP + 2, K.boneLo); for (let r = 0; r < 4; r++) for (let i = 0; i < 17; i++) { const wide = r === 0 && i > 3 && i < 12; for (let a = 0; a < (wide ? 3 : 2); a++) for (let b = 0; b < 2; b++) v.set(32 + i * 3 + a, -32 + r * 3 + b, TOP + 2 + (r > 1 ? 1 : 0), i === 16 && r === 3 ? K.red : K.boneHi); }
  v.box(94, 101, -31, -21, TOP, TOP + 3, K.boneHi); for (let z = TOP; z < TOP + 3; z++) v.set(97, -31, z, K.ink); v.box(94, 101, -31, -30, TOP, TOP + 1, K.boneDk);
  await v.build('Keys', P);
  const j = new Sprite(); j.panel(0, 0, 9, 13, K.amber, [255, 220, 140], [208, 122, 56]).rect(1, 3, 7, 8, K.cream).rows(2, 4, ['..GG.', '.OOO.', 'OHOOO', 'OOOOO', 'OOOOO', '.OOO.'], { O: [244, 120, 40], H: [255, 200, 120], G: [73, 142, 110] }); j.outline(); const w = new Vox(); w.extrude(j, 107, -24, -16, TOP + 12); w.box(113, 114, -20, -19, TOP + 13, TOP + 19, K.creamHi); w.box(113, 117, -20, -19, TOP + 18, TOP + 19, K.red);
  await w.build('Juice', P);
}

// ---------- the warm corner: a lamp, a poster, a shelf and a cactus on the screen
{
  const v = new Vox(), lamp = new Sprite(), O = [226, 128, 48];
  [[8, 1], [10, 2], [14, 2], [18, 2], [22, 2], [26, 3], [28, 2]].reduce((y, [w, h]) => { for (let j = 0; j < h; j++) { lamp.rect(17 - w / 2, y + j, w, 1, O).rect(17 - w / 2 + 2, y + j, Math.ceil(w / 5), 1, [255, 204, 105]).rect(17 + w / 2 - Math.ceil(w / 4), y + j, Math.ceil(w / 4), 1, [172, 81, 51]); } return y + h; }, 0);
  lamp.rect(2, 13, 30, 2, [255, 241, 196]); lamp.outline(); v.revolve(lamp, 118, -6, 121, 13); v.box(134, 136, -7, -5, 122, 150, K.ink); await v.build('Lamp', P);
  const q = new Vox(), bulb = new Sprite(); bulb.rect(0, 0, 10, 2, [255, 240, 190]).rect(2, 2, 6, 2, [255, 240, 190]); q.revolve(bulb, 130, -6, 105, 5); await q.build('Bulb', glow('BulbM', [255, 214, 140], 5), { jitter: 0 });
}
{
  const v = new Vox(), p = new Sprite(); p.panel(0, 0, 26, 33, K.cream, K.creamHi, K.creamLo).rect(2, 2, 22, 24, K.redDk).rect(6, 28, 14, 2, K.redLo);
  p.rows(6, 6, ['......XX......', '......XX......', '.....XXXX.....', '.....XXXX.....', '....XXXXXX....', '...XXXXXXXX...', '..XXXXXXXXXX..', '..XHXXXXXXXX..', '.XXHXXXXXXXXX.', '.XHHXXXXXXXXX.', '.XHHXXXXXXXXX.', '.XXHHXXXXXXXX.', '..XXHXXXXXXD..', '..XXXXXXXXDD..', '...XXXXXXDD...', '.....XXDD.....'], { X: [232, 28, 38], H: [255, 150, 130], D: K.redLo });
  p.rect(11, -1, 4, 3, K.amber); p.outline(); v.extrude(p, 126, WALL - 2, WALL, 103);
  await v.build('Poster', P);
  const c = new Vox(), pot = new Sprite(); pot.rows(0, 0, ['....GG.....', '....GL.....', 'GG..GL..GG.', 'GL..GL..GL.', 'GGGGGLGGGL.', '.GGGGLGGG..', '....GL.....', '.RRRRRRRR..', '.HRRRRRRD..', '..HRRRRD...', '..HRRRRD...'], { G: [73, 142, 110], L: [130, 200, 130], R: [201, 92, 66], H: [247, 150, 100], D: [140, 58, 60] }); pot.outline();
  c.revolve(pot, 88, 6, TOP + 14 + 68 + 11, 5); await c.build('Cactus', P);
}

// ---------- the bag on its pole
const BAG = { x: -22, y: -24, top: 107, w: 28, h: 36 };
{
  const v = new Vox(), px = BAG.x + BAG.w / 2;
  for (let z = 4; z < 112; z++) for (let i = 0; i < 2; i++) for (let k = 0; k < 2; k++) v.set(px + i, BAG.y + 5 + k, z, z % 38 === 0 ? K.ink : i ? K.steelLo : K.steelHi);
  v.box(px - 13, px + 15, BAG.y, BAG.y + 2, 111, 113, K.steelHi); v.box(px - 13, px - 11, BAG.y, BAG.y + 2, 107, 111, K.steel);
  for (let r = 0; r < 17; r++) for (const [a, b] of [[1, 0.15], [-1, 0.15], [0.55, -0.75], [-0.55, -0.75]]) for (let k = 0; k < 2; k++) v.set(Math.round(px + a * r) + k, Math.round(BAG.y + 5 + b * r), 3 - (r > 14 ? 1 : 0), K.steel);
  for (const [a, b] of [[17, 2.5], [-17, 2.5], [9.3, -12.7], [-9.3, -12.7]]) v.box(Math.round(px + a) - 1, Math.round(px + a) + 2, Math.round(BAG.y + 5 + b) - 1, Math.round(BAG.y + 5 + b) + 2, 0, 3, K.ink);
  await v.build('Pole', paint('Steel', 0.3));
}
S['bagX'] = BAG.x + 0.01; S['bagY'] = BAG.y + 0.01; S['bagTop'] = BAG.top + 0.01;

// ---------- Mono takes the night shift in a white coat
{
  for (const [name, key] of [['Mono', 'idle'], ['MonoAct', 'action']]) {
    const s = new Sprite(), src = mono[key]; src.rows.forEach((r, y) => r.split(' ').forEach((h, x) => { if (h !== '.') s.set(src.w - 1 - x, y, y >= COAT_ROWS[0] && y <= COAT_ROWS[1] ? coat(hex(h)) : hex(h)); }));
    stamp(s, src.w - 15, 50, { X: K.red, H: [255, 150, 130] });                  // a drop on the coat
    const v = new Vox(); v.inflate(s, 0, 0, 76, 8, 1.1); const o = await v.build(name, P); o.location = [1.13, -0.3, 0]; o.hide_render = name === 'MonoAct';
  }
}

// ---------- light and camera
const w = D.worlds.new('Night'); S.world = w; w.use_nodes = true; const bg = w.node_tree.nodes.get('Background'); bg.inputs.get('Color').default_value = [0.05, 0.035, 0.11, 1]; bg.inputs.get('Strength').default_value = 0.8;
light('SPOT', 'LampSpot', [1.35, -0.08, 1.0], 60, [1, 0.72, 0.42], [1.25, -0.12, 0], { spot_size: 2.3, spot_blend: 0.8, shadow_soft_size: 0.06 });
light('AREA', 'Ceiling', [1.0, -0.9, 1.7], 22, [1, 0.72, 0.44], [0.6, 0, 0.4], { size: 0.7 });
light('AREA', 'Fill', [-0.9, -2.2, 1.6], 28, [0.66, 0.56, 1], [0.1, 0, 0.4], { size: 1.4 });
light('AREA', 'Rim', [2.1, -0.3, 1.4], 14, [1, 0.55, 0.45], [1.2, 0, 0.6], { size: 0.7 });
light('AREA', 'VanLight', [-1.1, 0.5, 1.6], 26, [0.86, 0.84, 1], [-1.0, 1.1, 0.45], { size: 1.6 });
light('AREA', 'SignGlow', [-1.05, 0.9, 0.62], 6, [1, 0.04, 0.07], [-1.05, 0.2, 0.0], { shape: 'ELLIPSE', size: 1.7, size_y: 0.8 });
light('AREA', 'StreetGlow', [-1.05, 0.98, 0.4], 2, [1, 0.04, 0.07], [-1.05, 0.7, 0.0], { shape: 'ELLIPSE', size: 1.7, size_y: 0.6 });
light('AREA', 'ScreenGlow', [0.61, -0.21, 0.68], 6, [1, 0.8, 0.72], [0.61, -1.4, 0.68], { size: 0.5, specular_factor: 0 });
const cam = D.objects.new('Cam', D.cameras.new('Cam')); S.collection.objects.link(cam); S.camera = cam; cam.location = [0.03, -3.62, 0.93]; cam.data.lens = 39; C.view_layer.update(); aim(cam, [0.03, 0, 0.555]);
S.render.engine = 'BLENDER_EEVEE'; S.eevee.use_raytracing = true; S.eevee.taa_render_samples = 48; S.view_settings.view_transform = 'AgX'; S.view_settings.look = 'AgX - Medium High Contrast';
S.render.threads_mode = 'FIXED'; S.render.threads = 4;
for (const [n, k] of [['sign', 1.7], ['drive', 1.2], ['level', 0.9], ['fill', 0.999], ['roof', 1.001], ['screen', 1.15], ['front', 0.999], ['pulse', 0.001]]) S[n] = k;
bloom(0.85, 0.5);
await ba.session.save({ path: `${params.build}/set.blend` });
return D.objects.length;
