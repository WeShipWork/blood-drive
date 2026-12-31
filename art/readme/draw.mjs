// draw.mjs: draws the small pictures of the README: demo.svg, demo-small.svg, tube.svg and mono.svg.
// They are plain SVG with CSS. With reduced motion, each one shows its last moment.
import { readFileSync, writeFileSync } from 'node:fs';
import { coat, COAT_ROWS } from '../scene/coat.js';
import { DROP } from '../scene/signs.js';
const here = new URL('.', import.meta.url).pathname;
const glyphs = JSON.parse(readFileSync(`${here}../scene/glyphs.json`, 'utf8')), art = JSON.parse(readFileSync(`${here}../cursor/drop.json`, 'utf8'));
const C = { deep: '#120c1c', panel: '#221830', line: '#6a5592', desk: '#2c2656', dot: '#38306a', bone: '#f6ecd9', muted: '#b9aed0', amber: '#f2a33c', green: '#79ffb9', red: '#d30a1e', soft: '#ff7a70', ink: '#211429', paper: '#f4e4c8', white: '#fffaf0', grey: '#968aa0', faint: '#cdb8b0', ok: '#28966a' };
const esc = s => s.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('"', '&quot;');

const width = (t, s) => { let w = 0; for (const c of t) w += c === ' ' ? 4 : glyphs[c][0].length + 1; return (w - 1) * s; };
const pix = (t, x, y, s, fill, extra = '') => { let d = ''; for (const c of t) { if (c === ' ') { x += 4 * s; continue; } glyphs[c].forEach((r, j) => { for (let i = 0; i < r.length; i++) { if (r[i] !== '#') continue; let k = i; while (r[k] === '#') k++; d += `M${x + i * s} ${y + j * s}h${(k - i) * s}v${s}h-${(k - i) * s}z`; i = k; } }); x += (glyphs[c][0].length + 1) * s; } return `<path ${extra} fill="${fill}" d="${d}"/>`; };
const box = (x, y, w, h, fill, extra = '') => `<path ${extra} fill="${fill}" d="M${x} ${y}h${w}v${h}h-${w}z"/>`;
// A frame with stepped corners, as everywhere in the Workshop.
const frame = (x, y, w, h, fill, line, k = 4) => box(x + 2 * k, y, w - 4 * k, h, line) + box(x + k, y + k, w - 2 * k, h - 2 * k, line) + box(x, y + 2 * k, w, h - 4 * k, line) + box(x + 2 * k, y + k, w - 4 * k, h - 2 * k, fill) + box(x + k, y + 2 * k, w - 2 * k, h - 4 * k, fill);
const text = (t, x, y, size, fill, extra = '') => `<text ${extra} x="${x}" y="${y}" font-size="${size}" fill="${fill}" textLength="${+(t.length * size * 0.6).toFixed(1)}" lengthAdjust="spacingAndGlyphs" xml:space="preserve">${esc(t)}</text>`;
const paint = name => art.colors[name].slice(0, 7);
const drop = `<g class="v" transform="rotate(${art.states.idle.pose.angle})">${art.body.filter(l => !l.blur).map(l => `<path d="${art.shapes[l.shape].map(([k, ...n]) => k + n.join(' ')).join('')}" ${l.fill ? `fill="${paint(l.fill)}"` : `fill="none" stroke="${paint(l.stroke)}" stroke-width="${l.width}"`}/>`).join('')}</g>`;
const doc = (w, h, title, desc, css, body) => `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${w} ${h}" width="${w}" height="${h}" role="img" aria-labelledby="t d"><title id="t">${esc(title)}</title><desc id="d">${esc(desc)}</desc><style>text{font-family:ui-monospace,SFMono-Regular,Menlo,Consolas,'DejaVu Sans Mono',monospace}path{shape-rendering:crispEdges}.v path{shape-rendering:geometricPrecision}${css}</style>${body}</svg>\n`;

