# Test apps

These apps write down what really reached them. A test acts through the driver, then reads the log of the app. The log is the proof, and the driver's own answer is only a claim.

| App | What it is |
| --- | --- |
| `Donor.app` | A native AppKit app with every kind of control. |
| `Cover.app` | Stands for the person's own app. It sits in front, holds the keyboard, and logs each loss of focus, each key, each pointer move and each change of the front window. |
| `front` | Prints the front app, front window, focused control and pointer as one JSON line. It only reads. |
| `web/` | A test page and its log server, for Chromium, Electron and WebKit. |
| `Donor WebKit.app` | A window with one WebKit view for the test page. |
| `Donor Electron.app` | The test page in an Electron 45.8.2 shell. |

They are Swift, HTML and JavaScript. Only the driver must be Blood.

## Build and test

```sh
tests/apps/build.sh             # the native apps, front and web/ go to dist/test-apps
tests/apps/build-electron.sh    # downloads 120 MB from Electron on GitHub, checks its SHA-256, builds the shell
tests/apps/test.sh              # unit tests
tests/apps/test.sh pictures     # also saves a picture of each page in the folder "pictures"
```

These scripts start no app. The unit tests build the pages in memory: they show no window, take no focus and send no input. Start the apps only in the test machine.

## Start an app

```sh
apps=dist/test-apps
"$apps/Donor.app/Contents/MacOS/Donor" --log /tmp/donor.log --page text --at 200,150 &
"$apps/Cover.app/Contents/MacOS/Cover" --log /tmp/cover.log --at 180,130 &
dist/drive-tools web-serve --root "$apps/web" --log /tmp/web.log &
"$apps/Donor WebKit.app/Contents/MacOS/Donor WebKit" --log /tmp/webkit.log --url "http://127.0.0.1:8765/?app=WebKit" &
"$apps/Donor Electron.app/Contents/MacOS/Donor Electron" --log /tmp/electron.log --url "http://127.0.0.1:8765/?app=Electron" &
"$apps/front"
```

Wait for the line with `"event":"ready"` before you act. For a click by position, wait for `"event":"places"`. Start Cover last, so that it ends in front. For Chromium, open the same address, for example with `--window-position=200,150 --window-size=900,700`.

| Flag | Apps | Meaning | Default |
| --- | --- | --- | --- |
| `--log PATH` | all, and `web-serve` | The log file. Lines are added at the end. | `/tmp/blood-drive-NAME.log`, with NAME `donor`, `cover`, `webkit`, `electron` or `web` |
| `--title TEXT` | all windows | The window title, and `app` in the log. | the app name |
| `--at X,Y` | all windows | The left top corner of the window on the main screen, in points. | `200,150`; Cover `180,130` |
| `--size W,H` | all windows | The size of the window with its title bar. | Donor `760,600`; Cover `800,640`; WebKit and Electron `900,700` |
| `--activate` | Donor, WebKit, Electron | Come to the front at the start. | stay behind the front app |
| `--quiet` | Cover | Do not come to the front. | come to the front |
| `--page NAME` | Donor | The page to show. | `buttons` |
| `--second` | Donor | Open the second window at the start. | |
| `--card` | Donor | Open a blue child window of 200 by 200 at the start. It begins 300 points from the left edge of the main window and hangs 100 points over the lower edge. | |
| `--palette` | Donor | The main window never takes the keyboard. With `--second`, the second window has it. | |
| `--follow X,Y` | Donor | When a display comes, the window goes to this point of it. | stay |
| `--delay SECONDS` | Donor | Time until the late button appears, or until `--push`. | `2` |
| `--push window` or `app` | Donor | After the delay the app comes to the front by itself: its window goes over all others, or the app takes the keyboard. | `none` |
| `--crash TITLE` | Donor | End at once, as in a crash, when this item of the menu bar is picked. | |
| `--tell NAME,NAME` | Donor | Write these variables of the environment into the log, as the line `environment`. | |
| `--hang SECONDS` | Donor | First value of the field "Hang seconds". | `5` |
| `--slow-start SECONDS` | Donor | Show the window and log `ready`, then keep the app from finishing its start for this time. | `0` |
| `--late-leave SECONDS` | Donor | Time from the menu item Minimize until the window goes to the Dock, as in a busy app. | `0` |
| `--count N` | Donor | Number of elements on the page `big`. | `5000` |
| `--files PATH` | Donor | Folder for the open and save panels and the file to drag. | the temporary folder |
| `--document PATH` | Donor | The file that the main window shows, as a document window names it to macOS. The file need not exist. | none |
| `--url ADDRESS` | WebKit, Electron | The page to load. | the test page on port 8765 |
| `--port N` | `web-serve` | The port. With 0 it takes a free one. The first line of output is `{"port":N}`. | `8765` |

