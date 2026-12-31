# Linux facts

Learned in `./drive linux` (Debian 13: Xorg and Xvfb 21.1.16, Xwayland 24.1.6, GTK 3.24, GTK 4.18, Qt 6.8.2, Chromium 156), unless a line says otherwise. Each command and guard in `driver/linux` rests on one of these. `./drive linux proofs` holds them. [docs/linux.md](../linux.md) has the design and the order of the work.

## The second pointer and keyboard

XInput 2 lets a program add a master pointer and a master keyboard, and XTEST moves them. We call the two a pair. The apps get real events from it, and the person's pointer and focus stay.

- **`XISetClientPointer` ties our connection to the pair.** Every XTEST request of that connection then comes from the pair. The setting belongs to one connection, so each new one needs it.
- **The keyboard's focus stays "the window under the pointer" (1).** A real focus on the target makes Openbox and Xfwm draw its title bar as active.
- **A window manager listens for the first press on a window** and raises it. A passive XInput 2 grab of ours on the same window, for our pointer only, comes first, and `ReplayDevice` then skips the listener of the window manager. With the person's pointer this fails: the window comes to the front. So the replay needs the pair.
- **Covered windows get the press through a hole**: each window above gets one pixel without input (`SHAPE`, kind 2) for the time of the press.
- **An app with Qt asks for the front** when a press finds it without focus. A `FocusIn` through `SendEvent` with an empty mask reaches only that app. Send it 50 ms before the press, and `FocusOut` after. `_XEMBED_INFO` on a window says that Qt made it.
- **Chromium before 160, and Electron with it, hears only the newest master keyboard** (`ui/events/devices/x11/touch_factory_x11.cc`, issue 573208179). While a pair exists, the person types into it in vain. `x_chromium_version` reads the version from the program file. A hidden child of the root window with the title "Chromium clipboard" marks each of its connections.
- **Signs come from the layout of the person.** Apps read that one also for keys of our keyboard, and a change of the layout holds at once. A sign on no key, such as an emoji, borrows a key without a sign for that time (`with_signs`). An app looks the key up when it reads the press, so give the key back only after the app has answered a ping.
- **One connection can use several pairs in turn.** XTEST sends from the pair that the connection follows at that moment, so `follow` comes before each `fake`. `with_all_hands` makes the pairs for one action, and the second and later ones go away right after it. Their names are "Blood Drive 2" and so on. `mend` and `tend` find them by these names, also those of a program that was killed.
- **An X server gives numbers below 256 to its devices** (`MAXDEVICES`, the same in Xorg 1.20 and 21.1 and in Xwayland 24.1), and a pair takes four. On a full server no pair can go again, because `pass_pair` needs room for one more. So `with_all_hands` leaves that room free, and refuses with `too_many_pointers` before it makes a pair.

## Taking a pair away

A wrong end of a pair can end an app of the person, or the X server. `drop_pairs` holds all of this:

- **Qt 6.5 and newer dies** when a master goes together with its test devices (QTBUG-146876). The server takes test devices off a master that is switched off, for good. Qt looks at the devices again only when a master comes or goes. So we switch off and on, and then a second pair comes and goes in one request. After that Qt knows no test devices.
- **GTK 3 dies** when it sets the cursor of a pointer that is gone. So the pointer goes outside of every window, and then all apps read their events. `apps_have_read` asks each one: apps answer `_NET_WM_PING`, and Qt answers a request for its selection also without a window.
- **GTK 3 dies a second way**: when its window gets the keyboard, it asks for the place of each pointer that it knows (`XIQueryPointer`), and `XI_BadDevice` ends it when ours is gone by then. This is the person's app, right after Chromium took the front for a new tab and the guard gave it back: 2 of 3 turns killed it, and 4 of 43 with the longer belief below. So `drop_pairs` compares the window with the keyboard before and after `apps_have_read`, with the server held, and starts again when it changed. After that, no turn did (`press_key/new_tab`, `computer/new_tab`). COSMIC gives the front back within 4 ms, and there the person's app with X11 still died in 6 of 17 runs of `press_key/new_tab`. The pair was still there when it died: the app got the keyboard after it had read its events and before the step that switches the pair off and on, and it asked for the pointers in the moment of that step. Look at the time of each step before you guard the last one: a count of each `FocusIn` and `FocusOut` before the pair goes left 2 of 8 runs dead. Now `drop_pairs` compares the window with the keyboard before the off and on too, and 16 of 16 runs passed (`./drive linux cases --wm cosmic --ours press_key/new_tab computer/new_tab`, on 2026-12-30).
- **The server puts a pointer that is new, or that it switches on again, into the middle of the screen** (`InitializeSprite` in `dix/events.c`). No event tells that. The next window that moves lets the pointer into the app below, and the agent's own cursor is such a window. So the jump to the resting place goes out in the same write as "on". This fault looked like "Chromium comes to the front" for a day: the app in front had died, and Chromium was the next one. When the front changes in a test, first look whether the front app still runs.
- **The X server dies** when an app asks for the place of a pointer that is switched off, or when the connection of a pointer without a keyboard asks for the focus. So off and on go out in one write, and our connection first follows the person's pointer again.
- **Xwayland ignores `GrabServer`, and one write is not one piece there.** The server takes turns with a slice of 5 ms. On a busy computer that ends in the middle of our write, and an app looks. Our first version showed the second pair for that moment, and Qt ended in all six runs under load. Only one request is one piece. Ask before each step what an app would do that looks right after it.
- **A program that ends right after its last request can lose it.** End with `settle`.

After a change here, run `./drive linux proofs --long 60` on each desktop. It acts hundreds of times beside Chromium, Qt and `restless3`, a GTK app in the middle of the screen that sets its cursor and moves a small window every millisecond, while two busy programs take the processors. Then it checks that all of them run.

## Turns, and what a killed program leaves

- **A program can die between press and release.** The server then keeps the button down, the next click becomes the end of a drag, and the holes in the windows above stay. So `with_hands` writes each change into a property of the root window before it makes it, and `mend` reads them first of all. It lets go at the old point, because the app else sees a drag.
- **The person's own pointer and keyboard keep a button or a key down too** when a program dies during a foreground action. `take_free` writes what the action will hold into the property `_BLOOD_DRIVE_HELD` with the number and the start time of the program, and `give_back` ends it. `mend_person` lets go of what a dead program left. It leaves the property of a running one alone.
- **The server adds a modifier that waits or stays to each key of ours.** After a ctrl of sticky keys, the first letter of a text runs a shortcut, and Caps Lock turns the letters around. `take_free` takes both away with XKB `LatchLockState`, and `give_back` returns them. XKB answers no request before `UseExtension`. A modifier key that is really down belongs to the person: the action waits 500 ms, and then refuses with `hands_busy`.
- **A foreground text goes into GTK 3 through accessibility**, so a case about keys needs a line field of Qt or a page. `"route": "global_input"` in the case proves the way.
- **Two programs need a lock.** `GrabServer` does not hold under Xwayland. `take_turn` puts a passive grab of button 255 with all modifiers on the root window: only one connection can have it, nobody has that button, and the server gives it back when the connection ends in any way.
- **An app that hangs keeps the pair.** `drop_pairs` needs an answer from every app, so it gives up after 2 seconds and says so in `x.owes`. Call `tend` until that is false. A pair that stays makes the person type into Chromium in vain.
- **`keep_keys` saves what the person types meanwhile.** While a deaf Chromium has the focus, the server holds the keys and Chromium gets them in their order when the pair is gone. When the person went on to another program, `give_keys` drops them: a page's text must not land in a terminal.

## AT-SPI