const TIME = 15, pc = s => `${+(s / TIME * 100).toFixed(2)}%`;
const film = () => {
  let n = 0, css = ''; const keep = [];
  return {
    // Shows something from second a to second b. `last` keeps it in the still picture.
    show(a, b = TIME, last = b === TIME) { const id = `s${n++}`; css += `@keyframes ${id}{0%,${pc(a)}{opacity:0}${pc(a + 0.01)},${pc(b - 0.02)}{opacity:1}${pc(b)},100%{opacity:0}}.${id}{opacity:0;animation:${id} ${TIME}s linear infinite}`; if (last) keep.push(id); return `class="${id}"`; },
    // Uncovers a line of text letter by letter.
    type(a, b, w, steps) { const id = `t${n++}`; css += `@keyframes ${id}{0%{transform:none;animation-timing-function:step-end}${pc(a)}{transform:none;opacity:1;animation-timing-function:steps(${steps})}${pc(b)}{transform:translateX(${w}px);opacity:1}${pc(b + 0.02)},100%{transform:translateX(${w}px);opacity:0}}.${id}{animation:${id} ${TIME}s infinite}`; return `class="${id} cover"`; },
    // Moves something through stops: [second, x, y].
    walk(stops) { const id = `w${n++}`; css += `@keyframes ${id}{${stops.map(([t, x, y]) => `${pc(t)}{transform:translate(${x}px,${y}px)}`).join('')}100%{transform:translate(${stops.at(-1)[1]}px,${stops.at(-1)[2]}px)}}.${id}{transform:translate(${stops.at(-1)[1]}px,${stops.at(-1)[2]}px);animation:${id} ${TIME}s cubic-bezier(.4,0,.2,1) infinite}`; return `class="${id}"`; },
    css: () => `${css}@media (prefers-reduced-motion:reduce){*{animation:none!important}${keep.map(k => `.${k}`).join(',')}{opacity:1}.cover{display:none}}`,
  };
};