A wrong flag stops the app with code 2 and one line that says why. If the log cannot be written, the app stops with code 3 and one line that says why. `web-serve` does the same, before it prints its port.

## The log

Each line is one JSON object. The file opens again for each line, so a test may delete it between two steps. Read the lines as JSON. Field order and spaces can differ between the apps. A driver that types an emoji one UTF-16 unit at a time sends half of an emoji. Every log writes the sign U+FFFD (`�`) for such a half.

```json
{"seq":12,"time_ms":1798093747123,"app":"Donor","pid":812,"active":false,"kind":"input","event":"mouse_down","control":"donate","window":"Donor","window_id":71,"x":80,"y":64,"screen_x":280,"screen_y":214,"button":0,"clicks":1,"modifiers":["command"],"buttons":[0],"source_pid":903}
{"seq":14,"time_ms":1798093747160,"app":"Donor","pid":812,"active":false,"kind":"control","event":"press","control":"donate","window":"Donor","window_id":71,"x":80,"y":64,"screen_x":280,"screen_y":214,"button":0,"clicks":1,"modifiers":["command"]}
```

**On every line**

| Field | Meaning |
| --- | --- |
| `seq` | Counts the lines of one app from 1. For the page, the server counts. |
| `time_ms` | Milliseconds since 1970. |
| `app`, `pid` | The title of the app and its process. Lines from the page have no `pid`. |
| `active` | True if the app was the front app at that moment. In a page: true if the page had the keyboard. |
| `kind`, `event` | What happened. See the next table. |

**When they apply.** A field that does not apply is not there.

| Field | Meaning |
| --- | --- |
| `control` | The id of the control. It equals the accessibility identifier in a native app and the element id in a page. |
| `window`, `window_id` | The title, and the number that macOS and the driver use for the window. |
| `x`, `y` | The point in the window in points, from the left top corner of the window frame, title bar included. |
| `screen_x`, `screen_y` | The point on the screen in points, from the left top corner of the main screen. |
| `button`, `buttons` | The button of this event, and the list of buttons that are down: 0 left, 1 right, 2 middle. |
| `clicks` | 1 for a click, 2 for the second click of a double click. |
| `modifiers` | A list of `command`, `shift`, `option`, `control`, `function`, `capsLock`. |
| `key`, `key_plain`, `key_code`, `repeat` | The text of the key, the text without modifiers, the key number of macOS, and true if macOS repeats a held key. A page has `code` in place of the number. |
| `dx`, `dy` | Scroll distance. A positive `dy` shows what is above. |
| `precise`, `momentum` | Native raw scroll lines only. `precise` is true for pixels and false for lines. `momentum` is true if macOS lets the scroll run on after the fingers left. |
| `unit` | Raw scroll lines of a page only: `pixel`, `line` or `page`, for `dx` and `dy`. |
| `total` | Scroll lines of a native canvas only: `[dx, dy]`, the sum of all scrolls since the page opened. |
| `amount` | The size of a `magnify` or `rotate` event. |
| `source_pid` | The program that made the event. 0 is a real mouse or keyboard. |
| `value` | The value after the change. |
| `trusted` | Page only. True if the browser says that the event came from the system. |
| `frame` | In a line from a page: `frame`, `cross` or `window` for an iframe or for the extra window. In a native line about a window: `[left, top, width, height]` on the screen. |
| `page_x`, `page_y` | Page only. The point inside the page or its frame. |
| `local_x`, `local_y` | Canvas only. The point inside the canvas. |

