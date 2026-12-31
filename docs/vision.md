# The vision add-on

Some apps do not describe their controls to the system: games, remote desktops, drawing programs. The vision add-on reads a screenshot of such an app and gives back the text and the controls in it, with a box for each one. An agent can then click on a box.

It is a separate program, `blood-drive-vision`, written in Blood. The driver starts it for `parse_visual_regions`. All work stays on the computer: the program opens no network connection. [ADR 0002](adr/0002-our-own-vision-add-on.md) says why we build our own.

## How it works

1. **Picture.** The add-on first checks that the PNG is whole: all parts, all checksums and the number of pixels. macOS would draw a cut picture with an empty area and report no error, so the add-on refuses it with `invalid_png`. Then ImageIO turns the PNG into pixels, and on Linux and Windows the package `image` of Blood. Behind transparent parts the add-on puts white, black or gray, whichever the text in front looks like the least.
2. **Controls.** Core ML runs our icon model on macOS, and our own runner on Linux and Windows, on squares of 1280 pixels. A larger picture is cut into squares that share an edge of 128 pixels, so each control lies whole in one of them. The model names seven kinds: icon, checkbox, radio, switch, button, field and slider.
3. **Text.** On macOS, Apple's Vision framework reads the text and finds the language itself. Its word list is off, because an interface holds names and codes that a word list would "correct". A picture up to 1600 pixels on its long side is read at twice its size, because Vision misses small letters. Linux and Windows have our own reader, [below](#without-macos).
4. **Merging.** A letter that is really an icon goes away, an icon at the end of a line of text is cut from the line, and each thing inside a button or a field gets that control as its `parent_id`.
5. **Order.** The regions come in reading order: bars, then columns, then rows. A table is read across.

Vision sometimes returns "Copy" with a Cyrillic first letter. The add-on turns such letters into Latin, except in words that are truly Cyrillic or Greek.

Steps 2 to 5 run in full for each request. The options only remove regions at the end, so a region that stays is the same with and without them, and fewer `kinds` do not make a request faster. Only a `min_confidence` under the score limit of the model adds something: less sure controls. `interactive` is one example: it is true for each control and for what lies in a button or a field, also when `kinds` leaves the button out. Without the icon model no text is `interactive`, and a warning says so.

The result has the shape of `contract/tools/parse_visual_regions.json`. `python vision/contract_check.py` proves that against the schema. It also sends damaged pictures, transparent pictures and each kind of option.

### Without macOS

Linux and Windows have neither Core ML nor a text reader that is always there. So the add-on for them brings both, in pure Blood and with no library beyond the system. The code is the same on both, and so are the answers: ten pictures with 1161 regions gave the same bytes on Windows, Linux and macOS (with `--text`), apart from the times.

- **The runner** (`vision/runner.blood`) computes a model from a file of ours that ends in `.net`. It checks each size in the file before it computes, so a broken file gives `artifact_invalid`. It uses all processors. The program for Intel and AMD needs nothing newer than SSE2.
- **The text reader** (`vision/nets.blood`) has the PP-OCRv5 mobile models of PaddlePaddle. One finds the lines. Ten others read a line, each in one group of scripts. A line goes to the Latin one first. When that one is less than 90% sure, all of them read the line, and the surest answer counts. Below 50% it is no text.

It reads about as many texts as Vision does: [95.8% against 94.7% on `unseen`, and 97.9% against 98.5% on `pages`](measurements/2026-12-25-own-text-reader/README.md). Only English is measured. The Mac keeps Core ML and Vision, because the text models make the download 40 MB larger. With `--text DIR` the program works on a Mac as it does on Linux and Windows.

`text.py WORK OUT VERSION` in the separate `blood-drive-vision-train` repository makes the folder of the text models, and `export.py` writes `icons.net` beside the model for Core ML.

## How the driver uses it

