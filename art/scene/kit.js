// kit.js: the pixel painter, the voxel builder, materials, lights and keys.
// One voxel is one centimetre. x goes right, y goes away from the camera, z goes up.
import bpy from 'bpy';
import { Vector } from 'mathutils';
const D = bpy.data, C = bpy.context;
export const U = 0.01;

// The colours of the WeShipWork Workshop at night, plus the red that this scene adds.
export const K = {
  ink: [33, 20, 41], ink2: [52, 34, 60],
  wall: [48, 34, 62], wallLo: [40, 28, 53], wallHi: [62, 44, 76],
  wood: [[201, 122, 66], [184, 104, 58], [214, 138, 76], [193, 113, 60]], woodHi: [255, 201, 118], woodLo: [136, 68, 70], woodDk: [87, 53, 86],
  bone: [226, 205, 170], boneHi: [255, 238, 204], boneLo: [186, 152, 136], boneDk: [128, 94, 106],
  steel: [150, 146, 172], steelHi: [214, 212, 228], steelLo: [96, 88, 122], steelDk: [62, 52, 86],
  cream: [238, 226, 214], creamHi: [255, 250, 240], creamLo: [186, 172, 188], creamDk: [128, 114, 146],
  red: [206, 16, 28], redHi: [244, 58, 52], redLo: [138, 10, 34], redDk: [92, 14, 42],
  amber: [255, 178, 83], teal: [50, 113, 114], tealHi: [104, 182, 170], tealDk: [28, 62, 78],
};

export const lin = c => { const s = c / 255; return s <= 0.04045 ? s / 12.92 : ((s + 0.055) / 1.055) ** 2.4; };
export const hex = h => [0, 2, 4].map(i => parseInt(h.slice(i, i + 2), 16));
export const rand = n => { const h = Math.sin(n * 12.9898) * 43758.5453; return h - Math.floor(h); };
export const clamp = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x));
export const smooth = t => { t = clamp(t); return t * t * (3 - 2 * t); };
export const mix = (a, b, t) => a + (b - a) * t;

// Sprite: a small painting, y goes down, as in a pixel editor.
export class Sprite {
  constructor() { this.m = new Map(); }
  set(x, y, c) { if (c) this.m.set(`${x},${y}`, [x, y, c]); else this.m.delete(`${x},${y}`); return this; }
  get(x, y) { return this.m.get(`${x},${y}`)?.[2]; }
  rect(x, y, w, h, c) { for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) this.set(x + i, y + j, c); return this; }
  // A box with a lit top and left edge and a dark bottom and right edge.
  panel(x, y, w, h, c, hi, lo) { this.rect(x, y, w, h, c); this.rect(x, y, w, 1, hi).rect(x, y, 1, h, hi); return this.rect(x, y + h - 1, w, 1, lo).rect(x + w - 1, y, 1, h, lo); }
  disc(cx, cy, r, c) { for (let y = Math.floor(cy - r); y <= cy + r; y++) for (let x = Math.floor(cx - r); x <= cx + r; x++) if ((x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2 <= r * r) this.set(x, y, c); return this; }
  rows(x, y, lines, pal) { lines.forEach((l, j) => [...l].forEach((q, i) => { if (pal[q]) this.set(x + i, y + j, pal[q]); })); return this; }
  outline(c = K.ink) { const add = []; for (const [x, y] of this.m.values()) for (const [a, b] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) if (!this.m.has(`${x + a},${y + b}`)) add.push([x + a, y + b]); for (const [x, y] of add) this.set(x, y, c); return this; }
  text(glyphs, str, x, y, c, s = 1, gap = s) { for (const ch of str) { if (ch === ' ') { x += 3 * s + gap; continue; } const g = glyphs[ch]; g.forEach((r, j) => [...r].forEach((q, i) => { if (q === '#') this.rect(x + i * s, y + j * s, s, s, c); })); x += g[0].length * s + gap; } return x - gap; }
  filter(f) { const s = new Sprite(); for (const [x, y, c] of this.m.values()) if (f(x, y, c)) s.set(x, y, c); return s; }
}

const DIRS = [[1, 0, 0], [-1, 0, 0], [0, 1, 0], [0, -1, 0], [0, 0, 1], [0, 0, -1]];
const QUAD = [
  [[1, 0, 0], [1, 1, 0], [1, 1, 1], [1, 0, 1]], [[0, 1, 0], [0, 0, 0], [0, 0, 1], [0, 1, 1]],
  [[1, 1, 0], [0, 1, 0], [0, 1, 1], [1, 1, 1]], [[0, 0, 0], [1, 0, 0], [1, 0, 1], [0, 0, 1]],
  [[0, 0, 1], [1, 0, 1], [1, 1, 1], [0, 1, 1]], [[0, 1, 0], [1, 1, 0], [1, 0, 0], [0, 0, 0]]];
const at = (x, y, z) => (x + 1024) * 4194304 + (y + 1024) * 2048 + (z + 1024);