**Kinds and events**

| Kind | Event | Meaning |
| --- | --- | --- |
| `input` | `mouse_down`, `mouse_up`, `mouse_move`, `mouse_drag`, `scroll`, `key_down`, `key_up`, `modifiers`, `magnify`, `swipe`, `rotate`, `smart_magnify`, `context_menu` | A raw event reached the app, before any control saw it. |
| `control` | `press` | A button ran its action. |
| `control` | `change` | The value is not the same as before, whatever the cause. |
| `control` | `action` | Native: a control told the app about its value. |
| `control` | `input`, `commit` | Page: the DOM events `input` and `change`. |
| `control` | `commit` | Native: an edit ended. `reason` is `return`, `tab`, `backtab`, `cancel` or `other`. |
| `control` | `state` | Page: a controlled input took a new state. |
| `control` | `focus` | The keyboard moved to this control, or to `none`. |
| `control` | `scroll` | A scroll area moved. `value` is `[left, top]`. On a canvas it is the raw scroll. |
| `control` | `enter`, `leave`, `show_alternate`, `show_default` | The pointer entered or left the hover box, or accessibility asked for its other look. |
| `control` | `custom_action` | Accessibility ran a named action. `value` is its name. |
| `control` | `double_click`, `sort`, `rename` | The table: `row` and `column` from 0; `value` is the sort column with `ascending`; the new name with `row` and `old`. |
| `control` | `expand`, `collapse` | The outline. `value` is the item. |
| `control` | `drag_start`, `drag_enter`, `drag_leave`, `drop`, `drag_end` | Drag and drop. `drop` has the item as `value`, with `from` and `row`. `drag_end` has `moved`, `copied` or `none`. |
| `control` | `tooltip` | The tooltip of `hover-box` came on the screen. |
| `control` | `down`, `up`, `drag`, `move`, `scroll`, `magnify`, `key_down`, `key_up`, `modifiers` | The canvas itself got the event. |
| `control` | `appear`, `popover` | The late button came; the popover opened (`true`) or closed (`false`). |
| `control` | `answer` | A dialog ended. `value` is the button. A sheet adds `text`, the name that was typed. The open and save panels add `paths`, a list of the chosen files, empty after Cancel. The save panel adds `saved`: true if the app wrote the file. |
| `menu` | `open`, `close`, `pick`, `read` | `pick` has `path`, for example `["Blood","Type","A","Positive"]`, and `index`, the place in its menu from 0 with separators counted. `read` has `by`: Spotlight read the menu for its list of commands, and no menu showed. Only Donor on macOS writes it. |
| `window` | `open`, `close`, `key`, `resign_key`, `main`, `resign_main`, `move`, `resize`, `minimize`, `restore`, `fullscreen`, `leave_fullscreen`, `visible`, `hidden` | Native lines have `frame`: `[left, top, width, height]`, and `screen`, the name of the display that holds the window. Page lines for `resize` have `inner`, `outer` and `scale`. |
| `app` | `ready`, `active`, `inactive`, `hide`, `unhide`, `open`, `reopen`, `quit`, `page`, `hang`, `hang_end`, `loaded`, `load_failed` | The life of the app. `ready` and `page` have the `page`. `open` has the `urls` that macOS gave it, and `loaded` the address of the page. `load_failed` has the `error` as text. `hang` and `hang_end` have the time in `seconds`. `reopen` has `visible`: true if the app had an open window. |
| `app` | `places` | Where each visible control is now: `controls` maps an id to `[left, top, width, height]` in the window, title bar included. It comes after a page opens, scrolls or changes size. |
| `desk` | `app_activated`, `front_app`, `front_window`, `pointer` | Cover only. It looks 50 times a second and writes each change. The first three lines are the start values. The field `front_app` has `name`, `pid` and `bundle_id`. The field `front_window` has `window_id`, `owner`, `pid`, `title` and `frame`. |

**How to read it**