- **Pictures.** `get_window_state` and `get_desktop_state` keep the PNG behind each `capture_id`, up to 64 MiB for all agents. It goes away with its `capture_id`: after a minute, after a click that used it, or with the session.
- **Its life.** `driver/base/eye.blood` has one task that owns the program. The first question starts it, and it answers the questions of all agents in turn. It ends after 30 seconds of rest, because it holds some 190 MB, and up to 380 MB on Linux. It starts again in about a second.
- **Failures.** When the program ends or answers nonsense, the driver asks a fresh one once more. Then the agent gets a code. A program that is silent for 30 seconds is stopped. An agent never waits longer than 50 seconds. The driver checks that each answer belongs to the picture and that each region lies inside it, because an agent clicks there.
- **Installation.** Only the command `blood-drive vision install` installs the add-on. No tool does, so no agent installs a program through a call. The app does the work for the command (`driver/base/addon_order.blood`): it reads a card and an archive (`driver/base/addon.blood`). They come from the release of the same version on GitHub, or from the file that `BLOOD_DRIVE_VISION` names. Without a release the answer is `no_release`. The driver checks the SHA-256 of the archive and of each file. `driver/base/unpack.blood` takes the files out, and no program of the system does. The archive must hold exactly the files of the card: another file or a link gives `artifact_invalid`. Then the driver lets the program read its sample picture and puts the new folder into the place of `add-ons/perception`. macOS and Linux exchange both folders in one step. Windows has no such step, it removes no program that runs, and it moves no folder while somebody reads a file in it. So there the driver first ends the program after the question in its hands, moves the old folder away and the new one in, and tries for ten seconds when somebody holds a file. When the new one cannot come in, the old one comes back. Questions wait for so long. `blood-drive vision` only looks: it prints what the add-on is and whether it is installed, and it waits for nobody. `blood-drive vision install` prints the same, asks "Install it? Type yes:" and reads one line from standard input. Any other answer than `yes` installs nothing. A yes counts only for the add-on that the command showed: when the card or its place is another one by then, the answer is `offer_changed`, and nothing is installed. When the command ends before the installation is over, the download or the trial stops, nothing stays on the disk, and the next command gets its turn.
- **Before each start.** The driver compares the size and the SHA-256 of every file with the card in the folder. A file that changed gives `artifact_invalid`, the program does not start, and `blood-drive vision install` repairs it. This finds damage and a careless change. The installation works in a new folder that only this user can enter: by its mode, and on Windows by the rights that it inherits from `%LOCALAPPDATA%`. Then it checks the files again after the trial. What stays: a program of the same user can write a new card too, or exchange a file between the check and the start, because the system starts a program by its path and not by the bytes that were checked. So the next point must hold for any add-on.
- **No permission.** Of our environment the add-on sees only the home folder and the search path, and on Windows also the folders of Windows and of temporary files, which the libraries of Windows look for. macOS gives a program the permissions of the app that starts it. So the driver starts its own small keeper (`driver/mac/keeper.blood`), and the keeper starts the add-on as a program that answers for itself: it has neither Accessibility nor Screen Recording. X11 and Windows have no such permissions. On X11 the add-on does not learn which desktop the person has, but a program that searches for it can find it.
- **Its end.** The add-on ends with the app, also when the app was killed and when the add-on hangs. On macOS the keeper waits for the end of the app. On Linux the kernel does it (`PR_SET_PDEATHSIG` in `driver/linux/keeper.blood`), and on Windows a job that ends its programs together with the app (`driver/windows/keeper.blood`).

`./drive vision [MODEL]` makes both files in `dist/vision`. Its icon model is not in the repository. Without `MODEL` it takes `~/.cache/blood-drive-vision/model-0.1.0`. `./drive linux vision [MODEL [TEXT]]` makes them for Linux, for both processors, and takes the text models from `text-0.1.0` beside it. It proves only the one for the processor of your computer. Run `blood-drive-vision warm` on the other kind before you publish that one. `./drive windows vision [MODEL [TEXT]]` makes them for Windows with an Intel or AMD processor, and lets the program read its sample picture in the Windows machine. `--not-run` leaves that proof out. There is no add-on for Windows on ARM yet: the import libraries of the build machine are for x86-64 only. To use the result:

```sh
BLOOD_DRIVE_VISION="$PWD/dist/vision/blood-drive-vision-0.1.0-macos-arm64.json" "/Applications/Blood Drive.app/Contents/MacOS/blood-drive" vision install
```