// Vox: a cloud of coloured voxels. Colours can carry a fourth number (0 to 1) that a shader reads.
export class Vox {
  constructor() { this.m = new Map(); }
  set(x, y, z, c) { this.m.set(at(x, y, z), [x, y, z, c]); return this; }
  has(x, y, z) { return this.m.has(at(x, y, z)); }
  box(x0, x1, y0, y1, z0, z1, c) {
    for (let x = x0; x < x1; x++) for (let y = y0; y < y1; y++) for (let z = z0; z < z1; z++) {
      if (x > x0 && x < x1 - 1 && y > y0 && y < y1 - 1 && z > z0 && z < z1 - 1) continue;
      this.set(x, y, z, typeof c === 'function' ? c(x, y, z) : c);
    }
    return this;
  }
  // Push a sprite back from y0 to y1. Its bottom row lands on height z.
  extrude(sprite, dx, y0, y1, zTop) { for (const [x, y, c] of sprite.m.values()) for (let k = y0; k < y1; k++) this.set(x + dx, k, zTop - y, c); return this; }
  // Round a sprite: the middle of each run is thick and its ends are thin.
  revolve(sprite, dx, dy, zTop, max) {
    const rows = new Map(); for (const [x, y, c] of sprite.m.values()) { if (!rows.has(y)) rows.set(y, []); rows.get(y).push([x, c]); }
    for (const [y, r] of rows) { r.sort((a, b) => a[0] - b[0]); let s = 0; for (let i = 1; i <= r.length; i++) if (i === r.length || r[i][0] !== r[i - 1][0] + 1) { const L = i - s; for (let k = s; k < i; k++) { const o = k - s + 0.5 - L / 2, t = Math.max(1, Math.min(max, Math.round(Math.sqrt(Math.max(0, L * L / 4 - o * o))))); for (let q = -t; q < t; q++) this.set(r[k][0] + dx, q + dy, zTop - y, r[k][1]); } s = i; } }
    return this;
  }
  // Puff a sprite up from its edge, for figures and drops.
  inflate(sprite, dx, dy, zTop, max, slope = 1.2) {
    const d = new Map(); let f = []; const k = (x, y) => `${x},${y}`, N = [[1, 0], [-1, 0], [0, 1], [0, -1]];
    for (const [x, y] of sprite.m.values()) if (N.some(([a, b]) => !sprite.m.has(k(x + a, y + b)))) { f.push([x, y]); d.set(k(x, y), 0); }
    for (let n = 1; f.length; n++) { const g = []; for (const [x, y] of f) for (const [a, b] of N) { const q = k(x + a, y + b); if (sprite.m.has(q) && !d.has(q)) { d.set(q, n); g.push([x + a, y + b]); } } f = g; }
    for (const [x, y, c] of sprite.m.values()) { const t = Math.min(max, 1 + Math.round(d.get(k(x, y)) * slope)); for (let q = -t; q < t; q++) this.set(x + dx, q + dy, zTop - y, c); }
    return this;
  }
  async build(name, mat, { origin = [0, 0, 0], jitter = 0.05, scale = 1 } = {}) {
    const P = [], F = [], Q = []; let n = 0;
    for (const [x, y, z, c] of this.m.values()) {
      const j = 1 + (rand(x + y * 6.03 + z * 2.91) - 0.5) * 2 * jitter, col = [lin(c[0]) * j, lin(c[1]) * j, lin(c[2]) * j, c[3] ?? 1];
      for (let d = 0; d < 6; d++) {
        const v = DIRS[d]; if (this.has(x + v[0], y + v[1], z + v[2])) continue;
        for (const q of QUAD[d]) { P.push((x + q[0]) * U - origin[0], (y + q[1]) * U - origin[1], (z + q[2]) * U - origin[2]); Q.push(...col); }
        F.push(n, n + 1, n + 2, n + 3); n += 4;
      }
    }
    const ob = D.objects.new(name, D.meshes.new(name)); C.scene.collection.objects.link(ob);
    await bulk.mesh_upload({ object: ob.name, positions: new Float32Array(P), face_vertices: new Int32Array(F), face_sizes: new Int32Array(F.length / 4).fill(4), colors: new Float32Array(Q), color_domain: 'CORNER' });
    ob.data.materials.clear(); ob.data.materials.append(mat); ob.location = origin; ob.scale = [scale, scale, scale];
    return ob;
  }
}