- A native `press` or `action` with `x` came from a mouse event. Without `x`, `y` and `modifiers` it came through accessibility.
- An `input` line without a `control` line means that the event reached the app and the control did not take it, for example the first click on `strict-canvas`.
- A `change` without an `action` or `commit` means that the control shows a new value and the app does not know it. For `unit-number`, look at `saved-unit`: that is what the app has.
- In `places`, a control that a scroll area or the edge of the window cuts off has only its visible part, in the native apps and in the page. The center of that part is a point that a person can click. The page also leaves out a control if something covers that center.
- A frame gives places inside the frame: add the place of `frame` or `cross-frame`. The extra window gives places in its own window.
- The log holds the text of password fields. Use test text only.

## Donor

### Controls

The id is the accessibility identifier. A button with a title has its name as the accessibility title. The other names are accessibility descriptions. In this list ⏎ stands for a line break.

<!-- native controls -->
| Id | Page | Role | Name |
| --- | --- | --- | --- |
| `status` | every page | AXStaticText |  |
| `icon` | buttons | AXButton | Blood drop |
| `confirm` | buttons | AXButton | Confirm |
| `disabled` | buttons | AXButton | Disabled |
| `donate` | buttons | AXButton | Donate |
| `far-below` | buttons | AXButton | Far below |
| `hang` | buttons | AXButton | Hang |
| `late` | buttons | AXButton | Late |
| `near` | buttons | AXButton | Near |
| `outside` | buttons | AXButton | Outside |
| `reveal` | buttons | AXButton | Reveal |
| `save-1` | buttons | AXButton | Save |
| `save-2` | buttons | AXButton | Save |
| `show-later` | buttons | AXButton | Show later |
| `unit-7` | buttons | AXButton | Unit 7 |
| `pin` | buttons | AXCheckBox | Pin |
| `context-box` | buttons | AXGroup | Context box |
| `hover-box` | buttons | AXGroup | Hover box |
| `button-list` | buttons | AXScrollArea | Button list |
| `hang-seconds` | buttons | AXTextField | Hang seconds |
| `saved-unit` | text | AXStaticText |  |
| `read-only` | text | AXStaticText | Read only |
| `notes` | text | AXTextArea | Notes |
| `amount` | text | AXTextField | Amount |
| `disabled-field` | text | AXTextField | Disabled field |
| `full-name` | text | AXTextField | Full name |
| `passcode` | text | AXTextField | Passcode |
| `search` | text | AXTextField | Search donors |
| `unit-number` | text | AXTextField | Unit number |
| `night-mode` | choices | AXButton | Night mode |
| `partial` | choices | AXCheckBox | Partial |
| `refrigerated` | choices | AXCheckBox | Refrigerated |
| `city` | choices | AXComboBox | City |
| `donation-date` | choices | AXDateTimeArea | Donation date |
| `next-visit` | choices | AXDateTimeArea | Next visit |
| `bags` | choices | AXIncrementor | Bags |
| `more` | choices | AXMenuButton | More actions |
| `rh-factor` | choices | AXPopUpButton | Rh factor |
| `type-a` | choices | AXRadioButton | Type A |
| `type-b` | choices | AXRadioButton | Type B |
| `type-o` | choices | AXRadioButton | Type O |
| `bag-size` | choices | AXRadioGroup | Bag size |
| `blood-type` | choices | AXRadioGroup | Blood type |
| `level` | choices | AXSlider | Level |
| `speed` | choices | AXSlider | Speed |
| `volume` | choices | AXSlider | Volume |
| `bags-shown` | choices | AXStaticText |  |
| `donors-area` | table | AXScrollArea | Donors area |
| `donors` | table | AXTable | Donors |
| `storage` | outline | AXOutline | Storage |
| `storage-area` | outline | AXScrollArea | Storage area |
| `corner` | scroll | AXButton | Corner |
| `outer-end` | scroll | AXButton | Outer end |
| `inner` | scroll | AXScrollArea | Inner area |
| `outer` | scroll | AXScrollArea | Outer area |
| `tall` | scroll | AXScrollArea | Tall list |
| `wide` | scroll | AXScrollArea | Wide strip |
| `first-button` | tabs | AXButton | First button |
| `second-button` | tabs | AXButton | Second button |
| `third-button` | tabs | AXButton | Third button |
| `tabs` | tabs | AXTabGroup | Donor tabs |
| `canvas` | canvas | AXGroup | Canvas |
| `strict-canvas` | canvas | AXGroup | Strict canvas |
| `file-drop` | drag | AXGroup | File drop |
| `file-source` | drag | AXImage | Donor card |
| `fridge-area` | drag | AXScrollArea | Fridge area |
| `shelf-area` | drag | AXScrollArea | Shelf area |
| `fridge` | drag | AXTable | Fridge |
| `shelf` | drag | AXTable | Shelf |
| `attached-alert` | dialogs | AXButton | Attached alert |
| `sheet-cancel` | dialogs | AXButton | Cancel |
| `choose-file` | dialogs | AXButton | Choose file |
| `inside-popover` | dialogs | AXButton | Inside popover |
| `sheet-ok` | dialogs | AXButton | OK |
| `open-sheet` | dialogs | AXButton | Open sheet |
| `save-file` | dialogs | AXButton | Save file |
| `second-donate` | dialogs | AXButton | Second donate |
| `second-window` | dialogs | AXButton | Second window |
| `show-alert` | dialogs | AXButton | Show alert |
| `show-popover` | dialogs | AXButton | Show popover |
| `sheet-name` | dialogs | AXTextField | Name on the bag |
| `second-name` | dialogs | AXTextField | Second name |
| `big` | big | AXScrollArea | Big area |
| `advice` | labels | AXTextArea | Advice |
| `spaces` | labels | AXButton | (two spaces) Spaces (two spaces) |
| `long` | labels | AXButton | (16 times "Very long label ", then "end") |
| `combining` | labels | AXButton | Café |
| `two-lines` | labels | AXButton | Line one⏎Line two |
| `quotes` | labels | AXButton | Say "yes" \ no |
| `mixed` | labels | AXButton | Type O דם 7 |
| `hebrew` | labels | AXButton | תרומת דם |
| `arabic` | labels | AXButton | تبرع بالدم |
| `japanese` | labels | AXButton | 献血する |
| `flag` | labels | AXButton | 🇧🇷 Brazil |
| `joined-emoji` | labels | AXButton | 👩🏽‍⚕️ Nurse |
| `emoji` | labels | AXButton | 🩸 Donate 🩸 |
| `rtl-check` | labels | AXCheckBox | موافق |
| `rtl-slider` | labels | AXSlider | كمية الدم |
| `rtl-field` | labels | AXTextField | שם התורם |
| `door` | changes | AXButton | Open the fridge |
| `still` | changes | AXButton | Still |
| `blinker` | changes | AXGroup | Blinker |
| `choice` | letter | AXButton | Allow |
| `open-inks` | letter | AXButton | Open inks |
| `show-news` | letter | AXButton | Show news |
| `red-ink` | letter | AXButton | Red ink |
| `swap-later` | letter | AXButton | Swap later |
| `letter` | letter | AXTextArea | Letter |
| `cover-text` | Cover | AXTextArea | Cover text |
| `show-question` | welcome | AXButton | Ask |
| `show-tip` | welcome | AXButton | Show tip |
| `show-welcome` | welcome | AXButton | Show welcome |
| `welcome-name` | welcome | AXTextField | Name |
<!-- native controls -->

