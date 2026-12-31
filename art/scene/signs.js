// signs.js: the small signs of the blood drive. International law protects the red cross, and a small drop
// turns into one when its tip is short or disappears in its background. So every small sign goes through stamp().
export const DROP = ['..X..', '..X..', '.XXX.', '.XXX.', 'XHXXX', 'XHXXX', 'XXXXX', '.XXX.'];

const cells = rows => rows.flatMap((r, y) => [...r].flatMap((q, x) => q === '.' ? [] : [[x, y, q]]));
const far = (a, b) => !a || !b || Math.hypot(...a.map((v, i) => v - b[i])) >= 90;

// How much a sign looks like itself after half a turn: 1 for a cross or a disc, less for a drop.
export const halfTurn = rows => {
  const c = cells(rows), xs = c.map(p => p[0]), ys = c.map(p => p[1]), X = Math.min(...xs) + Math.max(...xs), Y = Math.min(...ys) + Math.max(...ys);
  const has = new Set(c.map(([x, y]) => `${x},${y}`)), same = c.filter(([x, y]) => has.has(`${X - x},${Y - y}`)).length;
  return same / (2 * c.length - same);
};

// Says why a sign does not read as a drop on its ground, or returns nothing. `ground(x, y)` is the color under it.
export const fault = (rows, colors, ground) => {
  if (rows[0].replaceAll('.', '').length > 1) return 'it has no tip';
  if (halfTurn(rows) > 0.5) return 'it looks like a cross';
  if (cells(rows).some(([x, y, q]) => q === 'X' && !far(colors.X, ground(x, y)))) return 'a part of it disappears in the background';
};

export const stamp = (sprite, x, y, colors, rows = DROP) => {
  const why = fault(rows, colors, (i, j) => sprite.get(x + i, y + j));
  if (why) throw new Error(`The drop at ${x}, ${y} is not a clear drop: ${why}.`);
  return sprite.rows(x, y, rows, colors);
};