- **`org.a11y.Status IsEnabled` must be true before Chromium and Qt start.** They ask once.
- **Chromium builds its tree only after somebody calls `GetAttributes`** on its application element (from Cua Driver, `wake_once`).
- **Without a compositor a covered page of Chromium stops drawing** and calls itself hidden. `RedirectWindow` of the extension Composite keeps it drawn. The thread of `awake.blood` does that for each page that an agent reads or works in, until 15 seconds after the last work.
- **Chromium tells accessibility about new places about every 150 ms.** A place that stays the same for 100 ms can still be an old one.
- **`GetAll` on an element ends an app with Qt 6.8.2.** Ask for one property at a time, many questions in one write.
- **`GetActions` gives empty names.** Ask `GetName` for each action.
- **Each toolkit counts places from another corner.** `GetExtents` for the screen gives the frame of the window manager in GTK 3, the window without it in Qt, and the window with its shadow in Chromium. GTK 4 says 0,0 for every window. `XWindow.frames` has all three, and `a11y_match` takes any of them. In a native Wayland window the places on the screen are 0,0 as well, and the ones in the window are right.
- **Find a window by title and place together.** Two windows of one app can have the same title and size. When neither tells them apart, refuse with `ambiguous_window`: the first one is a guess.
- **Chromium offers no `EditableText`**, in no field. `write` and `insert` say `not_writable`. Send keys.
- **`InsertText` counts the length in bytes, and Qt counts it in UTF-16 units.** Qt counts the caret so too. With the wrong unit an emoji cuts the text or lands inside another one.
- **`GetText(0, -1)` gives nothing for an entry of GTK 4.** Ask `CharacterCount` first. GTK 4 also refuses `SetCaretOffset`, and moves the caret behind the new text by itself.
- **`EditableText` goes past the checks of a field of one line in Qt.** The write is `QLineEdit::setText`: no validator and no input mask looks at the text, and the app hears no `textEdited`. So `skips_checks` sends keys there, and refuses where the agent has none. The area `QPlainTextEdit` has no such checks.
- **An empty input mask of Qt shows its fixed signs**, as "//" or "__/__/____", with the caret at 0. Behind them it takes nothing, so `is_blank_mask` leaves the caret there. Qt ignores a caret behind the last place without an error.
- **A text field with suggestions has the role `combo box` too**, for example the search field of a page. It has the state `editable` and the interface `Text`, and a real list has neither. So it takes text like a field, and Return and space go to it (`linux_kind` in `setting.blood`, `types` in `keypress.blood`).
- **The list of a closed combo box of Qt marks an item and the app keeps its old choice.** The name of the combo box is the choice. The wheel over the closed box moves it, and `GrabFocus` gives it no keyboard.
- **The action `toggle` of Qt changes a radio button without a click**, so an app that waits for `clicked` hears nothing. Click it by position.
- **A label inside a button of GTK 4 has the name of the button.** Take the one that is no label.
- **The items of a closed menu are in the tree of GTK**, and their action works while the menu stays closed.
- **`CurrentValue` of the interface `Value` takes a number while the window is covered**, in GTK and in pages of Chromium. The parts of a date in a page answer True and stay as they were, so read back and type the parts.
- **`SelectChild` counts the lines of a menu too**, and works on a closed list of GTK. The items of a `<select>` have the action `select` instead, and `SelectChild` does nothing there.
- **GTK and Qt give each scroll bar a number.** GTK 3 and 4 count points and take a new `CurrentValue`, so a page is exact. The greatest number of GTK 4 is the whole length before 4.22, and its bar stops one view before that. Since 4.22 it is the place where the bar stops. Qt names no direction, lays a box around each bar, and shows no bar for a list.
- **Chromium and Qt tell the true place of content that is out of sight**, without the state `showing`. So the ends of a page part are known before the scroll. GTK gives such an element the place -2147483648.
- **One turn of the wheel** goes `size^(2/3)` points in GTK (34 for a height of 200), three steps of the bar in Qt, and 53 to 120 points in Chromium. Turn once, measure, then send the rest.
- **The calendar of GTK 3 has no interface at all**, so nobody can read or set its day.
- **GTK 3 never says "checkable".** The role tells of a check box that is off.
- **Tell an app that starts from one that hangs by its age and its ping.** Both are missing on the accessibility bus. An app without elements that answers `_NET_WM_PING` takes clicks by position (`linux_lost`).

- **A control that is scrolled out of sight still has a place in GTK and Qt**, but not the state `showing`. `out_of_sight` tells it from one on a closed tab. A new file chooser shows its fields some 100 ms before their labels, so `linux_nodes` looks again.
- **A click at a point that is read back asks the app before and after the click, and each question has its price** (`at_point` in `press.blood`). The look for the control under the point takes up to 2 s on an app that hangs. A window that hears no pointer gets that look in `on_linux` already, and a second look made a recorded click on a hung app take 6.1 s on COSMIC with native apps, and 3.1 s with one look (`together` in `harness/recording.blood`). The wait for a new text near the button ends later than the report waits for a new window, so the click asks how many windows the app names before and after, as a press does (`windows_named`): on Mutter `click/new_window` told of no window in one whole run without that.

### Pages in apps: WebKitGTK and Electron

Learned with WebKitGTK 4.1 and Electron 45.8.2, in `driver/linux/webkit.blood`.

- **A page of WebKitGTK lives in a process of its own**, so its elements have another name on the bus than the window around them, and no Application object. It needs no listener at the registry. The attribute `toolkit` of each element says "WebKitGTK".
- **WebKitGTK never answers `GetActions`.** The caller waits until its time is over, and the app looks as if it hangs. Ask `GetName(0)` of `Action`.
- **WebKitGTK tells most roles only as a number.** `GetRoleName` is empty there and `GetRole` works. `AccessibleId` is a number of its own; the id of the page is in `GetAttributes`.
- **WebKitGTK counts places from the corner of the view, also for the window.** The screen gives the true place. The frame of the page (`scroll pane`) goes away with the content, and its scroll bar has a number from 0 to 1. `frame_back` puts the frame back with that number.
- **An element of WebKitGTK says `showing` also when it is scrolled away**, and the frame of the page never says it.
- **A page of WebKitGTK drags with the pointer of the person.** It does not tell GTK which pointer began, and GTK takes the first one for the whole session. The drop would come with the next click of the person. So `end_strayed` ends the session with the key Escape, which GTK keeps for itself meanwhile. An active grab by somebody else shows without a grab of our own: `XIGrabDevice` with a window that is not mapped says "already grabbed" or "not viewable".
- **Chromium and Qt take every pointer for drag and drop** and follow the one that began. A taken pointer proves nothing there.
- **Electron asks for the front when a press or a key finds it without the keyboard**, as Qt does. `seeks_front` tells both that they have it.
- **Electron lays an empty panel without a name over its whole page.** `RollMap.below` looks through it.
- **Chromium gives each box two actions**, `doDefault` or `clickAncestor`, and `showContextMenu`. `clear_boxes` takes them away from boxes without a name, or each of them would be a control.

## The keyboard inside a window

- **`GrabFocus` brings the window to the front** in GTK 3, and in Chromium unless that believes it has the keyboard already. So `as_focused` sends Chromium a `FocusIn` of its own first, and waits for the answer to a ping: a busy Chromium takes longer than any fixed time to read it. Qt never raises. GTK 4 refuses the call. A field of GTK gets a click by the agent's pointer.
- **Tab in the last field of a page brings Chromium to the front**: the keyboard goes on to the browser's own bar, and the browser shows its window for some 50 ms. So `LinuxSetting.text` presses no Tab in a page behind the front. The page hears that its window lost the keyboard right after the last letter, and it fires `change` and `blur` then.
- **Podman answers in other words than Docker**: "no such container" in lower case, no `/.dockerenv` but `/run/.containerenv`, and `docker build` needs `--load`. `tools/linux_machine.blood` knows both.
- **Chromium takes the front for a new tab**, whatever the input was: `NewTab` in `chrome/browser/ui/browser_commands.cc` activates the window. The guard gives the front back within milliseconds. Chromium works through the click later than it answers, so `XWire.linger` leaves it the belief 100 ms longer. After that the window says of no control that it has the keyboard, until it believes again (`still_keyed`).
- **A page that loads swaps its document**, so the control with the keyboard is gone between the look and the key. `press_on_linux` looks once more when the agent named only the window.
- **A covered app says which control is `focused` only after such a `FocusIn`.** Ask inside `as_focused`.
- **A field of Chromium without the keyboard says that its caret is at -1**, and it takes `SetCaretOffset` only with the keyboard.
- **A field of GTK or Qt ends its work only while it believes that its window has the keyboard.** A Tab or Return from behind commits nothing without `as_focused`.
- **Tab in the file chooser of GTK completes a file name** and stays in the field.
- **The state `multi line` holds in all four toolkits.** A read-only field of Qt still says `editable`, so look at `read only` first.
- **Chromium shows a new text only after it has worked through all keys that wait**, about 200 in a second in the test machine, and 60 while two other test machines run on the same Mac. Long texts go out in parts of 100, and each one must show before the next.
- **Chromium takes no tab as a character.** Every sign for it becomes the key Tab, which leaves a plain area. An editor in a page keeps the keyboard and writes a tab.
- **A busy Chromium works through many turns of the wheel later than its place rests.** After 30 pages its place stood still for more than 300 ms in the middle of the way, and the reply held a part of the way and no word about the end (COSMIC, beside two cases of `parse_visual_regions` on a loaded computer, 3 of 7 runs). `RollTrail.follow` waits until the content moved by all turns or rests at its end, for 4 seconds at most, and the reply says so when neither came.
- **GTK opens its file chooser as a window of its own** with the field `Name:`. A new dialog lies on top for up to 60 ms under Mutter, and the keyboard stays where it was.

## Apps