### What the pages hold

- **`buttons`**: `disabled` never answers. `confirm` is the default button, so Return presses it. `pin` stays down, and its value is true or false. `save-1` and `save-2` have the same title. `reveal` is hidden until the pointer is in `hover-box`, or until the accessibility action AXShowAlternateUI. `unit-7` has the custom actions "Discard" and "Print label". `far-below` is outside the visible part of `button-list`. `outside` lies left of the window. `late` appears after "Show later". `hang` stops the main thread for the time in `hang-seconds`.
- **`text`**: `amount` takes a whole number from 0 to 500. `unit-number` gives its value to the app only when editing ends; `saved-unit` shows what the app has.
- **`choices`**: `partial` goes through `on`, `off` and `mixed`. `rh-factor` has Positive, Negative, a separator, Weak D and Unknown (disabled). `more` has Print and Export. `city` has Austin, Berlin, Cairo, Delhi and Osaka. `volume` goes from 0 to 500, `speed` from 0 to 4 in steps, `level` from 0 to 100 and stands upright. `bags` goes from 0 to 10. `bag-size` has Small, Medium and Large. Both dates start at `2026-01-15`.
- **`table`**: 500 rows, `Donor 001` to `Donor 500`, with Name, Type and Units. Edit a name in its cell: the row changes when editing ends. A click on a header sorts.
- **`outline`**: `Room 1` to `Room 3`, each with 4 shelves (`Shelf 1.1`), each with 5 bags (`Bag 1.1.1`). Room 1 starts open.
- **`scroll`**: `tall` has 100 lines and `wide` has 40 columns. `inner` scrolls in both directions inside `outer`, which also scrolls in both directions.
- **`tabs`**: First, Second and Third, each with one button.
- **`canvas`**: `canvas` takes the first click on a window in the background. `strict-canvas` does what macOS does by default: the first click only wakes the window.
- **`signin`**: the fields User name (`user-name`) and Password (`pass-word`) and the button `sign-in`, as in each sign-in window.
- **`form`**: the fields Title and Status, whose words make AutoFill of macOS 26 look at them, beside a canvas with the name Side.
- **`paper`**: draws the text that it gets by keys, and shows no control to other programs: they see a window with its buttons and its title. Each `change` of `paper` holds the whole text.
- **`painted`**: draws the buttons Save, Reconcile and Remove, and a row with a second Remove, and shows no control to other programs. `press` of `painted` has the name of the button as its value.
- **`welcome`**: `show-welcome` opens a window named `Welcome to` and the name of the app, `show-question` one named `Keep this bag?`, and `show-tip` one named `Tip of the Day` without a close button. Each one keeps the keyboard of the whole app until Escape, `welcome-later` or its close button closes it. Then `show-welcome` answers with the title.
- **`drag`**: `shelf` holds Bag A to Bag E and `fridge` holds Bag Z. Drag rows inside a list or between them. `file-source` gives a real file, `donor-card.txt`, to a drag, and `file-drop` takes files.
- **`dialogs`**: `open-sheet` opens a sheet with `sheet-name`, `sheet-cancel` and `sheet-ok`. `show-alert` opens an alert for the whole app and `attached-alert` one on the window, both with Discard and Cancel. `choose-file` opens the open panel and `save-file` the save panel, which writes a real file. The `answer` line has the button that ended the dialog. `second-window` opens a window with a fixed size of 360 by 200.
- **`big`**: `group-1` to `group-50`, each with 99 buttons: `item-1` to `item-4950`. With the groups that is 5,000 elements.
- **`labels`**: names from right to left, emoji, a line break, quotes, spaces at both ends, and one very long name. `advice` is a text with the link "Clinic", and a click on the link gives a `press` with the address as `value`.

