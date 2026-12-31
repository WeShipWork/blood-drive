import glyphs from "./glyphs.json";

const shapes = glyphs as Record<string, string[]>;

/** Draws words in pixel letters, five wide and seven high, as one SVG path. */
export function sign(words: string): { width: number; path: string } {
  let x = 0;
  let path = "";
  for (const letter of words.toUpperCase()) {
    if (letter === " ") {
      x += 4;
      continue;
    }
    const shape = shapes[letter];
    if (!shape) throw new Error(`glyphs.json has no letter ${letter}, in the sign ${words}`);
    shape.forEach((row, y) => {
      for (const run of row.matchAll(/#+/g)) path += `M${x + run.index} ${y}h${run[0].length}v1h-${run[0].length}z`;
    });
    x += shape[0].length + 1;
  }
  return { width: x - 1, path };
}