- **A process says who it is better than its window does.** `owners` first compares the command of the process with `Exec` of each desktop file, then the class of X with `StartupWMClass`, the id and the program. Several entries of an office share one process, and only the class of each window tells them apart.
- **Debian has a desktop file for the bare interpreter** (`python3.13.desktop`, in a terminal). It would own every script, so an app in a terminal needs the same words and no more.
- **`Fs.resolve("/proc/PID/exe")` answers with a path when the process is gone.** Use `read_link`, which fails. Linux writes ` (deleted)` behind a program whose file an update took away.
- **The image of Debian has no `mimeapps.list`, and the one of COSMIC no `mimeinfo.cache`.** A desktop opens a type with the first app that names it then, so `opener_of_type` reads the lists, then the caches, then `MimeType` of each desktop file.

## Windows

- `_NET_WM_PID` is missing for old programs and wrong in a sandbox. `LocalClientPID` of the extension X-Resource knows the process from the socket, so `windows_of` asks for both and takes that one.
- A click with the second button opens the menu of Chromium as a window above all others, also when Chromium is covered. The person sees it.
- A window can begin left of the screen. A place that the agent did not choose, such as the one for keys, comes from the part that is on the screen (`x_first`).
- A menu of an app can close between two of our requests. `BadWindow` for a window above the target is no failure.
- **Sway ignores the place that an X11 app asks for**, and Mutter keeps a window on the screen when a program moves it. Move it in a test with `move` in `harness/proofs.blood`.
- `ConfigureWindow` on a covered window and `_NET_CLOSE_WINDOW` leave the front alone on all four window managers. The place that comes out can differ by the frame, so read it back.
- **Mutter maximizes a window that asked for it at its start only with the first new frame**, and it raises each window that stops being maximized. `push_window` looks at the state before each try, and `Desk.stay` puts the person's window back on top after about 10 ms.
- **Openbox shows a minimized window on its way up.** Its place counts only when two looks agree, so `bring_to_front` waits for that.

- **An answer comes once.** After a refusal, `XWire.replies` still takes all other answers of the same question. Asking for one again waits 5 seconds for nothing, and that happened with each window that closed at the wrong moment.

## The cursor of an agent

- **Look at the pictures in `dist/linux/cursor/`**, also when all checks pass. A drop that was missing for one frame of its flight showed only there.
- **Under Wayland the X server draws nothing outside of the shape of a window, and Sway shows the whole picture all the same.** A shape that gets smaller leaves the old drop on the screen. So there `clip_glass` cuts nothing, and the picture itself is clear where a window covers the target.
- **The window manager of wlroots never shows a window of X11 whose first picture it read too early**, on Sway and on labwc. It learns of such a window on two lines: the X server tells it of the window, and Xwayland tells it of the surface and of each picture. wlroots 0.18.2 joins the two when the later news comes, and only from then on it waits for a picture (`xwayland_surface_associate`). A picture that it read before is lost. Xwayland 24.1.6 sends the next one only after the compositor asked for it, and Sway asks for none while it does not show the surface. The X server says that the window shows and holds the right picture, so no question to the X server finds the fault: only the screen does. With 12 busy loops on 8 processors a plain window of X11 stayed empty in 18 of 200 tries on Sway and in 11 of 100 on labwc, beside four loops of `swaymsg -t get_tree` in 7 of 200, and on a quiet computer in none of 100. One of the 18 cases of the cursor failed in 9 of 15 runs with 8 busy loops. `map_glass` shows the window with an empty shape, so the X server draws nothing and Xwayland sends no picture, and it makes a helper window after that. The window manager asks for two kinds of events on each new window (`xwayland_surface_create`), and "all event masks" of `GetWindowAttributes` tells that to everybody. A helper with that mark says that the manager read all earlier news, and `lift_veil` takes the shape away: no window of 100 stayed empty then, on both desktops and under each load. The mark came after about a millisecond, and after 6 ms at the most beside the busy loops. What does not tell it: `_NET_CLIENT_LIST` (wlroots writes it and sends it with its next message, so it came late or never), and `_XWAYLAND_ALLOW_COMMITS` (BadAccess for a program that is not the window manager). To take the window off the screen and show it again repairs it, and can meet the same order again. (Held by `cursor_again` in `harness/wayland.blood`, which loses about 5 of 100 cursors without the wait.)
- **Mutter and KWin draw a window that no window manager handles in front of all others**, whatever the order on the server says. A fight about the order never ends, so `clip_glass` cuts out what covers the target.
- **A picture over 256 KB needs several requests**, and a compositor can draw the screen between two of them. `show_glass` puts them together in a pixmap and copies it once.
- **A window that moves takes its cursor along in the memory too.** Draw from the changed cursor, or the drop stays at its old place inside its moved window.
- **GTK 3 does show a tooltip for the agent's pointer**, and only in the app in front.
- **A cursor window opens and closes all the time**, so each list of windows can meet one that is gone.
- **Without a compositor nothing shines through a window.** On Openbox the window of the cursor has the shape of the drop alone, so a glow and a halo never show. `soft_not_drawn` asks `has_effects`, and the replies of `set_agent_cursor` and `set_config` name them in `not_drawn`. The cases expect no glow and no halo there (`FLAT` in `harness/run_cases.blood`).

- **A window manager holds the pointer after a press that raises a window**, and the server keeps all later events until it lets go. A move of the pointer in that time takes the release with it: the app sees the button go up at the place of the move, and closes the menu that the press opened. `thawed` waits until the server says that the button is up. Mutter on a busy machine lost 5 of 8 menus without it.

## Drags and drops

- **An app looks for the drop target under the pointer itself**, so a covering window would get the drop. `haul` opens the next hole before each move and closes the last one behind it, in one grab of the server.
- **An app that starts drag and drop takes the selection `XdndSelection`.** XFIXES tells that at once, for toolkits and browsers alike. Without that event it is a plain drag.
- **Several pointers share the holes** (`XWays` in `x11_together.blood`). A window gets its first shape back only once, so one record holds the cuts for all pointers, and a pixel closes when no pointer stands there any more.
- **No event says which pointer started drag and drop.** GTK 3 listens for Escape on the keyboard of that pair until the end, and `is_key_taken` finds the listener. GTK 4 has none, and there each pointer can end the drag. So `glide_escape` sends Escape first, and each pointer that perhaps drags lets go outside of all windows. Nothing drops then.
- **An app of Qt or Chromium has the keyboard in one window at a time.** With several windows, `pretend_focus` goes out right before the press in each of them.
- **A title bar that the app draws itself sends `_NET_WM_MOVERESIZE`**, and the window manager then takes the person's pointer for the move. `haul_steps` ends that move (direction 11) and places the window with `_NET_MOVERESIZE_WINDOW` at each step.
- **Chromium brings its window to the front after a drop**, and so do window managers after such a title bar. `hold_front` gives the front back, and the cases allow 100 ms for it.
- **GTK 3 joins the moves of one frame**, so an app sees fewer steps than went out. Its test app switches that off. An entry of GTK 3 takes no press in its margin: 3 points inside reach nothing, 11 do.
- **GTK 4 looks for the drop target once for each picture, and Mutter tells a covered window only about every 100 ms that its picture was drawn.** A release that comes sooner drops nothing. Until the answer to a move is there, GTK 4 also forgets each further move (`GDK_DRAG_STATUS_MOTION_WAIT` in `gdkdrag-x11.c`), so a longer rest does not help when the last one falls into that gap. The pointer rests over the last point in parts of 100 ms, with a move of one pixel after each (`x_nudges`).

## Windows, dialogs and menus that come late

- **A read that ran out of time must still ask for the texts of its fields.** On a busy computer the tree took the whole second, and a field with a text then came back empty.
- **Under Mutter a menu window comes up to 150 ms after the press.** `opened_menus` waits for it, or the front goes back and closes the menu.
- **A control that is missing from a read need not be gone.** `Walk.fill` leaves out what is not on the screen, so it says `node_budget`, and a check for "gone" stays unknown.

## Displays

- **The server holds every pointer inside of the displays that show something.** The screen can be larger than they are, for example with one low and one high display, and a click between them lands at the nearest edge. So `XWire.shows` asks for the displays and never for the size of the screen.
- **A monitor of RandR 1.5 without an output takes no pointer**, though `xrandr --setmonitor` makes one. An output without a screen that gets a mode does.
- **GTK, and with it Xfwm, ignores an output that had no screen when the server looked last.** Xfwm then keeps windows out of the new place. A question with `GetScreenResources` makes the server look again. Openbox, Mutter and KWin use the display at once. `_NET_DESKTOP_GEOMETRY` tells whether the window manager does.
- **Mutter sets a new display up by itself**, with the mode that it prefers, some hundredths of a second later. So `hold_layout` sets it again until nobody changes it any more.
- **A mode stays after the program that made it.** Its name is all that tells whose it is.
- **A fence (`CreatePointerBarrier` of XFIXES) stops only relative moves**, as a mouse makes them. A pointer that a program sets to a place goes through.
- **Xvfb has one output and never grows.** `Session(name, "xorg")` runs Xorg with its driver `dummy`, which has 16 outputs.