- **`changes`**: a press of `door` changes its name to "Close the fridge", and the next one back. `still` never changes. `blinker` takes another gray every 30 ms.
- **`letter`**: `letter` holds 130 lines, about 13,000 letters, and the word ZEBRA77 near the end. `swap-later` turns the button `choice` from "Allow" into "Erase" after the time of `--delay`, with the same size at the same place, and writes `appear`. `open-inks` opens the panel "Inks", which floats over all normal windows, with the button `red-ink`. `show-news` opens a bubble that draws its text and has no control, as "update available" in LibreOffice.

The main window can go from 480 by 360 to 1100 by 760. `status` shows the last control event, so a picture of the window shows it too.

### Menu bar

| Menu | Items |
| --- | --- |
| Donor | About Donor, Hide Donor ⌘H, Quit Donor ⌘Q |
| File | New Bag ⌘N, Open… ⌘O, Save ⌘S, Save As… ⇧⌘S, Close Bag ⌘W, Close All Bags ⌥⌘W (shown in place of Close Bag while Option is down) |
| Edit | Undo ⌘Z, Redo ⇧⌘Z, Cut ⌘X, Copy ⌘C, Paste ⌘V, Select All ⌘A |
| Blood | Keep Cold ⌘K (checked at the start; its `pick` line has the new `value`), Out of Stock (disabled), Type > A > Positive ⌘1 and Negative ⌘2, Type > O > Positive and Negative (disabled), Recent Bags > Bag 41 and Bag 42 (filled only when the menu opens), Sync, Sync (two items with one title: `index` tells them apart) |
| Page | One item for each page, Buttons ⌃1 to Drag ⌃9, then Dialogs, Big, Labels, Changes and Letter |
| Window | Minimize ⌘M, Zoom |
| Help | Donor Help ⌘? |