const demo = small => {
  const f = film(), W = small ? 480 : 1000, H = small ? 700 : 400;
  // ---- the agent
  const lw = small ? 480 : 508, lh = small ? 340 : 400, fs = small ? 16.5 : 17.5, ch = fs * 0.6, gap = small ? 26 : 31, x0 = 24, y0 = small ? 74 : 80;
  const at = i => y0 + i * gap;
  const cmd = (i, s, a, b, color = C.bone) => `<g ${f.show(a)}>${text(s, x0, at(i), fs, color)}<g ${f.type(a, b, s.length * ch, s.length)}>${box(x0, at(i) - fs, s.length * ch + 6, fs * 1.4, C.deep)}${box(x0, at(i) - fs * 0.85, ch, fs * 1.1, C.soft)}</g></g>`;
  let b = `<defs><clipPath id="k"><path d="M8 8H${lw - 8}V${lh - 8}H8z"/></clipPath></defs>${frame(0, 0, lw, lh, C.deep, C.line)}${box(8, 8, lw - 16, 34, C.panel)}${pix('THE AGENT', (lw - width('THE AGENT', 2)) / 2, 18, 2, C.muted)}<g clip-path="url(#k)">`;
  b += cmd(0, 'computer {}', 0.5, 1.1) + text('0  text field  Name', x0, at(1), fs, C.muted, f.show(1.6)) + text('1  tick box    Donor', x0, at(2), fs, C.muted, f.show(1.7)) + text('2  button      Save', x0, at(3), fs, C.muted, f.show(1.8));
  b += cmd(4.4, 'computer {"view":1,"actions":[', 3.2, 4.2) + cmd(5.4, ' {"set":{"row":0,"value":"Ada"}},', 4.2, 5.2) + cmd(6.4, ' {"click":{"row":1}},', 5.2, 5.8) + cmd(7.4, ' {"click":{"row":2}}]}', 5.8, 6.4);
  [8.6, 10, 11.4].forEach((t, i) => { b += text('confirmed', x0 + i * 11 * ch, at(8.8), fs, C.green, f.show(t)); });
  b += '</g>';

  // ---- the person's desktop
  const ox = small ? 0 : 520, oy = small ? 352 : 0, dw = 480, dh = small ? 348 : 400, px = x => ox + x, py = y => oy + y + (small ? 0 : 22);
  b += frame(ox, oy, dw, dh, C.desk, C.line); for (let y = 56; y < dh - 12; y += 16) b += box(ox + 14 + (y % 32 ? 0 : 16), oy + y, 4, 4, C.dot) + [...Array(13)].map((_, i) => box(ox + 46 + i * 32 + (y % 32 ? 0 : 16), oy + y, 4, 4, C.dot)).join('');
  b += box(ox + 8, oy + 8, dw - 16, 34, C.panel) + pix('YOUR DESKTOP', ox + (dw - width('YOUR DESKTOP', 2)) / 2, oy + 18, 2, C.muted);
  const win = (x, y, w, h, bar) => box(px(x + 6), py(y + 6), w, h, C.ink) + box(px(x), py(y), w, h, C.ink) + box(px(x + 4), py(y + 4), w - 8, 20, bar) + box(px(x + 4), py(y + 28), w - 8, h - 32, C.paper) + box(px(x + 10), py(y + 10), 8, 8, C.paper) + box(px(x + 22), py(y + 10), 8, 8, C.paper);
  const set = 7.9, tick = 9.3, save = 10.7;
  // The agent's window is behind.
  b += win(22, 62, 250, 246, C.red) + pix('NAME', px(42), py(104), 2, C.ink) + box(px(42), py(126), 170, 40, C.ink) + box(px(46), py(130), 162, 32, C.white) + pix('ADA', px(54), py(136), 3, C.ink, f.show(set + 0.3));
  b += box(px(42), py(184), 34, 34, C.ink) + box(px(46), py(188), 26, 26, C.white) + `<g ${f.show(tick)}>${box(px(46), py(188), 26, 26, C.ok)}${[[50, 200], [54, 204], [58, 200], [62, 196], [66, 192]].map(([x, y]) => box(px(x), py(y), 4, 8, C.white)).join('')}</g>` + pix('DONOR', px(90), py(194), 2, C.ink);
  b += box(px(46), py(242), 118, 46, C.ink) + box(px(42), py(238), 118, 46, C.ink) + box(px(46), py(242), 110, 38, C.red) + pix('SAVE', px(101 - width('SAVE', 3) / 2), py(251), 3, C.white) + `<g ${f.show(save)}>${box(px(46), py(242), 110, 38, C.ok)}${pix('SAVED', px(101 - width('SAVED', 3) / 2), py(251), 3, C.white)}</g>`;
  // The person's window is in front, and the person writes on.
  b += win(226, 92, 236, 184, C.grey);
  ['Dear team,', 'the cake is', 'in the lab.', 'Take two.'].forEach((s, i) => { const a = 0.8 + i * 3.2, z = a + 2.7, q = 17, w = s.length * q * 0.6, y = py(148 + i * 28); b += `<g ${f.show(a - 0.1)}>${text(s, px(244), y, q, C.ink)}<g ${f.type(a, z, w, s.length)}>${box(px(244), y - 15, w + 2, 22, C.paper)}${box(px(244), y - 14, 3, 19, C.ink)}</g></g>`; });
  const arrow = ['X.......', 'XX......', 'XOX.....', 'XOOX....', 'XOOOX...', 'XOOOOX..', 'XOOOOOX.', 'XOOOXXXX', 'XOXOX...', 'XX.XOX..', 'X..XOX..', '....X...'];
  arrow.forEach((r, j) => [...r].forEach((q, i) => { if (q !== '.') b += box(px(414 + i * 3), py(176 + j * 3), 3, 3, q === 'X' ? C.ink : C.white); }));
  // The drop works alone.
  const p = (x, y) => [px(x), py(y)];
  b += `<g ${f.walk([[0, ...p(190, 296)], [6.8, ...p(190, 296)], [set - 0.1, ...p(118, 150)], [set + 0.7, ...p(118, 150)], [tick - 0.1, ...p(62, 206)], [tick + 0.5, ...p(62, 206)], [save - 0.1, ...p(154, 276)]])}><g transform="scale(1.7)">${drop}</g></g>`;
  for (const [t, x, y] of [[set, 118, 150], [tick, 62, 206], [save, 154, 276]]) b += `<g ${f.show(t, t + 0.25, false)} fill="none" stroke="${C.red}" stroke-width="4"><circle cx="${px(x)}" cy="${py(y)}" r="20"/></g>`;
  return doc(W, H, 'One turn of an agent', 'On the left, the agent asks for the controls of a window, then sends three actions in one call. On the right, a drop of blood fills in a name, sets a tick and saves in a window that lies behind. In front, the person writes on, and their pointer does not move.', f.css(), b);
};
writeFileSync(`${here}demo.svg`, demo(false)); writeFileSync(`${here}demo-small.svg`, demo(true));