## Prompts and the lock screen

- **The server tells whether somebody holds the keyboard, without a side effect.** It looks at that before it looks at the window. So `XWire.taken` asks for the keyboard with a window that is not on the screen: 1 is "somebody else has it", 3 is "your window is not there". No app hears of either.
- **`comm` has 15 bytes.** `xdg-desktop-portal-gtk` is `xdg-desktop-por` there. The link `/proc/PID/exe` is closed for a program of somebody else, and then `comm` and the first word are all there is.
- **`x11-ssh-askpass` writes no `_NET_WM_PID` and has no elements.** The server knows its process (`X-Resource`).
- **A question to a name on the bus can start its program.** `GetConnectionUnixProcessID` only answers. It also tells on which display the program is, because a second display of the same person can share the bus.
- **Ask the login service for the person and not for the process.** `/org/freedesktop/login1/user/self` has `Display`, the session at the screen. `GetSessionByPID` gives an agent in SSH the session of SSH.
- **The real agents of polkit run in the container.** They ask systemd for their session, and four lines in C answer in its place. `polkit-mate` shows its window only for an action that `EnumerateActions` lists.

## The desktop comes and goes

- **An agent in SSH has a `DISPLAY` that names another computer, or none.** `desktop_env` finds the desktop through `/proc/PID/environ` of the person's own programs. `systemd --user` never shows it: its environment is that of its own start.
- **The place of the socket must be the same for the agent and the app.** So `XDG_RUNTIME_DIR` stays as the agent has it, and only the words about the desktop change.
- **The X server listens at a file and at a name that no file has** (`@/tmp/.X11-unix/X0`), and its own library asks for the name first. When two desktops of one person run, the end of one can take the file of the other along: In about 1 of 100 starts of KWin the file was gone, and its end is the likely reason, which no run proved. All apps went on, and our program took the desktop beside it. `wire_enter` asks for both.
- **A plain `connect` waits for ever when the X server takes nobody in.** Use `wire_connect`, which ends after 5 seconds.

## Starting an app

- **An app that asks for the front twice wins against one request of ours** on Xfce, and the person's window came back only after 200 ms. Mutter does nothing with a request that reaches it in the first milliseconds after it gave the keyboard to a new dialog, and takes a later one: in 2 of 12 runs the requests after 3 and after 11 ms had no effect, and the one after 20 ms had. So the watch looks every 3 ms, and asks a window manager of X11 again after 6 ms (`put_back`, `BACK_WAIT_MS`). With a wait of 40 ms the person's window on Mutter was without the keyboard for 56 to 82 ms in 11 of 44 runs of `press_key/menu_shortcuts`. With 6 ms it was 0 to 22 ms in 12 runs, by the times that the X server wrote on the changes of `_NET_ACTIVE_WINDOW` (`./drive linux cases --wm mutter --ours press_key`, on 2026-12-30).
- **A watch that looks every 10 ms adds its own wait to the time.** The harness counted the whole time between two looks of `linux-harness witness watch` as time without the keyboard, and a look takes longer while a new window comes. The watch said 33 ms where the X server said 22 ms, and on a slower computer 85 and 131 ms where the server said 21 and 4 ms. So without Wayland the watch also tells the times that the X server wrote on each change of `_NET_ACTIVE_WINDOW` (`PropertyNotify`), and `active_away` measures with them. An event carries the number of our last request that the server had worked on. That number tells whether a change came before the answer that names the active window: without it one run counted a keyboard that never came back. With the looks alone `press_key/menu_shortcuts` failed on Mutter in 1 of 6 runs of the whole tool, with 57 ms. With the times of the server 8 of 8 runs passed (`./drive linux cases --wm mutter --ours press_key`, on 2026-12-30).
- **The time of the front has the same fault as the time of the keyboard.** `type_text/save_panel` failed on Mutter with the front away for 131 ms by the looks, where the X server said 39 ms for the active window, in one look (`./drive linux cases --wm mutter --ours`, on 2026-12-31). When each look that saw another front saw another active window too, the harness takes the time of the server for the front. A look that saw another front under the same active window still counts by the looks.
- **The keyboard on a window and the keyboard on its inner window are one place.** GTK keeps the keyboard on a small window inside its own window. A window manager gives the keyboard to the window itself, and GTK moves it inside when it has read `WM_TAKE_FOCUS`. `computer/panel` failed on Openbox with the line `active=8388611 focus=8388611` for 108 ms at the longest, where the first line had `focus=8388612`. The active window never changed in that case: 0 ms by the times of the X server (`./drive linux cases --wm openbox --ours`, on 2026-12-31). The keys of the person reach the app in both states, so `inner` in `harness/run_cases.blood` reads such a line as the first one. Which program moved the keyboard there in that run is not checked.
- **Read the wait for a processor before you blame the load for a time.** `/sys/fs/cgroup/cpu.pressure` and `nr_throttled` in `cpu.stat` of the test machine tell it. In the failed runs above the processes waited under 2 ms, and the kernel held the machine back 0 times, so the load was not the cause.
- **A time note in the code that is measured can hide the fault.** A note that wrote a file in the watch of the front delayed its first request by some milliseconds, and 64 of 65 runs passed with it. The times of the app's own log and of the harness's watch showed the pattern: 0, 40 or 70 ms, the steps of our own wait.
- **`DESKTOP_STARTUP_ID=…_TIME1` keeps a new window behind.** GTK reads the time from it and writes it into `_NET_WM_USER_TIME`, and a window manager then sees that the person worked later in their own window. 0 means "nobody knows" to them, and the window comes to the front.
- **The process that starts is often not the one with the window.** A script starts another program, and a browser that runs already takes the address over. `Starting.opened` goes by the class of the app and the process group.
- **`/proc` shows the apps of every session of the same person.** `LinuxSeat.holds` compares `DISPLAY`.
- **An app started as a child of Blood Drive would end with it** and stay as a zombie after its own end. `start-app` is a short process between the two.

## The clipboard

- **X11 stores nothing.** The program that copied has to answer each paste, so `keep_clipboard` owns a window for as long as its content counts. It reads the content back through a second connection before the tool says "written".
- **More than 200,000 bytes go over in parts** (`INCR`): the reader deletes the property, the owner writes the next part, and an empty part is the end. Drop all events that came before the deletion, or an old one counts as the next part.
- **Password managers mark a secret with `x-kde-passwordManagerHint` = `secret`.**
- **The package `image` unpacks at most 67 million pixels.** A larger PNG goes over as it is, and a larger JPEG as `image/jpeg`.

## Wayland on Sway and labwc

Measured in the image with Sway 1.10.1 and labwc 0.8.3, both on wlroots. `land*.blood` and `sway.blood` rest on it.

**The socket**

- **Object numbers go out in order.** A gap ends the connection.
- **wlroots listens for X11 connections with a line of one.** A plain `connect` waits for ever while Xwayland hangs, so `wire_connect` gives up after 5 seconds.
- **`wl_output` says 0,0 for every display.** The place comes from `zxdg_output_manager_v1`.
- **No compositor of the two offers `ext_image_copy_capture`**, so nobody gets a picture of a covered native window.
- **A picture of a native window on Sway is cut out of the display, with our own cursor in it.** The cursor moves, so a comparison of two pictures said "looks different" about a button that had not changed. `Desk.photo` lets the cursors leave first, and they stay away for 250 ms, because a tool that waits takes a picture every 50 to 100 ms.

**The second seat of Sway**