`context-box` opens a context menu: Copy Label, Move to Fridge, Locked (disabled), Send To > Clinic and Lab.

## Cover

One text view, `cover-text`, holds the keyboard. A test types into it while the driver works in the background, then compares its last `change` value with what was typed. In a good background test, the log of Cover has no `inactive`, no `resign_key`, no key that the test did not type, and no new `front_app`, `front_window` or `pointer` line after the start.

## front

```json
{"app":{"name":"Cover","pid":812,"bundle_id":"dev.blooddrive.cover"},"window":{"window_id":71,"owner":"Cover","pid":812,"title":"Cover","frame":[180,130,800,640]},"focus":{"role":"AXTextArea","id":"cover-text","description":"Cover text","value":""},"pointer":{"x":512,"y":384}}
```

`focus` needs the Accessibility permission. Without it, `focus` is null and `focus_error` is `no_accessibility_permission`. The other errors are `no_front_app`, `nothing_focused`, `app_does_not_answer` and `ax_error_N`. The window title needs the Screen Recording permission and stays out without it.

## Web page

`http://127.0.0.1:8765/?app=NAME&page=fields,choices&delay=2`

- `app` goes into each log line. Give each browser its own name.
- `page` picks sections by the names in the table. Without it, all sections show and the page is longer than the window.
- `delay` is the time in seconds until the late button appears.
- `stall` is the time in seconds that the page stops once, when "Notes" holds 200 characters, or as many as `stall_at` says.

The page sends each line and waits for the server before it goes on, so a line is in the file before the next thing happens.

The two controlled inputs behave like inputs from React. Their state is the truth, and a write to `.value` that comes without a real `input` event does not reach the state. Look for a `state` line, or read "State: …" beside the field. `controlled-code` makes the text upper case and keeps 6 characters. `sleepy-name` loses the first letter that comes, once.

On the page `letters`, a press on one of the twelve letters hides the list and shows only `close-letter`. That button brings the list back with the same names. `find-letter` is a text field with the role of a combo box, as the search field of many pages. Return in it hides the list too.

`cross-frame` comes from another site (`localhost` in place of `127.0.0.1`), so Chromium gives it its own process. "Open window" opens a small window with the title "Donor frame". In the table, the sections `frame`, `cross` and `window` stand for the inside of `frame`, the inside of `cross-frame` and the small window.

`knob` follows the pointer from 0 to 200, and the arrow keys move it by 10. `shelf` and `fridge` use the drag and drop of HTML.