// ---- the tube that runs between two sections; a clamp in the middle lets one drop fall. The drop hangs clear of the
// clamp, because a drop with a hidden tip is a red cross
{
  const y = 22, css = '@keyframes r{to{stroke-dashoffset:-250}}.r{stroke-dasharray:36 214;animation:r 2.4s linear infinite}@keyframes d{0%,20%{transform:none;opacity:1}70%{transform:translateY(28px);opacity:1}71%,100%{transform:translateY(28px);opacity:0}}.d{animation:d 2.4s steps(12) infinite}@media (prefers-reduced-motion:reduce){*{animation:none!important}}';
  const D = DROP.flatMap((r, j) => [...r].map((q, i) => q !== '.' ? `M${490 + i * 4} ${y + 14 + j * 4}h4v4h-4z` : '')).join('');
  writeFileSync(`${here}tube.svg`, doc(1000, 96, 'A tube of blood', '', css, `<path fill="none" stroke="#8a7ba6" stroke-width="14" d="M0 ${y}H1000"/><path fill="none" stroke="#a5081c" stroke-width="8" d="M0 ${y}H1000"/><path class="r" fill="none" stroke="#ff5a4e" stroke-width="8" d="M0 ${y}H1000"/><path class="d" fill="#d30a1e" d="${D}"/>${box(478, y - 14, 44, 28, '#33203f')}${box(482, y - 10, 36, 20, '#6f8f9c')}${box(490, y - 4, 20, 8, '#c5dcdc')}`));
}

// ---- Mono, from the head to the pocket
{
  const { idle } = JSON.parse(readFileSync(`${here}../scene/mono.json`, 'utf8')), by = new Map(), hex = h => [0, 2, 4].map(i => parseInt(h.slice(i, i + 2), 16));
  const color = (h, y) => { const c = y >= COAT_ROWS[0] && y <= COAT_ROWS[1] ? coat(hex(h)) : hex(h); return `#${c.map(v => Math.min(15, Math.round(v / 17)).toString(16)).join('')}`; };
  idle.rows.slice(0, 50).forEach((row, y) => { const c = row.split(' ').map(h => h === '.' ? '' : color(h, y)); for (let x = 0; x < c.length;) { let e = x + 1; while (c[e] === c[x]) e++; if (c[x]) by.set(c[x], `${by.get(c[x]) ?? ''}M${x} ${y}h${e - x}v1h-${e - x}z`); x = e; } });
  writeFileSync(`${here}mono.svg`, doc(idle.w, 50, 'Mono', 'Mono, the inspector, in a white coat with a clipboard and a magnifying glass.', '', [...by].map(([c, d]) => `<path fill="${c}" d="${d}"/>`).join('')));
}