- **`seat blood-drive hide_cursor N` makes a seat that stays.** Apps that start after it listen to it. Apps that ran before never do. Chromium takes only the first seat.
- **An order about a seat puts each virtual device in its place again**, and the agent's pointer lands on the seat of the person. Send such orders only before the first device exists.
- **Send `modifiers` after each modifier key** of a virtual keyboard. The key alone changes nothing.
- **Each seat has its own clipboard.** Xwayland hands the clipboard to X11 apps only while a window of X11 has the focus of the person.
- **Qt and WebKitGTK start drag and drop with the pointer of the first seat**, so in the background nothing drops.
- **Sway gives the keyboard to every X11 window that bypasses the window manager**, unless its `_NET_WM_WINDOW_TYPE` is one like DND or TOOLTIP. Qt and GTK 4 leave that out for the picture that they drag, so `mark_picture` writes it. The mark goes out only while the driver reads events, so wait with `rest_awake` in the middle of a drag: a plain sleep of 30 ms gave the person's keyboard away in 2 of 10 runs. When such a window goes away, Sway takes the keyboard from the app of the person and gives it back in the same millisecond. The focus of X and the active window look unchanged to a program that asks, and an app of GTK 3 writes that it lost the keyboard: a window of 60 by 60 without a kind, shown for 0.4 s, made the app of the person write `resign_key` in 4 of 4 runs on two computers, and a look at the X server every 10 ms saw nothing. The mark has to be there before the first picture of the window, and the driver gets no processor when the kernel holds the whole container back (`--cpus`, under "The test machine"): `parallel_mouse_drag/drop_refused_gtk4` then failed with `Cover wrote resign_key` in 1 of 150 runs, and in 0 of 62 runs with whole processors (`./drive linux cases --wm sway --ours parallel_mouse_drag drag`, on 2026-12-31). So the mark goes out twice: when the program makes the window (`CreateNotify`), which is before any picture, and again when the window shows. 30 of 30 runs of the same command passed with it, and `drag_kind` in `harness/wayland.blood` fails without it.
- **A request that an event makes can fail, and `settle` forgot who forgives it.** A toolkit makes windows that it closes at once, so the mark of such a window meets BadWindow (error 3 for request 18). `mark_picture` notes its request in `farewells`, which forgives the error. That was not enough: `settle` reads events while it waits, an event sent the mark, and `settle` cleared the whole list at its end, before the error came. Two to three cases of `drag` failed in each run. `settle` keeps each note that is newer than its own question.
- **An app of X11 loses each button and each turn of the wheel until the pointer has moved inside of its window.** Coming in is no move, and Blood Drive has no part in it: a script of twenty lines shows the same on Sway and labwc. `XWire.arrive` comes in one point beside.
- **`_NET_WM_MOVERESIZE` from an X11 app ties the window to the person's pointer** until a button goes up on that seat. The word to cancel does nothing. Release a button there, then move the window with an order.
- **The first turn of the wheel after the pointer came in scrolls nothing in GTK 3 under Xwayland.** `wake_wheel` sends 1/256 of a point first.

**Places and windows**

- **`resize set` and `move absolute position` count the title bar in**, and the inside of the window is smaller by it. Sway puts a floating X11 window in the middle, whatever its app wants.
- **A window that comes to another workspace lies on top there.** One message with the move and the focus of the person's window puts that back.
- **A window of GTK 3 gives accessibility places inside of itself.** A menu there has the role `window` and no title, and a dialog the role `frame` with the state `modal`.
- **GTK sends `map-event` again when an app presents a window that shows already.** A test must not count it as a new window.
- **The pointer of the person shows itself only to a surface under it.** A clear surface over the display and a move by zero bring the answer. Never do it in a loop: the apps lose the pointer for that moment.

**Prompts and locks**

- **A prompt over the desktop and a lock screen are no windows, and Sway gives them the keyboards of all seats**, that of the agent too. The seat then has the focus 0 (`get_seats`), and an empty workspace would have it itself. `held_on_land` asks before each click and key.
- **Labwc says nothing about it.** There the known programs count (`wofi --password`, `pinentry`), and each app without a window that says it is active.
- **While a lock screen runs, its program runs** (`swaylock`), and nothing else tells of one without a service.

**labwc**

- **The list for taskbars names no process and no lasting number.** `ext_foreign_toplevel_list_v1` gives the lasting name, and the title and the app join the two lists. Its windows come newest first to a new connection, and accessibility gives them oldest first.
- **Of two windows with one title, only the active one is known.** `is_same_twin` looks again when the window is in front, before a key goes out.
- **A new window takes the focus.** `hold_front` gives it back within 10 ms.
- **An X11 app in the list has a second number there.** The watch reads the X server too when the agent works in one.
- **A press on the empty desktop opens the menu of labwc, and that holds "Exit".** A drag over the desktop in a test ended the whole session that way.
- **Two internal windows of "wlroots wm" stand among the X11 windows.** They are nobody's.

## Wayland on KDE

Measured with KWin 6.3.6 and Xwayland 24.1.6. `teller.blood`, `kwin.blood` and `kwin_display.blood` rest on it.

**The scripts of KWin**

- **Any program of the person can hand KWin a script** (`org.kde.kwin.Scripting`), and `callDBus` in it answers. One question takes about 2 ms.
- **The name of a script serves once.** KWin takes a second script with the same name for the first one, so each question has a new name.
- **KWin numbers a script by how many it holds**, so two scripts can get one number, and `run` with it starts the wrong one or none. `start` needs no number: it begins with each script that did not run yet.
- **A script that stays can hand the front back within the same step** (`workspace.windowActivated`), before the person's window hears of the change. From outside it takes 50 to 130 ms. `guard` in `kwin.blood` does it.
- **A thread that draws must not ask KWin.** A question is a script that KWin runs between two of its pictures: about 2 ms on a quiet desktop, and much longer while somebody films a screen that KWin draws in software. The stage of the cursors asked on the thread that draws: for the windows each 400 ms, for what covers a cursor at each change of it, and for the person's pointer at each picture. A new look then waited for those answers. Of 44 changes of the halo, 41 were on the X server 29 to 58 ms after the answer of `set_config`, and 3 came after 259, 263 and 452 ms; a film showed a heart that stood still for half a second after `reduced_motion` was on. One of the cases `set_config/looks`, `set_agent_cursor/effects` and `set_agent_cursor/heart` failed that way in 3 of 8 runs of `./drive linux cases --wm kde --ours set_agent_cursor set_config`: in 1 of 2 before any change, and in 2 of 6 after the question about the windows alone had moved to another thread, which is no help while the two others stay. Now `keep_look` asks each 100 ms for the whole answer, with the same windows of X11 that `on_screen` names, and the stage reads that text (`XWire.scene`, which `told_desk` takes in place of a question). A window that the kept answer does not know yet is asked for at once (`on_told`). KWin's own pictures were never late: 32 to 77 ms each for an area of 600 by 500, in 1911 pictures with and without a cursor (a probe, on 2026-12-31).

**What the person lets us do**

- **KWin offers "fake input", films and pictures only to a program whose desktop file asks for them**, with `X-KDE-Wayland-Interfaces` and `X-KDE-DBUS-Restricted-Interfaces`. It takes the first desktop file whose `Exec` is that program, in no fixed order. When two files name the program, the rights come and go.
- **KWin reads the list that `kbuildsycoca6` writes**, not the files. It looks again for each new connection.
- **The numbers of "fake input"** are 0 authenticate, 1 motion, 2 button, 3 axis, 9 absolute motion and 10 key. A wrong one goes through without an error.

**Windows and pictures**

- **KWin gives the picture of a covered window**, but only when it draws with OpenGL. `KWIN_COMPOSE=O2` with a card without a screen is enough.
- **Without Breeze, GTK draws its own title bar**, and every place in the window shifts. A real KDE has `kwin-style-breeze`.
- **There is one seat.** A native app gets clicks at a point and keys only in front. An app of X11 hears the agent's pair, as on X11.
- **A menu that opens through accessibility takes the keyboard of the person**, also from a covered window: GTK grabs the seat for its popup. So a press that would open a menu or a list of choices refuses in the background (`opens_list_there`). A menu button of GTK 3 is a "toggle button" with children, and a plain toggle has none.
- **"Fake input" knows no steps of a wheel, only points.** Xwayland makes one line out of 10 of them, and an app of Wayland gets 15 from a real wheel.
- **Xwayland keeps the last place of the person's pointer** while the pointer is over no window of X11. A menu that opens there gets a "pointer came in", and GTK opens the submenu below that place. It is the desktop's own fault, and `linux-harness witness park` tells the X server the place as well.
- **So an app of X11 hears no "pointer left" when the person's pointer goes back to the bare desktop**, on KDE, GNOME and COSMIC. After a hover in the foreground the tooltip and the controls that came with the pointer stayed, and the reply said that they went away. `tell_place` puts the person's pointer of the X server at the same place after the move back (`XIWarpPointer`), and `hover` reads the window again before it says what stayed.
- **A field can only be asked for the focus while its window is in front**, so `find_first` looks after the window came.

**Displays**

- **`zkde_screencast_unstable_v1` makes a display for a program that films it.** It is there as long as the connection, also when nobody films. Only KWin on a graphics card makes one (`--drm`), and it needs PipeWire and the plugin in `kwin-common`.
- **The new display lies beside those of the person.** `kde_output_management_v2` moves it 4000 points away, so the pointer never gets there.
- **KWin puts all displays in a new order when one comes or goes**, so `kwin_display.blood` sets the place again and compares.

**Dense displays**

- **Compare a place with what the app says, and not with a second word of the driver.** A press at a place that the driver told goes through the same wrong factor and lands well. `harness/dense.blood` passed that way while the places of GTK, Qt and WebKitGTK were wrong.
- **Accessibility counts in points of the app, and the X server in pixels.** GTK, Qt and WebKitGTK tell all places in points. Chromium tells its window in points and the elements of a page in pixels, but counts these from the corner of the window in points.
- **KWin gives the X server the pixels of its densest display**, unless `XwaylandClientsScale=false` stands under `[KScreen]` in `kdeglobals`. The width of the X screen is no measure for it, because it is wrong while a display comes or goes.
- **`kwin_wayland --virtual` does nothing with `--scale`.** `kde.size` in the harness sets the scale through `kde_output_management_v2`.