<!-- web controls -->
| Id | Section | Element | Name |
| --- | --- | --- | --- |
| `donate` | buttons | button | Donate |
| `disabled` | buttons | button | Disabled |
| `save-1` | buttons | button | Save |
| `save-2` | buttons | button | Save |
| `icon` | buttons | button | Blood drop |
| `role-button` | buttons | div | Plain button |
| `hover-box` | buttons | div | Hover box |
| `reveal` | buttons | button | Reveal |
| `context-box` | buttons | div | Context box |
| `context-menu` | buttons | div | Context menu |
| `copy-label` | buttons | div | Copy Label |
| `move-to-fridge` | buttons | div | Move to Fridge |
| `show-later` | buttons | button | Show later |
| `late` | buttons | button | Late |
| `hang-seconds` | buttons | input | Hang seconds |
| `hang` | buttons | button | Hang |
| `show-alert` | buttons | button | Show alert |
| `open-window` | buttons | button | Open window |
| `link` | buttons | a | Jump to end |
| `full-name` | fields | input | Full name |
| `passcode` | fields | input | Passcode |
| `email` | fields | input | Email |
| `amount` | fields | input | Amount |
| `search` | fields | input | Search donors |
| `donation-date` | fields | input | Donation date |
| `volume` | fields | input | Volume |
| `attach` | fields | input | Attach file |
| `read-only` | fields | input | Read only |
| `disabled-field` | fields | input | Disabled field |
| `notes` | fields | textarea | Notes |
| `story` | fields | div | Story |
| `controlled-name` | controlled | input | Controlled name |
| `controlled-code` | controlled | input | Controlled code |
| `sleepy-name` | controlled | input | Sleepy name |
| `refrigerated` | choices | input | Refrigerated |
| `blood-type` | choices | fieldset | Blood type |
| `type-a` | choices | input | Type A |
| `type-b` | choices | input | Type B |
| `type-o` | choices | input | Type O |
| `rh-factor` | choices | select | Rh factor |
| `allergies` | choices | select | Allergies |
| `city` | choices | button | City |
| `city-list` | choices | ul | Cities |
| `city-austin` | choices | li | Austin |
| `city-berlin` | choices | li | Berlin |
| `city-cairo` | choices | li | Cairo |
| `city-delhi` | choices | li | Delhi |
| `city-osaka` | choices | li | Osaka |
| `letter-ada` | letters | button | Letter from Ada |
| `letter-berta` | letters | button | Letter from Berta |
| `letter-clara` | letters | button | Letter from Clara |
| `letter-dora` | letters | button | Letter from Dora |
| `letter-edith` | letters | button | Letter from Edith |
| `letter-frieda` | letters | button | Letter from Frieda |
| `letter-greta` | letters | button | Letter from Greta |
| `letter-hilda` | letters | button | Letter from Hilda |
| `letter-ida` | letters | button | Letter from Ida |
| `letter-johanna` | letters | button | Letter from Johanna |
| `letter-klara` | letters | button | Letter from Klara |
| `letter-lena` | letters | button | Letter from Lena |
| `close-letter` | letters | button | Close letter |
| `find-letter` | letters | input | Find a letter |
| `bag-count` | numbers | select | Bag count |
| `tall` | scroll | div | Tall list |
| `wide` | scroll | div | Wide strip |
| `outer` | scroll | div | Outer area |
| `inner` | scroll | div | Inner area |
| `corner` | scroll | button | Corner |
| `outer-end` | scroll | button | Outer end |
| `shelf` | drag | ul | Shelf |
| `bag-a` | drag | li | Bag A |
| `bag-c` | drag | li | Bag C |
| `bag-d` | drag | li | Bag D |
| `bag-e` | drag | li | Bag E |
| `fridge` | drag | ul | Fridge |
| `bag-b` | drag | li | Bag B |
| `bag-z` | drag | li | Bag Z |
| `file-drop` | drag | div | File drop |
| `knob` | drag | div | Knob |
| `canvas` | canvas | canvas | Canvas |
| `frame` | frames | iframe | Same site frame |
| `cross-frame` | frames | iframe | Other site frame |
| `arabic` | labels | button | تبرع بالدم |
| `hebrew` | labels | button | תרומת דם |
| `japanese` | labels | button | 献血する |
| `emoji` | labels | button | 🩸 Donate 🩸 |
| `joined-emoji` | labels | button | 👩🏽‍⚕️ Nurse |
| `rtl-field` | labels | input | שם התורם |
| `shadow-donate` | shadow | button | Shadow donate |
| `shadow-name` | shadow | input | Shadow name |
| `frame-donate` | frame | button | Frame donate |
| `frame-name` | frame | input | Frame name |
| `cross-donate` | cross | button | Cross donate |
| `cross-name` | cross | input | Cross name |
| `window-donate` | window | button | Window donate |
| `window-name` | window | input | Window name |
<!-- web controls -->

`test.sh` compares both control tables with the apps, so a control that changes without its row here fails the test. It also fails if the log has a field or an event that the section "The log" does not name.
