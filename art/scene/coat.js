// coat.js: turns the wine-red jacket of Mono into the white coat of a blood drive. Every other color stays.
export const coat = ([r, g, b]) => {
  const max = Math.max(r, g, b), strong = max ? (max - Math.min(r, g, b)) / max : 0;
  if (!(r > 58 && strong > 0.52 && b > g && r > b * 1.25)) return [r, g, b];
  const k = Math.min(1, (r - 58) / 88) ** 0.7;
  return [142 + 108 * k, 128 + 114 * k, 156 + 74 * k].map(Math.round);
};
export const COAT_ROWS = [28, 61];
