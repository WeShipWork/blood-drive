# The look of Blood Drive

It is blood donation night at the WeShipWork Workshop. The README shows it as a moving scene, and as a still picture for people who turn motion off.

## Where the pictures are

Pictures other than SVG stay out of git, so a clone stays small. They are in the public bucket `weshipwork-assets`, under `blood-drive/readme/`, and <https://assets.weship.work/blood-drive/readme/> serves them. A name ends with the first 8 letters of the SHA-256 of its file, so a new picture has a new address and nobody sees an old copy. `art/name.sh FILE..` copies files to `dist/assets/` under these names. A maintainer uploads them, and then the link in the README changes. A test refuses a picture in git.

## Change the scene

| File | What it holds |
| --- | --- |
| `scene/story.js` | The timing: when the blood arrives, where the drop goes, when it presses |
| `scene/screen.mjs` | The picture on the old computer, 78 by 50 pixels, one PNG for each frame |
| `scene/set.js` | The room, the van, the computer, the light and the camera |
| `scene/signs.js` | The small drop on the coat and the cool box, and the check that it reads as a drop |
| `scene/anim.js` | The blood, the drop and the light that follows them |
| `scene/kit.js` | The pixel painter, the voxel builder and the materials |
| `scene/encode.mjs`, `scene/loss.mjs` | The last step: making the loop from the frames, and the check that it kept the picture |
| `scene/mono.json`, `scene/coat.js` | Mono, the WeShipWork mascot, and his white coat |

You need [Baku](https://github.com/anomalyco/baku) (`ba`), Node.js, `cwebp`, `webpmux` and `ffmpeg`.

```sh
scene/build.sh          # builds the scene and makes a contact sheet to look at
scene/build.sh all      # renders the 240 frames, then makes both pictures in dist/assets/
scene/build.sh encode   # makes the two files again from frames that are already there
```

Look at the contact sheet before you render all frames. Work files go to `/tmp/blood-drive-art`; set `BUILD` for another folder.

**The sign.** The scene shows a drop, not a red cross: international law protects the red cross as a sign. A small drop turns into a cross when its tip is short or has the color of its background. Paint each small drop with `stamp()` from `scene/signs.js`, which stops the build in both cases.

**The dark part.** `img2webp` leaves old red light on the floor when the light fades, because it skips each small change. So `scene/encode.mjs` makes the loop, and `scene/loss.mjs` compares each picture with its clean frame and stops the build when one shows damage.

## The drop

`cursor/drop.json` is the agent's cursor as numbers, so the driver can draw it with no image file. [This picture](https://assets.weship.work/blood-drive/readme/cursor-ce38987e.png) shows it. `cursor/drop.mjs` holds the same rules as code.

Lengths are points, x goes right and y goes down. Angles are degrees, clockwise. Times are milliseconds. The tip of the drop is the hot spot, at 0, 0.

**Shapes.** `shapes` holds paths. `M` moves, `L` draws a line, `C` draws a cubic curve, `Z` closes.

**Layers.** `body` lists the layers of the drop, from back to front. `marks` are layers too.

| Member | Meaning |
| --- | --- |
| `shape` | The path |
| `fill` | Fill the path with this color |
| `stroke`, `width` | Or draw a line along the path. Half of the width lies on each side, with round joins |
| `offset` | Move this layer by x, y |
| `blur` | Make this layer soft. As in CSS, the standard deviation of the blur is half of the number |

Colors are `#RRGGBB`, or `#RRGGBBAA` with the opacity at the end.

**Pose.** Apply the pose to the points of each path in `body`, before you draw: multiply x by `breadth` and y by `length`, then turn around 0, 0 by `angle`. So the hot spot never moves. The pose does not change `width`, `offset` or `blur`: the outline is always as wide as the number says, and the shadow always falls straight down.

**States.** The driver shows one state at a time. A change of state takes effect at once.

| State | Member | Meaning |
| --- | --- | --- |
| `idle` | `motion` | A heartbeat. Each key is `[time, change]`, and a change multiplies the pose. Go in straight lines from key to key, hold the last one, and start again after `period` |
| `moving` | `lean` | Add to `angle`: `degrees` × horizontal speed ÷ `full_speed`, at most `degrees`. The speed is in points per second and positive to the right. So the drop hangs behind its tip |
| `moving` | `trail` | Small round drops, drawn before the body. The center of each one is where the bottom of the drop was `lag` ago. The bottom is the lowest point of the shape `drop`, after the pose. `fill` colors the circle of `radius`, and `stroke` draws a ring of `width` around it, on the outside. `opacity` is for both |
| `pressing` | `ripple` | A ring around the tip, drawn before the body. Multiply the points of `shape` by the radius, and draw each of `strokes` with its own width. After the share t of `duration`, the radius is `from` + (`to` − `from`) × (1 − (1 − t)³), and the opacity is 1 − t |
| `typing` | `marks` | The caret, drawn before the body and without a pose. The drop hangs under it. A layer with `blink` shows for the first `on` milliseconds of each `period`. The light bar behind it does not blink |

**Bounds.** `bounds` is `[x, y, width, height]` around the tip. Every state fits in it with its shadow, except the trail.

With reduced motion, draw the pose only: no heartbeat, lean, trail, ripple or blink.

After a change, run `node cursor/preview.mjs`. It names each fault and stops: a member that is missing, wrong or unknown, a color or a shape that does not exist, a missing state, a shape that leaves the bounds. Then turn `preview.svg` into `preview.png` with a browser; the command is at the top of the script.

## The film

`./drive show` films a real agent at work behind a person who types, in a test machine. It needs Claude Code on the Mac that runs it. Each run is one take in `dist/show/take-N/`, and the folder is not committed.

| File | What it holds |
| --- | --- |
| `show.mp4` | The whole take at its real speed, as macOS recorded the screen |
| `show-small.mp4`, `show-small.webp`, `still.png` | The same take for a page, not cut, and a picture of the second when the result was there |
| `proof.json` | The checks, the prompt, the commit, the versions, and each call of the agent with its second in the film |
| `facts.json` | What the person typed and when, and each front window and pointer place that a watcher saw |

The agent gets one prompt and picks its own steps. The person is a script: it types through Cua Driver, which also makes the film, so neither depends on Blood Drive. Say so beside the film. macOS hides the pointer of a person who types, so the film shows the pointer only at the start.

The command ends with an error when a letter is lost, when the front window or the pointer changes, or when Calculator shows another result. Look at the whole film yourself before you copy it: no check reads the pictures, so a banner or a window at the wrong place passes. The film in the README is the `show-small.webp` of one take, and its still picture is `still.png` as a JPEG.

## The small pictures

`node readme/draw.mjs` draws the SVG files in `readme/`: the demo, the tube between sections, and Mono. They move with CSS, and they stand still for people who turn motion off.

## Checks

`node --test tests.mjs` checks the drop, the small signs, and the README of the repository: its links, its list of tools that work, and its table of commands. It needs no Blender. Run it after a change here, and after you add a tool.