**The lock screen**

- **`kscreenlocker_greet` needs QML modules of `plasma-workspace` and `kquickcontrolsaddons`.** Without them it ends at once, and KWin shows a lock that nobody can open.
- **The greeter hides its environment** (`/proc/PID/environ` is closed). Its parent is KWin, and that one tells the desktop.

**Xwayland 24.1 hangs for good when a seat gets a device while it starts.** It counts one answer for each seat and gets two. Blood Drive opens X11 before it makes a device, and `harness/session.blood` waits for the X server before it plugs a mouse in.

## Wayland on GNOME

Measured with GNOME Shell 48.4 and Xwayland 24.1.6. `gnome.blood`, `gnome_shell.blood` (our extension) and `gnome_display.blood` rest on it.

**The extension**

- **One wrong call in an extension ends the whole desktop of the person.** `Stage.read_pixels` and `Cogl.Texture.get_data` did it each time. `Shell.Screenshot.composite_to_stream` is safe. Try every new call of the shell in the test machine first, and look afterwards whether the shell still runs.
- **The shell looks for extensions only at its start, and reads each file once.** So the person logs out and in once after `permissions grant`. On Wayland nothing else starts the shell again.
- **A file with a new name loads in the running shell** (`await import(uri)`). So `SHELL_LOADER` is small and stays as it is, and it imports the working part, which has its checksum in its name. After an update of Blood Drive, `told_desk` sees another checksum and brings the new part. (Proven: `update` in `harness/wayland.blood`)
- **The shell changes with each version.** 50 took the words for dense displays out of `experimental-features`, and 51 took that key away and `Clutter.get_default_backend` too. A new version goes into `SHELL_FACTS` after the cases ran in it.
- **JavaScript of the shell cannot make a `Meta.SelectionSource` with more than one form.** The clipboard goes through Xwayland, which carries it both ways.
- **The shell counts in points**, and `stage_to_protocol_rect` of a window tells how many pixels of X11 one point has.

**Windows and input**

- **`global.get_window_actors()` gets a new order only with the next picture.** `global.display.sort_windows_by_stacking` gives the true order at once. With the first one, a window that just came to the front still seemed to be covered.
- **The corner that opens the overview also stops a pointer that comes out of it.** A person often leaves the pointer in that corner. Then a click of the agent opened the overview and went to a wrong place. The extension takes the walls of the corner away while it moves the pointer. (Proven: `corner` in `harness/wayland.blood`)
- **Mutter puts moves that come right after each other into one.** So "one point beside, then the place" does not wake the wheel of an X11 app. A turn of 1/256 of a point does.
- **GNOME 50 moves the windows of the person by one point when a display comes**, because it scales their places and rounds down.
- **GNOME 49.10 and 51.0 close the menu of a GTK 3 app under X11 when the button goes up**, also for a person who holds it for 100 ms: 0 of 8 menus stayed on 51.0, and 8 of 8 on 48.4 and 50.1. Native apps keep theirs.
- **`_NET_ACTIVE_WINDOW` names a window of Mutter while a native app has the keyboard.** Nobody sees that window. Ask the shell for the front.
- **The shell takes a press with Super for itself**, to move the window, also when more modifiers are down. The setting is `mouse-button-modifier` of `org.gnome.desktop.wm.preferences`. `refuse_grip` refuses such a click.
- **GTK 3 draws its own title bar and shadow there**, because Mutter draws none for a native window. The places of accessibility count from the corner of the shadow.
- **Mutter closes a new menu when the pointer leaves right after the release** that opened it. In 12 tries with 5 ms between them 4 to 6 menus stayed, and with 30 ms all of them. `click_as_person` rests 60 ms.
- **Qt draws its own title bar there too, and leaves it out of every place that it tells.** `own_bar` finds it from the sizes of both.
- **One notch of the wheel is 10 units**, and other desktops give 15.
- **The shell keeps a window whole on its display** when a program moves it.

**Displays**

- **`RecordVirtual` of `org.gnome.Mutter.ScreenCast` makes a display** as soon as a program takes its pictures through PipeWire. That takes about 130 ms. The display is gone 45 ms after the program ended. A small helper in `gjs` with GStreamer does it (`SHELL_FILMER`).
- **The display is always named `Meta-N`, and a number comes again.** It lies beside the others without a gap, and moves to the left when one before it goes. So `note_gnome_places` looks once each second.
- **A `Meta.Barrier` also stops a pointer that jumps to a place.** Our extension puts walls around the display of an agent.

**In the test machine**

- **Give the bus the environment of the shell after the shell started** (`dbus-update-activation-environment`), or programs that the bus starts find no display.
- **`dconf` loses settings when `XDG_CONFIG_HOME` and `XDG_RUNTIME_DIR` are one folder.**
- **The shell needs more than one processor.** With one, each case took six times as long.
- **A container needs `--init`.** Without it, 59,000 ended processes stayed in `/proc`, each search for a program went through all of them, and a click took 0.6 s where it takes 0.25 s.
- **A window that the shell lists on top can still be hidden.** A new one is in the order of the windows up to 0.3 s before the shell shows it. Ask its actor (`get_compositor_private().visible`) before you say that a person sees it. The witness does.
- **GNOME 47 can put a new window of X11 on top after it gave it the focus.** With all processors busy, a dialog then lay over the window of the person for more than 0.1 s in 4 of 48 runs. The extension also listens to `restacked` and raises the window of the person: 0 of 32.
- **GNOME 46 forgets a turn of the wheel below 1/60 of a step**, so there the waking turn is 1/50 of one. From 47 on, 1/128 is enough.
- **The shell of GNOME 47 ends when it asks for the keyboard layout of the computer and `systemd-localed` is not there**, as in a container. Set `org.gnome.desktop.input-sources sources` before its start.
- **Without a screen, the pointer of GNOME 50 begins in the corner of the overview.** `Shell.plug` moves it away first.
- **Mouse and keyboard come after Xwayland is up**, because it can hang for good when they come while it starts. Our extension makes its devices at the first use for the same reason.

## Wayland on COSMIC

Measured in the image with COSMIC 1.12.0 (source 2b5c481, portal d48ec8b). `cosmic.blood` and `ei.blood` rest on it.

- **COSMIC ends when a program sends `destroy` to `zcosmic_toplevel_manager_v1`**, and the session of the person with it (`toplevel_management.rs`, an `unreachable`). Bind it once and let the end of the connection clean up.
- **A new window always takes the front**, also one of an app in the background. `ext_foreign_toplevel_list_v1` names it at once, but its state and its place come up to 150 ms later. So the watch counts a window that it never saw as the front one, and gives the front back in about 40 ms.
- **In a window, COSMIC answers once in each picture of the display.** With 60 pictures a second each question took up to 16 ms, and a key in the foreground 3.1 s. The display of the test machine has 240, so a question takes 1 ms and the key 1.9 s. The rest is the 150 ms that COSMIC waits before it tells of states, places and layers.
- **The watch reads what came also while nothing happens.** A connection that nobody reads holds an old list, and then the watch gives the front to the wrong window. The first question, which fetches the lists, comes before the first action.
- **An app can push itself to the front twice within one report** of COSMIC. The watch looks a second time after 170 ms.
- **`GrabFocus` of accessibility lifts a window of GTK**, because GTK calls `present` and any app may take the front. So the driver remembers the field that the agent chose, and writes there without a keyboard.
- **The connection stays open between two calls** (`LandPool`), because a new one waits for the facts about all windows again. That made a click 0.28 s instead of 3.0 s. One that bound something which acts closes after its use.
- **The pointer of the person comes from the portal** `org.freedesktop.portal.RemoteDesktop`, and then from the compositor in the language of libei. Three things to know:
  - The token of the permission serves once, and each start gives a new one. Two programs with the same token would make COSMIC ask the person again, so a file lock lies around the whole way.
  - Ask for the pointer alone. With the keyboard in the list, COSMIC makes itself the input method of all apps.
  - The keys go through `zwp_virtual_keyboard_manager_v1` on another line. Wait for one line before you use the other, or a key arrives after the click that it belongs to.
