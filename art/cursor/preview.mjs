// preview.mjs [out.svg]: draws the sheet of the drop from drop.json, and stops when faults() finds one.
// To make preview.png: CHROME --headless --window-size=1600,900 --screenshot=preview.png preview.svg
import { readFileSync, writeFileSync } from 'node:fs';
import { faults, pose, ring, tail } from './drop.mjs';
const here = new URL('.', import.meta.url).pathname, art = JSON.parse(readFileSync(process.argv[3] ?? `${here}drop.json`, 'utf8'));
const glyphs = JSON.parse(readFileSync(`${here}../scene/glyphs.json`, 'utf8'));
const wrong = faults(art);
if (wrong.length) { console.error(wrong.join('\n')); process.exit(1); }
const { shapes, colors, body, states } = art, still = { angle: 0, length: 1, breadth: 1 };

const paint = (l, c = colors[l.fill ?? l.stroke]) => { const o = c.length === 9 ? parseInt(c.slice(7), 16) / 255 : 1, h = c.slice(0, 7); return l.fill ? `fill="${h}" fill-opacity="${o}"` : `fill="none" stroke="${h}" stroke-opacity="${o}" stroke-width="${l.width}" stroke-linejoin="round"`; };
const layer = (l, p = still) => `<path d="${pose(shapes[l.shape], p).map(([k, ...n]) => k + n.map(v => +v.toFixed(3)).join(' ')).join('')}"${l.offset ? ` transform="translate(${l.offset})"` : ''}${l.blur ? ` style="filter:blur(${l.blur / 2}px)"` : ''} ${paint(l)}/>`;
const drop = (name, under = '') => { const s = states[name]; return `<g>${under}${(s.marks ?? []).map(l => layer(l)).join('')}${body.map(l => layer(l, s.pose)).join('')}</g>`; };
const ripple = t => { const r = states.pressing.ripple, q = ring(r, t); return `<g opacity="${q.opacity}">${r.strokes.map(l => layer({ ...l, shape: r.shape }, { angle: 0, length: q.radius, breadth: q.radius })).join('')}</g>`; };
// The trail of a drop that moves up and to the left. The speed is in points per millisecond.
const trail = (vx, vy) => { const { drops, ...l } = states.moving.trail, [x, y] = tail(art, states.moving.pose); return drops.map(d => `<circle cx="${x - vx * d.lag}" cy="${y - vy * d.lag}" r="${d.radius + l.width / 2}" fill="${colors[l.fill]}" stroke="${colors[l.stroke]}" stroke-width="${l.width}" opacity="${d.opacity}"/>`).join(''); };
const pictures = { idle: () => drop('idle'), moving: () => drop('moving', trail(-0.055, -0.045)), pressing: () => drop('pressing', ripple(0.35)), typing: () => drop('typing') };

// ---- the sheet
const W = 1600, H = 900, word = (s, x, y, k, c) => { let o = ''; for (const ch of s.toUpperCase()) { if (ch === ' ') { x += 4 * k; continue; } const g = glyphs[ch]; g.forEach((r, j) => [...r].forEach((q, i) => { if (q === '#') o += `<rect x="${x + i * k}" y="${y + j * k}" width="${k}" height="${k}"/>`; })); x += (g[0].length + 1) * k; } return `<g fill="${c}" shape-rendering="crispEdges">${o}</g>`; };
const sample = { light: ['#F4E4C8', '#FFFAF0', '#C9B2A6', '#211429'], dark: ['#1B1428', '#2B2140', '#54416F', '#F4E4C8'] };
let out = '';
Object.entries(sample).forEach(([tone, [ground, card, line, ink]], row) => {
  out += `<rect y="${row * 450}" width="${W}" height="450" fill="${ground}"/>`;
  Object.keys(states).forEach((name, i) => {
    const x = 40 + i * 390, y = row * 450 + 40, at = (dx, dy, k, s) => `<g transform="translate(${x + dx} ${y + dy}) scale(${k})">${s}</g>`;
    out += `<rect x="${x}" y="${y}" width="350" height="370" fill="${card}"/><g fill="${line}"><rect x="${x}" y="${y + 52}" width="350" height="2"/></g>${word(name, x + 20, y + 18, 3, ink)}`;
    out += at(108, 186, 6.2, `<path d="M-14 0H-5M0 -14V-5" stroke="${line}" stroke-width=".35"/>${pictures[name]()}<circle r=".8" fill="none" stroke="${name === 'typing' ? ink : '#1677FF'}" stroke-width=".35"/>`);
    out += `<g fill="${line}"><rect x="${x + 262}" y="${y + 90}" width="60" height="6"/><rect x="${x + 262}" y="${y + 106}" width="44" height="6"/><rect x="${x + 262}" y="${y + 200}" width="60" height="6"/><rect x="${x + 262}" y="${y + 216}" width="44" height="6"/></g>`;
    out += at(286, 110, 1, pictures[name]()) + at(282, 222, 2, pictures[name]()) + word('1:1', x + 300, y + 146, 1, ink) + word('2:1', x + 300, y + 292, 1, ink);
  });
});
writeFileSync(process.argv[2] ?? `${here}preview.svg`, `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}" viewBox="0 0 ${W} ${H}">${out}</svg>\n`);
console.log(`drop.json is sound: ${Object.keys(states).join(', ')}`);