The command shows the add-on and installs it after the answer `yes`. The app keeps the environment of the command that started it, so run `blood-drive stop` first. `./drive release` makes the add-on for macOS, for both processors of Linux and for Windows, and puts each archive and its card into the release, unchanged. GitHub gives their SHA-256 in `digest`, and a file without it does not count.

`./drive vm run tests/vm/addon.py` proves all of this in the test machine, against a release server of its own. `./drive linux run 'python3 -B tests/linux/guest/addon.py'` proves what Linux adds: what the add-on sees, and that it ends with the app. `./drive windows addon` proves the same on Windows, and that a new add-on takes the place of one that runs or that somebody reads.

## Commands

```text
blood-drive-vision serve [--model DIR]                     answer requests, one JSON object on each line
blood-drive-vision parse FILE.png [OPTIONS] [--model DIR]  read one picture; OPTIONS is JSON
blood-drive-vision warm [--model DIR]                      do the slow first run now
blood-drive-vision version
```

Each of them also takes `--text DIR`, the folder of the text models.

The model is a folder with `icons.mlmodelc` or `icons.net`, `model.json` and `LICENSES.txt`. The program looks for the folders `icons` and `text` next to itself. It checks the SHA-256 of the model before it loads it. Without a model it still reads text, and each answer carries the warning `icon_model_missing`.

### Requests to `serve`

The first line of output says that the first run is over: `{"ready":true,"warm_ms":…,"version":…,"model_version":…,"warnings":[…]}`. Then each input line gives one output line.

`ready` is false when the add-on could not read our sample picture. `problem` then holds `code`, `message` and `hint`. `serve` still takes requests, and each one gives its own failure. `warm` prints the same line and ends with 1 when `ready` is false. When the icon model is not installed, `ready` is true, `model_version` is null and `warnings` has `icon_model_missing`: an installer that wants icons must look at `warnings` too.

| Input | Meaning |
| --- | --- |
| `id` | A text or a whole number. It comes back as `request_id`, always as text, because the contract says so: 7 comes back as `"7"`. |
| `png` or `path` | The picture as Base64, or a file. |
| `capture` | `capture_id`, `source`, `action_coordinate_space` and `captured_at`, as the driver knows them. The add-on adds `screenshot` with the size and the hash. |
| `options` | `kinds`, `max_regions` and `min_confidence` from the tool's input. |

A value of another type is refused. A failure is `{"code","message","hint","request_id"}`. The codes are `invalid_png`, `input_too_large`, `input_open_failed`, `invalid_arguments`, `not_installed`, `artifact_invalid`, `inference_failed` and `resource_limit`.

### The slow first run on macOS

macOS prepares the text reader and the model for each new program, and that first run can take many seconds (26 seconds in the test of ADR 0002). macOS keeps the result in `~/Library/Caches/blood-drive-vision`, under the program's file name and the build of macOS. So:

- Run `warm` right after the installation and after each macOS update, and check that it ends with 0.
- Keep the file name `blood-drive-vision`. A new build with the same name uses the old preparation.
- Start `serve` before the agent needs it. It does a run on a small picture of ours before it says `ready`.

## How well it works

Model 0.1.0, measured with the finished program on 2026-12-24 at a score limit of 0.55, which the `tune` set chose. **It finds icons and text well. It often gives a field, a button or a checkbox the wrong kind on an interface that we did not draw.** An agent can mostly still click the control, because the add-on finds the text or the glyph in it.

- **Found** is the share of true controls that got a region of the same kind with an overlap of at least half.
- **Right** is the share of regions of that kind that are true.
- **Click** is the share of true controls that a click on the middle of some region would hit. For icons, only icons and small controls count. For the other kinds, each region counts, also text.

### On interfaces that other people wrote

`unseen` is SB Admin 2 and 7.css, 26 pictures. We first measured it after the training was over. `pages` is AdminLTE and XP.css, 82 pictures. We looked at the mistakes there once and then drew more kinds of fields and boxes, so it is no longer a clean test.

