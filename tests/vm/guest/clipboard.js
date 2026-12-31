// Fills or reads the clipboard, as a program of its own that knows neither driver. For a test machine.
//   osascript -l JavaScript clipboard.js set FILE    FILE holds {"text": "...", "types": ["..."], "file": "/path", "image": "/path"}
//   osascript -l JavaScript clipboard.js             prints what the clipboard holds
ObjC.import("AppKit");
const TEXT = "public.utf8-plain-text";

function fill(board, want) {
  board.clearContents;
  if ("file" in want) board.writeObjects($.NSArray.arrayWithObject($.NSURL.fileURLWithPath(want.file)));
  if ("image" in want) board.setDataForType($.NSData.dataWithContentsOfFile(want.image), "public.png");
  if ("text" in want) board.setStringForType($(want.text), TEXT);
  for (const type of want.types || []) board.setStringForType($(""), type);
}

function holds(board) {
  const out = { types: (ObjC.deepUnwrap(board.types) || []).sort(), text: null, file: null, image: null };
  const text = board.stringForType(TEXT);
  if (!text.isNil()) out.text = text.js;
  const url = board.stringForType("public.file-url");
  if (!url.isNil()) out.file = $.NSURL.URLWithString(url).path.js.normalize("NFC");  // macOS takes some letters apart in a path.
  const data = board.dataForType("public.png");
  if (!data.isNil()) {
    const picture = $.NSBitmapImageRep.imageRepWithData(data);
    let color = picture.colorAtXY(1, 1);
    // A gray picture has no red part. 0 is the gray model.
    if (Number(color.colorSpace.colorSpaceModel) === 0) color = color.colorUsingColorSpace($.NSColorSpace.sRGBColorSpace);
    const part = (n) => Math.round(n * 255).toString(16).padStart(2, "0");
    out.image = { width: Number(picture.pixelsWide), height: Number(picture.pixelsHigh), color: "#" + part(color.redComponent) + part(color.greenComponent) + part(color.blueComponent) };
  }
  return out;
}

function run(words) {
  const board = $.NSPasteboard.generalPasteboard;
  if (words[0] === "set") fill(board, JSON.parse($.NSString.stringWithContentsOfFileEncodingError(words[1], $.NSUTF8StringEncoding, null).js));
  return JSON.stringify(holds(board));
}