- **Where the pointer is, a cursor session of `ext_image_copy_capture_manager_v1` tells.** It counts in the pixels of a display that can be turned, and the frame of a picture says how it is turned.
- **A native window can grow by two points and go back at once when it loses the front**, also without the driver (4 of 60 changes that a plain `activate` made). The runner takes out exactly this pair.
- **COSMIC gives an app of X11 the front 16 ms sooner when it hears both words**: `_NET_ACTIVE_WINDOW`, and `activate` for the same window in its own list.
- **What lies over the windows is in no list**: the password dialog, the questions of the portal, the launcher, the panel and the notes are layers. A program with a layer of its own hears of the others at the same place (`cosmic_layers.blood`).
- **COSMIC counts the title bar that it draws as a part of a native window, and leaves it out of the picture.** Without room for the bar each place in a picture of a Qt window lies 36 points too high.
- **Places come in points, and the X server has all pixels of the densest display.** `grain_of_cosmic` compares the two widths of the desktop.
- **It makes no display for a program.** Its output comes from the graphics card alone, and its portal offers no virtual one.

- **COSMIC moves no window for a program.** It takes the size out of a `ConfigureWindow` of X11 and leaves the place out (`xwayland.rs`, `configure_request`), and its list of windows has no request for either. A drag of the title bar with the pointer of the person works.
- **Super belongs to COSMIC.** A press with it never gets to the app: the left button moves the window, and the right one changes its size (`input/mod.rs`).

**COSMIC in the test machine** draws into a window of Sway (`COSMIC_BACKEND=winit`), so it needs no graphics card and Sway holds the mouse and the keyboard of the person.

- It forgets its own window after somebody took a picture of the display, and shows nothing from then on. `guest/egl.c` makes the window current again before each swap.
- The display there is turned upside down (transform 6). A driver that ignores the turn gets the picture and the pointer the wrong way round.
- `sway` of Fedora carries a file capability that a container refuses with "Operation not permitted". The image takes it away with `setcap -r`.

## Videos

`ffmpeg` makes them, as a child of the app (`driver/linux/film.blood`). `./drive linux run '~/drive/bin/linux-harness recording'` plays them again.

- **An encoder outlives the app that started it**, and films on until the disk is full. `blood-drive film` asks for `PR_SET_PDEATHSIG` and then becomes `ffmpeg`, so the kernel ends it with the app. The signal has to be SIGKILL: a process that is stopped with SIGSTOP takes no other one.
- **The kernel counts the thread that started a child as its parent.** A thread of Blood that rests does not end (35 of 35 were there after 50 seconds), so the video goes on after the call. `long_video` holds that.
- **x264 takes one thread for each processor and holds back a picture for each.** With many processors, the first second came into the file after 2.5 s, and a film that a password ended before that had no picture. `-threads 2` brings it after 1.2 s, with a third less work.
- **`ffmpeg` ignores the end of its standard input**, and only the letter q or SIGINT ends the file properly. With fragments of one second a killed one plays up to its last fragment.
- **Cut the fragments by the clock, not by a count of pictures.** `-g 15` is one second only when 15 pictures come in a second. KWin in software gave 4, so a fragment was almost 4 seconds long, and a killed film of 5.1 s played 2.5 s. `-force_key_frames expr:gte(t,n_forced)` begins a fragment with the first picture of each second, and `-tune zerolatency` lets x264 hold no picture back. The killed film then lacked 0.6 s (4.0 of 4.7 s, and 4.2 of 4.7 s with native apps).
- **A file of fragments begins with its first picture, whenever that one came.** `empty_moov` writes the head of the file before any picture, and the time of the first one is lost: all pictures were early by it. On KDE the video showed a window at its new place 0.3 s before the call that moved it began (3 films of `video_ends`). `frag_discont` did not keep the time (`ffprobe` still told a start of 0). So `setpts` gives the first picture the moment 0, and it stands for the time before it.
- **The file gives its last picture the time of the one before**, so a film can be longer than its recording by one distance between pictures. `harness/recording.blood` takes its limits from the pictures of each film (`ffprobe -show_entries packet=pts_time,flags`): one fragment for a killed film, and the longest distance between two pictures at each end.
- **A feeder that asks a slow compositor again at once takes all of its time.** While a video ran on KDE with native apps, a key press in front took 7.4 to 11.4 s. When the feeder rests as long as its last picture took, it takes 1.9 to 2.2 s (5 presses each), against 1.6 to 1.9 s with a recording without a video. Without any recording such a press takes 1.2 to 1.4 s there, because each step of it (to the front, the key, the answer of the app, back) is a question to KWin.
- **SIGSTOP holds the pictures** while the recorder looks whether the clipboard holds a password. The times come from the clock of the computer (`-copyts`), so the hold stays a gap in the video and does not shift the rest.
- **X11 tells each new owner of the clipboard** (`XFixesSelectSelectionInput`), so nothing has to ask all the time as on macOS.
- **Look at the picture before you believe that a text is not on the screen.** `tesseract` reads the screen for `harness/recording.blood`, and the agent's cursor rests where it clicked last. In `concealed` that is the field that the person pastes into, and the drop lies over one letter of the pasted text. On COSMIC with native apps `tesseract` then read the text after 0.7 s in 2 of 6 turns, after 3 s in 3, and in none of 12 pictures in one turn, and the pictures show the text all the time (a probe that keeps each picture, on 2026-12-31).

## Blood on Linux

- **Link inside Linux.** From the Mac, the link fails without `ld.lld` and musl. `./drive linux build` makes static programs for both processors.
- **A call that only macOS has links on Linux without a word**, and the app ends when somebody comes there: the download of the vision add-on did that. `tools/driver_checks.blood` (`foreign-check`) names each such call, and `./drive check` runs it. Code that both systems share chooses between them, as `fetch` in `driver/base/fetch.blood` does.
- **`BLOOD_CPU=generic` for x86_64.** Without it the program needs AVX2 and stops with SIGILL in many virtual machines.
- **`/proc/self/exe` is the emulator** when an x86_64 program runs in emulation. To start the own program again, take the name from `/proc/self/cmdline`.
- **The emulator for x86_64 ends about one program in 250 with signal 11** (QEMU in colima). A program of nine bytes that only exits shows the same, and the build for aarch64 never did in 150,000 runs. `Stage.ask` runs such a command once more and prints it.
- **The first function must have the name `main`.** Any other name gives a misleading error about generics. A second program lives in its own namespace (`drive.linux`).
- **`docker cp` keeps the owner of the Mac.** Copy with `docker exec -i … sh -c 'cat > FILE'`, or the next run cannot write there.
- **`std` has no `sendmsg`.** Wayland needs it to pass file descriptors. An `extern service` with `sendmsg`, `recvmsg` and `memfd_create` works in a static program, because musl is inside.

## The test machine