const start = name => { const m = D.materials.new(name); m.use_nodes = true; const t = m.node_tree; return [m, t, t.nodes.get('Principled BSDF')]; };
export const paint = (name, rough = 0.55, emit = 0) => {
  const [m, t, b] = start(name), a = t.nodes.new('ShaderNodeVertexColor');
  t.links.new(a.outputs.get('Color'), b.inputs.get('Base Color')); b.inputs.get('Roughness').default_value = rough;
  if (emit) { t.links.new(a.outputs.get('Color'), b.inputs.get('Emission Color')); b.inputs.get('Emission Strength').default_value = emit; }
  return m;
};
// A number that changes with time lives on the scene, and shaders read it. So each shader compiles once.
export const dial = (t, name) => { const n = t.nodes.new('ShaderNodeAttribute'); n.attribute_type = 'VIEW_LAYER'; n.attribute_name = name; return n.outputs.get('Fac'); };
export const math = (t, op, a, b, c) => { const n = t.nodes.new('ShaderNodeMath'); n.operation = op; [a, b, c].forEach((v, i) => { if (v === undefined) return; if (typeof v === 'number') n.inputs[i].default_value = v; else t.links.new(v, n.inputs[i]); }); return n.outputs.get('Value'); };
// A lamp of one colour. `power` is a number or the name of a dial.
export const glow = (name, rgb, power) => {
  const [m, t, b] = start(name), c = [...rgb.map(lin), 1];
  b.inputs.get('Base Color').default_value = c; b.inputs.get('Emission Color').default_value = c;
  if (typeof power === 'number') b.inputs.get('Emission Strength').default_value = power; else t.links.new(dial(t, power), b.inputs.get('Emission Strength'));
  return m;
};
// Blood that comes and goes. Each voxel carries its place on the way (0 to 1) and turns red when the dial `level` passes it.
// `lit` is the light of the full part: a number or a dial. `wave` sends heartbeats along the way.
export const flow = (name, level, { empty = [150, 134, 166], lit = 0.4, dim = 0.1, wave = false, rough = 0.16 } = {}) => {
  const [m, t, b] = start(name), a = t.nodes.new('ShaderNodeVertexColor'), mixer = t.nodes.new('ShaderNodeMix'); mixer.data_type = 'RGBA';
  const place = a.outputs.get('Alpha'), full = math(t, 'LESS_THAN', place, dial(t, level)); t.links.new(full, mixer.inputs.get('Factor'));
  const inputs = [...mixer.inputs].filter(s => s.type === 'RGBA'), out = [...mixer.outputs].find(s => s.type === 'RGBA');
  inputs[0].default_value = [...empty.map(lin), 1]; t.links.new(a.outputs.get('Color'), inputs[1]);
  t.links.new(out, b.inputs.get('Base Color')); t.links.new(out, b.inputs.get('Emission Color'));
  let power = math(t, 'ADD', math(t, 'MULTIPLY', full, typeof lit === 'number' ? lit : dial(t, lit)), math(t, 'MULTIPLY', math(t, 'SUBTRACT', 1, full), dim));
  if (wave) power = math(t, 'ADD', power, math(t, 'MULTIPLY', math(t, 'MULTIPLY', full, math(t, 'LESS_THAN', math(t, 'FRACT', math(t, 'SUBTRACT', math(t, 'MULTIPLY', place, 3), dial(t, 'pulse'))), 0.2)), 1.5));
  t.links.new(power, b.inputs.get('Emission Strength')); b.inputs.get('Roughness').default_value = rough;
  return m;
};
export const node = start;

export const aim = (ob, to) => { ob.rotation_euler = Vector(to).sub(ob.location).to_track_quat('-Z', 'Y').to_euler(); };
export const light = (type, name, loc, energy, rgb, to, extra = {}) => {
  const l = D.lights.new(name, type); l.energy = energy; l.color = rgb; Object.assign(l, extra);
  const o = D.objects.new(name, l); C.scene.collection.objects.link(o); o.location = loc; if (to) { C.view_layer.update(); aim(o, to); }
  return o;
};
// Write one value for each frame. Pixels do not ease, so the keys hold.
export const track = (ob, prop, last, fn, step = 1) => { for (let f = 1; f <= last; f += step) { ob[prop] = fn(f); ob.keyframe_insert(prop, { frame: f }); } };
export const turn = (name, last, fn) => { const s = C.scene; s[name] = 0.5; let was; for (let f = 1; f <= last; f++) { const v = Math.round(fn(f) * 500) / 500 + 0.00001; if (v === was && f < last) continue; if (was !== undefined && f > 1) { s[name] = was; s.keyframe_insert(`["${name}"]`, { frame: f - 1 }); } s[name] = v; s.keyframe_insert(`["${name}"]`, { frame: f }); was = v; } };
export const show = (ob, ranges) => { ob.hide_render = true; ob.keyframe_insert('hide_render', { frame: 0 }); for (const [a, b] of ranges) { ob.hide_render = false; ob.keyframe_insert('hide_render', { frame: a }); if (b !== undefined) { ob.hide_render = true; ob.keyframe_insert('hide_render', { frame: b }); } } };
export const bloom = (threshold, strength, size = 0.6) => {
  const g = D.node_groups.new('Bloom', 'CompositorNodeTree'); g.interface.new_socket({ name: 'Image', in_out: 'OUTPUT', socket_type: 'NodeSocketColor' });
  const r = g.nodes.new('CompositorNodeRLayers'), l = g.nodes.new('CompositorNodeGlare'), o = g.nodes.new('NodeGroupOutput');
  l.inputs.get('Type').default_value = 'Bloom'; l.inputs.get('Threshold').default_value = threshold; l.inputs.get('Strength').default_value = strength; l.inputs.get('Size').default_value = size;
  g.links.new(r.outputs.get('Image'), l.inputs.get('Image')); g.links.new(l.outputs.get('Image'), o.inputs.get('Image')); C.scene.compositing_node_group = g;
};
