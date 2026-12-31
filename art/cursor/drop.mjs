// drop.mjs: the rules of drop.json, as art/README.md explains them. preview.mjs draws with these functions, and
// faults() names everything in a drop.json that a driver could not draw.
const STATES = ['idle', 'moving', 'pressing', 'typing'], STEPS = { M: 2, L: 2, C: 6, Z: 0 };

// Stretches, then turns, the points of a path. Line widths, offsets and blurs stay as they are.
export const pose = (steps, { angle, length, breadth }) => {
  const a = angle * Math.PI / 180, turn = (x, y) => [x * breadth * Math.cos(a) - y * length * Math.sin(a), x * breadth * Math.sin(a) + y * length * Math.cos(a)];
  return steps.map(([k, ...n]) => [k, ...Array.from({ length: n.length / 2 }, (_, i) => turn(n[2 * i], n[2 * i + 1])).flat()]);
};
// The bottom of the drop. The drops of the trail follow it.
export const tail = (art, p) => pose([['M', 0, Math.max(...art.shapes.drop.flatMap(([, ...n]) => n.filter((_, i) => i % 2)))]], p)[0].slice(1);
// The ring of a press after the share t (0 to 1) of its duration.
export const ring = (r, t) => ({ radius: r.from + (r.to - r.from) * (1 - (1 - t) ** 3), opacity: 1 - t });

export const faults = art => {
  const out = [], say = s => { out.push(s); }, number = v => typeof v === 'number' && Number.isFinite(v), pair = v => Array.isArray(v) && v.length === 2 && v.every(number);
  // `form` maps each member to its check. A `?` marks a member that may be absent. Every other member is a fault.
  const form = (v, where, parts) => {
    if (!v || typeof v !== 'object') { say(`${where} is missing`); return false; }
    let good = true;
    for (const [k, ok] of Object.entries(parts)) {
      const name = k.replace('?', '');
      if (v[name] === undefined ? !k.endsWith('?') : !ok(v[name])) { say(`${where}.${name} is ${v[name] === undefined ? 'missing' : 'wrong'}`); good = false; }
    }
    for (const k of Object.keys(v)) if (!(k in parts) && !(`${k}?` in parts)) { say(`${where}.${k} has no meaning`); good = false; }
    return good;
  };
  const text = v => typeof v === 'string', above = v => number(v) && v > 0, share = v => above(v) && v <= 1, list = v => Array.isArray(v) && v.length > 0, object = v => v && typeof v === 'object';
  const color = v => v in art.colors, shape = v => v in art.shapes;
  if (!form(art, 'drop.json', { name: text, version: v => v === 1, units: text, hotspot: pair, bounds: v => Array.isArray(v) && v.length === 4 && v.every(number), colors: object, shapes: object, body: list, states: object })) return out;

  for (const [k, v] of Object.entries(art.colors)) if (!/^#([0-9A-F]{6}|[0-9A-F]{8})$/i.test(v)) say(`the color ${k} is wrong`);
  for (const [k, steps] of Object.entries(art.shapes)) if (!list(steps) || steps[0][0] !== 'M' || steps.some(([s, ...n]) => STEPS[s] !== n.length || !n.every(number))) say(`the shape ${k} is not a path`);
  const layer = (l, where, more = {}) => form(l, where, { 'shape': shape, ...(l.stroke === undefined ? { fill: color } : { stroke: color, width: above }), 'offset?': pair, 'blur?': above, ...more });
  art.body.forEach((l, i) => layer(l, `body ${i}`));
  for (const s of STATES) if (!art.states[s]) say(`the state ${s} is missing`);
  for (const [name, s] of Object.entries(art.states)) {
    if (!STATES.includes(name)) say(`the state ${name} has no meaning`);
    if (!form(s, name, { 'pose': object, 'motion?': object, 'lean?': object, 'trail?': object, 'ripple?': object, 'marks?': list })) continue;
    form(s.pose, `${name}.pose`, { angle: number, length: above, breadth: above });
    if (s.motion && form(s.motion, `${name}.motion`, { period: above, keys: list })) s.motion.keys.forEach(([at, change], i, all) => {
      if (!number(at) || at < 0 || at >= s.motion.period || (i ? at <= all[i - 1][0] : at !== 0)) say(`${name}.motion has a key at the wrong time`);
      form(change, `${name}.motion key ${i}`, { 'length?': above, 'breadth?': above });
    });
    if (s.lean) form(s.lean, `${name}.lean`, { degrees: number, full_speed: above });
    if (s.trail && form(s.trail, `${name}.trail`, { fill: color, stroke: color, width: above, drops: list })) s.trail.drops.forEach((d, i) => form(d, `${name}.trail drop ${i}`, { radius: above, lag: above, opacity: share }));
    if (s.ripple && form(s.ripple, `${name}.ripple`, { shape, from: above, to: above, duration: above, strokes: list })) s.ripple.strokes.forEach((l, i) => form(l, `${name}.ripple stroke ${i}`, { stroke: color, width: above }));
    (s.marks ?? []).forEach((l, i) => { if (layer(l, `${name} mark ${i}`, { 'blink?': object }) && l.blink && form(l.blink, `${name} mark ${i}.blink`, { period: above, on: above }) && l.blink.on >= l.blink.period) say(`${name} mark ${i} never blinks`); });
  }
  if (out.length) return out;

  // Only a sound file can be measured.
  if (String(art.shapes.drop[0]) !== `M,${art.hotspot}` || String(art.hotspot) !== '0,0') say('the drop does not start at the hot spot');
  const [x0, y0, w, h] = art.bounds, reach = l => (l.width ?? 0) / 2 + (l.blur ?? 0);
  const inside = (steps, l, where) => { const [ox, oy] = l.offset ?? [0, 0], r = reach(l); for (const [, ...n] of steps) for (let i = 0; i < n.length; i += 2) if (n[i] + ox - r < x0 || n[i] + ox + r > x0 + w || n[i + 1] + oy - r < y0 || n[i + 1] + oy + r > y0 + h) { say(`${where} leaves the bounds at ${(n[i] + ox).toFixed(1)}, ${(n[i + 1] + oy).toFixed(1)}`); return; } };
  for (const [name, s] of Object.entries(art.states)) {
    const changes = [{}, ...(s.motion?.keys ?? []).map(k => k[1])], d = s.lean?.degrees ?? 0;
    for (const c of changes) for (const lean of d ? [-d, 0, d] : [0]) for (const l of art.body) inside(pose(art.shapes[l.shape], { angle: s.pose.angle + lean, length: s.pose.length * (c.length ?? 1), breadth: s.pose.breadth * (c.breadth ?? 1) }), l, name);
    for (const l of s.marks ?? []) inside(art.shapes[l.shape], l, `a mark of ${name}`);
    if (s.ripple) for (const l of s.ripple.strokes) inside(pose(art.shapes[s.ripple.shape], { angle: 0, length: s.ripple.to, breadth: s.ripple.to }), l, `the ripple of ${name}`);
  }
  return [...new Set(out)];
};