- **`mutter --headless` ends at once without a display.** `--virtual-monitor 1440x900` gives it one, and the programs after `--` run inside. They need `XAUTHORITY` from it for Xwayland.
- **labwc and Sway lose about one new window of X11 in twenty**, also when nothing of ours runs: X shows it, and `_NET_CLIENT_LIST` never holds it. Start the test app again (`Stage.open`). A file that an app writes says nothing about its window. The line about wlroots in "The cursor of an agent" has the cause of one such loss, for a window that no window manager handles.
- **Two runs of `./drive linux` on one computer wait for each other**, because `tools/linux_machine.blood` takes a lock for the container. So a second run is no load beside the first one. Busy loops inside of the container are: `docker exec -d blood-drive-linux-1 sh -c 'timeout 900 sh -c "while :; do :; done"'`, eight times, a few seconds after the run began, because each run ends all programs in the container at its start. With them the fault of the cursor on Sway came in 9 of 15 runs of the 18 cursor cases. Without them it came in none of 10 such runs, and in one case of a whole run of 504.
- **Two X servers that start in the same moment can take one number**, Xvfb and the Xwayland of KWin above all. Then an app shows its window on the other desktop. `harness/dense.blood` starts one kind of desktop after the other.
- **One app of GTK in about fifteen waits 25 seconds at its start** when another one starts beside it, also without Blood Drive (2 of 40, against 4 of 40 with it). It waits for an answer on the bus of accessibility.
- **A window of Cover with `--quiet` does not come in front of an app of GTK 4 on KDE**, because it asks for no focus.
- **A watcher that asks a compositor three times for one line measures itself.** Each question takes milliseconds, and the line said that the person's keyboard was away for 70 ms when it was 10. `Desk.once` asks once for a line.
- **A container without `--init` fills up with ended processes.** 300 desktops left 18,000 of them.
- **Two builds of Blood at the same time need more than 3 GB**, and the kernel ends one without a word.
- **Two containers at work make the times wrong.** Run the cases that measure time (`stayed`, `within`) while nothing else runs.
- **Eight desktops at once make the times wrong on a computer that does other work.** On Xfce 4 of 467 cases failed alone and 13 beside a run on COSMIC, and each of them passed in a later run (`./drive linux cases`, on 2026-12-30). Run a failed case again with few others before you read it as a fault.
- **A share of all processors (`--cpus`) stops every program in the container.** The kernel gives the container its share for each 0.1 s, and when the programs used it up, all of them stand still for the rest of that time. A program that starts one thread for each processor that it sees uses the share up in a burst: with `--cpus 8` on 16 processors and KWin drawing in software, 53110 of 67179 periods ended that way (`nr_throttled` and `nr_periods` in `/sys/fs/cgroup/cpu.stat` of the container, on 2026-12-31), 44 of 259 with only two desktops, and 6312 of 74184 on the computer that ran the other desktops. `parse_visual_regions/window` then took 6 to 10 s for its second answer, `type_text/long` gave no answer in 40 s, and `list_windows/alert` missed its window. With whole processors (`--cpuset-cpus`) the container sees only those, and nothing stops it: 0 periods in each run after that. `processors` in `tools/linux_machine.blood` gives the machine the first ones of the computer, and the last ones to the machine with COSMIC.
- **A desktop of KDE counts for two processors.** KWin draws in software in the machine. With eight desktops on eight whole processors all of them were busy, and the second answer of `parse_visual_regions/window` took 5710 ms against the 5000 ms that the case allows (`./drive linux cases --wm kde --ours`, one run, on 2026-12-31). Alone it took 2304 ms (one run). The time is the work of the vision add-on, which gets fewer processors, and not a picture of KWin: that call takes no new picture. So `at_once` in `harness/run_cases.blood` starts half as many desktops of KDE.
- **A film of the screen on KDE takes only the part in which the cursor flies.** KWin needed 100 to 120 ms for one picture of the whole screen of 1440 by 900, and 32 to 43 ms for an area of 600 by 500 (`CaptureWorkspace` and `CaptureArea` of `org.kde.KWin.ScreenShot2`, six pictures of each, alone, on 2026-12-31). The glow of the cursor is over its limit for about a tenth of a second. With a picture each 150 ms the film showed 1285 faint pixels at the most where the test wants 1400, and `set_agent_cursor/effects` or `set_agent_cursor/styles` failed in each of three runs, also alone. With the area the film has a picture each 85 ms and showed 1749 to 2019. `Eye.way` in `harness/run_cases.blood` takes the area around the old and the new place of the cursor, and these cases run after all others, one at a time.
- **KWin takes no picture without a graphics card.** `cases --wm kde` then ends at the first case of `agent_display`, with no result. With all other cases named, 26 of 429 failed for the missing pictures alone (X11 apps, on 2026-12-30), so such a computer does not measure KDE.
- **Rootless podman hands the device files of the host over as they are.** Their owner is nobody in the container, and `chmod` fails there. So `tools/linux_machine.blood` asks first which cards are closed for the user of the tests, changes only those, and names the command for the host when the engine may not: `sudo chmod 666` with the cards. A new start of the host closes them again.
- **libdrm 2.4.124 of Debian 13 does not know the bus `faux`.** A newer kernel puts `vgem` and `vkms` there (seen with 7.2.15: `/sys/dev/char/226:0/device/subsystem` ends in `bus/faux`). `drmGetDevices2` then returns 0 devices, also with the cards open, so the virtual backend of KWin 6.3.6 finds no card, draws with QPainter, and takes no picture. `gbm_create_device` on the same card works, so the cards themselves are fine. The image builds libdrm 2.4.127 into `/opt/libdrm`, and only KDE loads it (`LD_LIBRARY_PATH` in `harness/session.blood`). 2.4.126 is the first release that knows the bus, and KWin ends there with a fault in `drmFoldDuplicatedDevices`.
- **KWin 6.3.6 opens the render node of a `vgem` on the bus `faux`, and gets no picture there.** It draws on that card with Mesa, which makes its buffers with `DRM_IOCTL_MODE_CREATE_DUMB`. Only the main node of a card allows that call. The log of KWin says `KMS: DRM_IOCTL_MODE_CREATE_DUMB failed: Permission denied`, KWin starts with OpenGL, and `org.kde.KWin.ScreenShot2` answers nothing until the time limit of the caller. With the main node behind the name of the render node, the same KWin gives a picture of 1440x900 (`kwin_wayland --virtual`, on 2026-12-31). So `tools/linux_machine.blood` gives the main node of `vgem` to the container under the name of its render node (`CARDS`). A container from before that change has to be made again: `./drive linux remove`. The library of KWin holds the name `vgem`, so it has a rule for that card. The source of that rule is not read here.
- **KWin lists a window of Wayland with its first picture, and the app names it before that.** With KWin drawing in software, the sheet of `computer/window_closes` and of `computer/closes_and_goes` came after the 100 ms that the report of a press waits when the driver read the press back: the reply said `done` with only a changed label, and the next call said `window 3428742844 "Sheet" opened since view 3` (`./drive linux cases --wm kde --native --ours`, 2 of 493, on 2026-12-31, also with nothing else at work). The app has the window among the children of its root over accessibility as soon as it shows it. So a press by element counts those children before and after (`windows_named` in `driver/linux/press.blood`), and when there are more, the report waits up to 1.2 s for the window and ends when it is there. The process that draws a page of WebKitGTK has no such root: the question fails there with `UnknownMethod`, and the count must not end the press. A press can also make the app hang. Each call on the bus waits 3 s for an answer, and with that wait the report of a press on "Hang" came 3.7 s after the press: the next call found the app free again, and `set_config/guard_busy` failed in 3 of 3 runs. So the count waits 300 ms before the press and 200 ms after it (`children_within` in `atspi.blood`), and an app that does not answer in that time counts as one without a new window.
- **A toggle button of GTK 3 looks like before for the first frames after its press, and an app draws one frame for each turn of the compositor.** GTK shows the new state through a transition of 200 ms, and it draws the next frame when the compositor says that the last one is on the screen (`wl_callback.done`). KWin in software said so every 50 to 110 ms, so the last frame of the transition came 225 to 360 ms after the press, up to 210 ms after the reply to it (`WAYLAND_DEBUG=1` on the app, 34 presses, on 2026-12-31). The picture of KWin is never older than the last buffer of the app. The frames before the end differ from the old look by less than `alike` lets pass, so the guard of `fast_path` took one such picture for an unchanged place, and the click at the place went out: 2 of 20 clicks right after a press by element. `Looks.after` in `driver/base/target_guard.blood` now waits until 300 ms after the last action of the driver, and wants two pictures in a row that look like before when that action is younger than a second. After that, 0 of 160 such clicks went out (`./drive linux cases --wm kde --native --ours set_config/guard_point set_config/guard_zoom`, 80 runs), and 0 of 20 in 10 runs of all cases of `set_config` with four desktops at once.
- **A display server of the host takes a `vkms` card that appears.** Xorg of the login screen made it a screen of its own within a second (`modeset(G0)` in the journal), and holds it: `DRM_IOCTL_SET_MASTER` in the container says `Permission denied`, and `kwin_wayland --drm` gets no display. Load the module while no display server runs on the host, or stop that server for the run: `sudo systemctl stop` with the name that `systemctl status display-manager` shows, and `sudo systemctl start` with it afterwards.
- **The film of GNOME is slow on a slow computer.** One picture took 155 to 177 ms there and 67 ms on a fast one (`composite_to_stream` writes a PNG). A glow shows only while the drop is fast and a ripple lasts 320 ms, so `set_agent_cursor/styles` missed the glow in 4 of 4 runs there and in 0 of 5 on the fast one, with the same driver.
- **`./drive linux build` starts the program of each processor that the computer can run.** A computer of x86_64 without emulation for aarch64 builds that program and says `NOT STARTED` in its line. Nothing there proves that it starts: run the build on a computer with that processor before a release.
- **A test that starts a browser has to call `room`**, as the app does for each new window. Without it the person types into the new Chromium in vain, and the test blames the action.
- **An app can read the question about a control before it reads that its window got the keyboard.** The keyboard of the agent enters a covered window, and the driver then asks the app over the bus of accessibility whether the control has the keyboard. The two messages come through two lines, and nothing says which one the app reads first. `set_value/qt_checks` failed once on Sway with native apps, with `The keyboard left text "Age" before the text went out`: 1 of the 58 runs of that case on all desktops in the logs of two days (`./drive linux cases --wm sway --native --ours`, on 2026-12-31). So `still_keyed` in `typing.blood` waits up to 200 ms for the state `focused`. The order of the two messages in that run is not checked: the cause is read from the code.
- **Compare a change on one computer, in turns with and without it.** The limits of the cases fit the computer that runs most desktops. On a computer of 2018, which runs KDE, the window managers of X11 are too slow for two of them: `click/new_alert` (the front is back in 100 ms and the keyboard in 50 ms) or `click/new_window` failed in 2 of 6 runs of `./drive linux cases --wm mutter --ours click` and `--wm kwin` with a new piece of the driver, and in 2 of 4 without it (the front away for 75 to 116 ms). That looked like a fault of the new piece until the runs without it. On the main computer the same cases passed in 5 of 5 runs each way.