Both sets held photos and fonts whose licenses we cannot show ([Test pages](#test-pages)). We took them out, drew the pages again and measured the same model a second time. No number for a kind with more than 30 controls moved by more than 4 points.

| Kind | `unseen`: true | found | right | click | `pages`: true | found | right | click |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| icon | 158 | 81.0% | 43.2% | 94.9% | 2317 | 89.0% | 79.4% | 96.6% |
| button | 30 | 43.3% | 21.7% | 100.0% | 188 | 71.3% | 83.2% | 100.0% |
| field | 27 | 96.3% | 51.0% | 100.0% | 205 | 57.1% | 68.0% | 94.1% |
| checkbox | 2 | 50.0% | 16.7% | 50.0% | 33 | 39.4% | 37.1% | 54.5% |
| radio | 13 | 76.9% | 52.6% | 84.6% | 29 | 62.1% | 42.9% | 82.8% |
| slider | 2 | 50.0% | 100.0% | 50.0% | 2 | 0.0% | 0.0% | 0.0% |
| text, read whole | 1245 | 94.7% | | | 3432 | 98.5% | | |

"Right" is too low here: the true boxes come from the page, and a page does not name an arrow that CSS draws, a scroll bar or a round picture. Many pages of one project also share a side bar, so these controls are not independent of each other. Neither set has a switch.

Icons by their longer side:

| Side in pixels | `unseen`: true | found | right | click | `pages`: true | found | right | click |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| under 12 | 0 | | | | 545 | 89.5% | 83.0% | 97.1% |
| 12 to 16 | 97 | 79.4% | 73.3% | 95.9% | 308 | 80.2% | 67.9% | 90.9% |
| 16 to 24 | 38 | 81.6% | 75.6% | 97.4% | 1418 | 91.7% | 95.4% | 98.2% |
| 24 to 48 | 22 | 90.9% | 38.5% | 90.9% | 43 | 65.1% | 10.6% | 86.0% |
| 48 and more | 1 | 0.0% | 0.0% | 0.0% | 3 | 0.0% | 0.0% | 0.0% |

### On interfaces that we drew

These pictures came from the drawing code at commit `2ebe2d3`. The code draws more kinds of controls now, and on its new `test` model 0.1.0 finds 93.5% of all controls and is right in 92.4%.

The icons and fonts here are ones that training never saw. The ticks and arrows that AppKit draws in its own controls, and the drawing code of all controls, are the same as in training. That is why these numbers are much better, and why they say less.

| Kind | `test`: true | found | right | click | `symbols`: true | found | right | click |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| icon, under 12 pixels | 1884 | 98.0% | 99.4% | 98.5% | 729 | 99.6% | 99.5% | 99.6% |
| icon, 12 to 16 | 2006 | 99.1% | 99.1% | 99.2% | 1363 | 99.5% | 99.6% | 99.6% |
| icon, 16 to 24 | 2628 | 99.2% | 99.1% | 99.4% | 1632 | 99.5% | 98.8% | 99.7% |
| icon, 24 to 48 | 2347 | 99.1% | 99.2% | 99.3% | 1576 | 99.4% | 99.9% | 99.5% |
| icon, 48 and more | 514 | 96.5% | 99.4% | 97.5% | 155 | 96.8% | 100.0% | 98.1% |
| button | 1219 | 99.6% | 95.2% | 100.0% | 808 | 99.8% | 97.1% | 100.0% |
| field | 568 | 86.6% | 93.2% | 98.4% | 232 | 92.2% | 98.6% | 100.0% |
| checkbox | 304 | 99.7% | 98.7% | 99.7% | 307 | 100.0% | 100.0% | 100.0% |
| radio | 267 | 98.9% | 95.7% | 99.3% | 230 | 100.0% | 100.0% | 100.0% |
| switch | 169 | 100.0% | 99.4% | 100.0% | 79 | 100.0% | 94.0% | 100.0% |
| slider | 103 | 95.1% | 96.1% | 96.1% | 83 | 100.0% | 100.0% | 100.0% |
| text, read whole | 8523 | 97.0% | | | 4043 | 98.1% | | |

### What a better model needs

Model 0.1.0 trained for 41.5 minutes on a laptop, 4343 steps of 16 pictures. On 2026-12-24 we trained five more on a desktop GPU (RTX 4090), on up to 18 000 new pages with many more kinds of controls. **None of them replaced 0.1.0.** The best one, `b30`, is better overall and clearly worse for some kinds:

| | `unseen`: found | right | click | `pages`: found | right | click |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| all controls, 0.1.0 | 77.2% | 41.3% | 94.8% | 84.5% | 77.6% | 95.9% |
| all controls, `b30` | 83.2% | 52.2% | 94.0% | 85.8% | 78.3% | 95.1% |
| button, 0.1.0 | 43.3% | 21.7% | 100.0% | 71.3% | 83.2% | 100.0% |
| button, `b30` | 66.7% | 50.0% | 100.0% | 84.6% | 85.9% | 98.9% |
| field, 0.1.0 | 96.3% | 51.0% | 100.0% | 57.1% | 68.0% | 94.1% |
| field, `b30` | 70.4% | 44.2% | 100.0% | 60.0% | 88.5% | 98.0% |
| checkbox, 0.1.0 | 50.0% | 16.7% | 50.0% | 39.4% | 37.1% | 54.5% |
| checkbox, `b30` | 100.0% | 9.1% | 100.0% | 54.5% | 10.1% | 54.5% |

[The measurement](measurements/2026-12-24-icon-model-candidates/README.md) has all counts, the reasons and what weakens them. It teaches three things:

- **More of our own kinds help our own pictures most.** `b30` finds 99.2% on `test`, against 93.5% for 0.1.0. On the pages of other people the gain is small.
- **A run from nothing needs no 10 hours.** 20 000 steps of 64 pictures took 44 minutes, and 60 000 steps were not better on `tune`. The best such model, `c20`, found 69.6% of the icons in `unseen`, against 81.0% for 0.1.0. That is the price today for a model without the history of the base.
- **The GPU is the limit, not the loader.** The desktop GPU does about 460 steps of 64 pictures in a minute, and it waits for pictures in less than 1% of the time.

## Limits of the evidence

- No picture from a real app is in the tests. They show web pages and AppKit windows that we drew, and web pages from four open projects, two of which copy the look of old Windows. No game and no real remote desktop is there. That test belongs in the test machine.
- `unseen` is small: 30 buttons, 27 fields and 2 checkboxes. Its percentages for these kinds are rough.
- The model knows seven kinds. It has no kind for a photo, an emoji, a company mark or a chart, and it can miss them or call them an icon. `sources.py` leaves company marks out by name. Its first list missed some, and model 0.1.0 may have seen them: Dependabot, Vue, AirPlay, AirPods, creative commons and coins such as Bitcoin are examples. The list is longer now, but a mark with a name that it does not know still gets in.
- The text test uses English words and numbers. Single lines in German, Japanese, Russian, Chinese and Arabic came back right in a trial by hand; nothing measures them. The same holds for the ten readers on Linux and Windows.
- `tests/linux` runs on the processor of the Mac. The add-on for Intel and AMD ran by hand on one computer with an AMD processor, on 2026-12-25: three pictures gave the same regions as on ARM. The driver itself has not started it there.
- The time of a run is not in this document. Times count only from a quiet machine ([measurements](agents/measurements.md)), and `evaluate.py` prints them for the machine it runs on.

## The images

In the separate `blood-drive-vision-train` repository, `scenes.py` writes made-up pages with random words, colors, sizes and layouts. `render.swift` draws them without a visible window and writes the true box of each control. The native part draws AppKit windows in the same way. No screen of a person is in any image. The training images have no photo and nothing from the internet but the icons and fonts below.

`render.swift` puts our own glyphs into the search fields of AppKit and stops when a symbol of Apple gets into an image outside `symbols`. The 900 native images of model 0.1.0 came before that rule: about three in ten of their fields are search fields with Apple's magnifying glass, marked as an icon. So `symbols` leaves that one symbol out.

The table shows the sets of model 0.1.0. `scenes.py` at commit `2ebe2d3` draws them. The code as it is now draws other ones: `train` with 18 000 web pages and nothing that macOS draws, `native` with 1800 AppKit windows, `tune` with 160 and 40, and `test` with 160 and 100. Each kind of control has a list of looks there, and half of the web pages of `tune` have looks that training never sees.

| Set | Web | Native | What is in it |
| --- | --- | --- | --- |
| `train` | 3800 | 900 | the six training families and six training fonts |
| `more` | 1000 | 0 | the same, with more kinds of fields, boxes and buttons |
| `tune` | 80 | 40 | the training families on new pages; it chooses the score limit |
| `test` | 160 | 100 | three families and two fonts that training never sees; about two of five web pages use a page plan that training never sees |
| `symbols` | 0 | 120 | Apple's own symbols without the magnifying glass; training never sees the others as icons |

`pages.py` makes `pages` and `unseen` from open projects. It runs no script of a page, lets no page use the network and draws a picture of ours in place of each photo. Training uses neither set.

## Licenses

We read each license in the project's own repository, at the commit below. `sources.lock.json` in `blood-drive-vision-train` holds the hash of each text, and `sources.py` stops when a text changes. `LICENSES.txt` goes with the model. It has the texts for the base model, the icons and the fonts in full, and it says what Apple drew. The texts for the test pages stay in `licenses/pages` of the work folder. `python check.py` proves that each source has a text and a link here.

### The base model

YOLOX-tiny by Megvii: [repository at commit 6ddff48](https://github.com/Megvii-BaseDetection/YOLOX/tree/6ddff4824372906469a7fae2dc3206c7aa4bbaee), [weights](https://github.com/Megvii-BaseDetection/YOLOX/releases/download/0.1.1rc0/yolox_tiny.pth). [License](https://github.com/Megvii-BaseDetection/YOLOX/blob/6ddff4824372906469a7fae2dc3206c7aa4bbaee/LICENSE): Apache 2.0, "Copyright (c) 2021-2022 Megvii Inc. All rights reserved." We rely on its section 2: "each Contributor hereby grants to You a perpetual, worldwide, non-exclusive, no-charge, royalty-free, irrevocable copyright license to reproduce, prepare Derivative Works of, publicly display, publicly perform, sublicense, and distribute the Work and such Derivative Works in Source or Object form."

Megvii trained these weights on COCO and on nothing else. Its [paper](https://arxiv.org/abs/2107.08430) says: "we found ImageNet pre-training is no more beneficial, we thus train all the following models from scratch."

The [COCO terms](https://cocodataset.org/#termsofuse) put the annotations under CC BY 4.0. About the images they say: "The COCO Consortium does not own the copyright of the images. Use of the images must abide by the Flickr Terms of Use. The users of the images accept full responsibility for the use of the dataset, including but not limited to the use of any copies of copyrighted images that they may create from the dataset."

We never downloaded COCO, and our model gives back no COCO image. But its first weights learned from photos whose owners gave no license to Megvii that we can show. `train.py --scratch` starts from nothing and has no such history.

### The text models on Linux

PP-OCRv5 mobile by PaddlePaddle: one model that finds lines, and ten that read them. The [license of PaddleOCR](https://github.com/PaddlePaddle/PaddleOCR/blob/5cf92330404ea5860077b488557bdce2268e980e/LICENSE) is Apache 2.0, and the page of each model on [Hugging Face](https://huggingface.co/PaddlePaddle/PP-OCRv5_mobile_rec_onnx) names the same license. `text.lock.json` in `blood-drive-vision-train` holds the revision and the hash of each file, and `text.py` stops when one changes. We changed only their form: a normalization is part of the layer before it, and each number has 16 bits. `LICENSES.txt` in the folder `text` says so and has the full license. We did not find which images PaddlePaddle trained them with.

### Icons

| Family | Use | Repository and commit | License |
| --- | --- | --- | --- |
| lucide | train | [lucide-icons/lucide at 92e9f31](https://github.com/lucide-icons/lucide/blob/92e9f3192b35c5ef10375626234e68bf29afde52/LICENSE) | ISC, some parts MIT |
| tabler | train | [tabler/tabler-icons at 8274fc6](https://github.com/tabler/tabler-icons/blob/8274fc637765c4219ff3c33bbba3a316d6fd7a3c/LICENSE) | MIT |
| bootstrap | train | [twbs/icons at 6cfbca3](https://github.com/twbs/icons/blob/6cfbca3118744b2f112eec7620aaf6fd0ec11465/LICENSE) | MIT |
| phosphor | train | [phosphor-icons/core at 2b75f3a](https://github.com/phosphor-icons/core/blob/2b75f3ad12b420c9504ef05df8d2564a28f8500e/LICENSE) | MIT |
| ionicons | train | [ionic-team/ionicons at 89cba59](https://github.com/ionic-team/ionicons/blob/89cba595a74a36596b7e3a461474bb517a9685a1/LICENSE) | MIT |
| octicons | train | [primer/octicons at 29e4a4b](https://github.com/primer/octicons/blob/29e4a4b83fd280f6bb05ac903e5ea36aa80001b7/LICENSE) | MIT |
| heroicons | test | [tailwindlabs/heroicons at 616b7a4](https://github.com/tailwindlabs/heroicons/blob/616b7a4dbbf3d011760af8066262cd5c6b3868f3/LICENSE) | MIT |
| iconoir | test | [iconoir-icons/iconoir at 39834e3](https://github.com/iconoir-icons/iconoir/blob/39834e3f193bc0cca2c36bebb6a650471977433d/LICENSE) | MIT |
| radix | test | [radix-ui/icons at 112af91](https://github.com/radix-ui/icons/blob/112af91ad275a63c3a29b0da2588342af74ef9bf/LICENSE) | MIT |

The MIT texts say: "Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction". Lucide's ISC text says: "Permission to use, copy, modify, and/or distribute this software for any purpose with or without fee is hereby granted". `sources.py` leaves company marks out by name, because a mark belongs to its company whatever the license of the file says. [Limits of the evidence](#limits-of-the-evidence) says which marks it missed for model 0.1.0.

### Test pages

Four projects give the pages of `pages` and `unseen`. `sources.py` checks these texts like the others, and `pages.py` stops when one is missing.

| What | Set | License |
| --- | --- | --- |
| AdminLTE, pages at bd4d9c7 | `pages` | [MIT](https://github.com/ColorlibHQ/AdminLTE/blob/bd4d9c72931f1dd28601b6bfb387554a381ad540/LICENSE) |
| icheck-bootstrap in AdminLTE | `pages` | [MIT](https://github.com/ColorlibHQ/AdminLTE/blob/bd4d9c72931f1dd28601b6bfb387554a381ad540/plugins/icheck-bootstrap/LICENSE) |
| XP.css, pages at 2e257d2 | `pages` | [MIT](https://github.com/botoxparty/XP.css/blob/376f42eb274361939eaad3b0943204c053ad26c4/LICENSE), also for the parts from 98.css |
| SB Admin 2, pages at f030988 | `unseen` | [MIT](https://github.com/StartBootstrap/startbootstrap-sb-admin-2/blob/f0309881ef82794a1bd6257cd321801bc38a0f3d/LICENSE) |
| 7.css, pages at c1d6f75 | `unseen` | [MIT](https://github.com/khang-nd/7.css/blob/76d29abe7e76598fc521e707933f9ffa1b320259/LICENSE) |
| Bootstrap 4.6 in both admin projects | both | [MIT](https://github.com/twbs/bootstrap/blob/043a03c95a2ad6738f85b65e53b9dbdfb03b8d10/LICENSE) |
| Font Awesome Free 5.15 in both admin projects | both | [fonts OFL 1.1, icons CC BY 4.0, style sheet MIT](https://github.com/FortAwesome/Font-Awesome/blob/7d3d774145ac38663f6d1effc6def0334b68ab7e/LICENSE.txt) |

XP.css and 7.css publish their pages from the branch `gh-pages`, which has no license file. We rely on the license of the main branch, from which the same people build those pages. The Font Awesome text says of company marks: "Please do not use brand logos for any purpose except to represent the company, product, or service to which they refer." The pages show some of them on sign-in buttons, and we only measure on them.

The projects also carry things of other people: photos and faces, card marks, the fonts Pixelated MS Sans Serif and Perfect DOS VGA 437, a photo from Unsplash, and style sheets of small plugins. No license text in the projects covers each of them, so `pages.py` draws none of them. It puts a picture of ours in place of each picture file, and removes each font and style sheet that is not in the table. Only the small pictures inside the style sheets of XP.css and 7.css stay, because they are part of those files. These images stay on the computer that made them, and neither the model nor the add-on contains anything from them.

### Fonts

Inter, Roboto, JetBrains Mono, Press Start 2P and Lora for training, Source Sans 3 and IBM Plex Mono for the test, all from [google/fonts at commit ba5b6e5](https://github.com/google/fonts/tree/ba5b6e57f9ba58c967fbe54dafb5eaa12fcc77c9/ofl) under the SIL Open Font License 1.1. It says: "The requirement for fonts to remain under this license does not apply to any document created using the fonts or their derivatives." The add-on contains no font.

### What Apple draws

The native images show AppKit controls and the system font as macOS draws them. The license of macOS (`/Library/Documentation/License.lpdf` on each Mac) says nothing about training on pictures of controls. Its section 2.E lets a user "use the fonts included with the Apple Software to display and print content while running the Apple Software", and its section 2.N forbids to "create derivative works of the Apple Software". We take a drawing of a window that we built as our own content; no lawyer has read this. The images stay on two computers of ours: the one that made them and, for the training of later models, a desktop with an RTX 4090. The add-on contains none. The images of model 0.1.0 show three things that Apple made: the controls with their ticks and arrows, the magnifying glass in search fields, and the system font, which is also in about one of six web pages. New images no longer have the magnifying glass. The set `train` of `scenes.py` now has none of the three. The other symbols of Apple are only in the `symbols` test.

### Tools

PyTorch 2.7.1, coremltools 9.0, NumPy, Pillow and jsonschema run only at training and testing time. The add-on contains none of them.

## Build the model again

These steps make model 0.1.0. Run them at commit `2ebe2d3`, because the drawing code makes other pictures now.

No model and no image is in git. The steps need Python 3.13, about 4 GB of disk space and an Apple GPU. PyTorch 2.7.1 has no build for Python 3.14 or newer, so name the version as below.

```sh
cd blood-drive-vision-train
WORK=~/.cache/blood-drive-vision
python3.13 -m venv $WORK/venv
$WORK/venv/bin/pip install -r requirements.txt
$WORK/venv/bin/python sources.py $WORK               # icons, fonts, base weights, license texts
$WORK/venv/bin/python check.py
swiftc -O -parse-as-library render.swift -o $WORK/render
$WORK/venv/bin/python scenes.py $WORK train 3800 900
$WORK/venv/bin/python scenes.py $WORK tune 80 40
$WORK/venv/bin/python scenes.py $WORK test 160 100
$WORK/venv/bin/python scenes.py $WORK symbols 0 120
$WORK/venv/bin/python scenes.py $WORK more 1000 0
$WORK/venv/bin/python pages.py $WORK pages
$WORK/venv/bin/python pages.py $WORK unseen
nice -n 15 $WORK/venv/bin/python train.py $WORK v1 --minutes 38
nice -n 15 $WORK/venv/bin/python train.py $WORK v2 --start v1 --images more --minutes 3.5 --rate 5e-4
(cd .. && blood build -o out/blood-drive-vision)
$WORK/venv/bin/python export.py $WORK v2 ../out/icons 0.1.0
$WORK/venv/bin/python evaluate.py $WORK ../out/blood-drive-vision ../out/icons tune --choose
for set in test symbols pages unseen; do $WORK/venv/bin/python evaluate.py $WORK ../out/blood-drive-vision ../out/icons $set; done
```

`vision/out` then holds the whole add-on: the program and the folder `icons`. The model in use is also in `~/.cache/blood-drive-vision/model-0.1.0`, 9.8 MB.

A new run gives a model that is close to this one and not the same. A run ends after a fixed time, so its number of steps differs. Also, the `train` images of model 0.1.0 came from the drawing code at commit `c7ab6b8`, before it knew the new kinds of fields; `more` came from the code at `5db3ec8`. The test sets and the tables above come from the code at `2ebe2d3`. To train a new model with the code as it is now, draw `train 18000 0`, `tune 160 40`, `test 160 100` and `symbols 0 120`. Then run `train.py WORK NAME --steps 20000 --batch 64 --workers 10 --scratch` on a computer with an NVIDIA GPU. Only the drawing and the measuring need a Mac.

`source_revision` in `model.json` is the commit that turned the training result into the add-on's files.
