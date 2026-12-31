# Blood Drive on Linux

How Blood Drive works on Linux, and what holds each part. Read [spec.md](spec.md) for the goal, [agents/tools.md](agents/tools.md) for when a tool is done, and [agents/linux.md](agents/linux.md) before you write a line that talks to X11 or AT-SPI: it holds the facts that cost us failed attempts.

Marks say how sure a line is:

- **Proven**: a command in this repository shows it.
- **Works**: the driver does it, and the cases or the named test hold it.
- **Named**: a protocol or the source of Cua Driver 0.85 offers it, and nobody here ran it.

## What works today

The code in `driver/linux` talks to the X server and to D-Bus over their sockets, without a C library or a helper program. `./drive linux proofs` proves on each desktop, with the log of the test app: list the windows, take a picture of a covered window, read its controls, press one, set a value, put text in at the caret, click at a point (one, two, second button), drag, turn the wheel, type, open a menu and close it, and press keys with Control and Alt. The front window, its focus and the person's pointer stay, and the person can type at the same time.

The same command proves what happens when something goes wrong: two windows that look the same, an app that hangs, a program that is killed between press and release, a window partly off the screen, and two programs that act at once.

| Command | What it shows |
| --- | --- |
| `./drive linux help` | The commands of the test machine. `tests/linux/README.md` describes it. |
| `./drive linux proofs` | The proofs on Xfwm, Openbox, Mutter and KWin, with GTK 3, GTK 4, Qt 6, Chromium and xterm. |
| `./drive linux proofs --wm labwc,sway,gnome` | The same for X11 apps under three compositors for Wayland, and the elements of an app that is native to Wayland. |
| `./drive linux proofs --long 60` | Click after click and text after text for a minute on each desktop, beside an app of each toolkit. It finds the mistakes of a pair that comes and goes. |
| `./drive linux proofs --cpu x86_64 --wm xfwm4` | The same with the program for x86_64. |
| `./drive linux run '~/drive/bin/linux-harness installer'` | One command installs the program, updates it and takes it away, from files in the place of GitHub. |
| `./drive linux run '~/drive/bin/linux-harness outside'` | An agent over SSH reaches the desktop, a killed app leaves nothing behind, and the app ends with its desktop. |
| `./drive linux run '~/drive/bin/linux-harness displays'` | The person's pointer stays out of a display of the agent, no display outlives Blood Drive, also after a crash, and a desktop that can have none is told so. |
| `./drive linux run '~/drive/bin/linux-harness prompts'` | No input reaches a password prompt (polkit, GnuPG, SSH, the key ring of GNOME, a dialog of a script), a question of a portal, or an app behind a lock screen. The programs are the real ones. |
| `./drive linux run '~/drive/bin/linux-harness dense'` | On a display with twice the pixels, a press by element and one by position reach the same control, in GTK 3, GTK 4, Qt, WebKitGTK and Chromium, on X11 and on KDE. |
| `./drive linux run '~/drive/bin/linux-harness limits'` | An agent with a list of apps reaches only those. |
| `./drive linux unit` | The unit tests of the driver in Linux, all but those of `driver/mac`. |
| `./drive linux cases` | The cases of `tests/vm` through Cua Driver 0.90 for Linux and through Blood Drive, side by side. `--show TOOL/CASE` prints each answer of Blood Drive. |

Pages of Chromium, Electron and WebKitGTK offer no `EditableText`, so nothing sets a value there: the proofs hold Chromium to the code `not_writable`. Text gets into them as keys. The cases run in all three.

**The program itself runs on Linux**: the app, its socket, `mcp`, `call` and `stop`. `CB_EVERYWHERE_LIST` in `tools/contract_build.blood` names the tools that work there. `tools/list` leaves the others out, and a call of one says that it is not here yet.

## The system layer

Tools and `driver/base` call one service, `System`, in [`driver/base/system.blood`](../driver/base/system.blood). `System.OnMac` in `mac/on_mac.blood` and `System.OnLinux` in `linux/on_linux.blood` fill it. A call joins the service with the first tool that needs it on both systems, so the service holds nothing that nobody uses.

These decisions keep the interface small:

- **Input is no call of `System`.** Each system sends it from files of its own, because holes, grabs and focus messages have no common form. On Linux each click, key and turn of the wheel runs inside `act_on` (`act.blood`). It lets one action run at a time, and before it sends anything it asks again whether the call is still wanted, the window is there, the screen is unlocked and no prompt is in the way. So no tool can forget one of these. A slow text goes out in parts of 300 ms, each with these questions again, so a cancel stops it and the reply says how much went out. (Works: `typing.blood`, `harness/prompts.blood`)
- **`read` fills the walk of the caller.** `base/tree.blood` holds the rules for rows, budgets and the text of a tree. Walking, waking a browser and turning places into points differ in each system. Tokens, `since` and filters are above.
- **A control is a number that only its layer understands.** On macOS it is the address of an object that somebody must free, on Linux the place of a name in `LinuxHeld`. `hold` counts one more owner, `let_go` one less.
- **`set_value` replaces the whole value, and `type_text` puts text at the caret.** When the second one finds a field that takes no text through accessibility, the tool gives the field the keyboard inside its window and sends keys.
- **`photo` returns a finished file**, already cut and scaled. macOS packs it with ImageIO, Linux with the package `image` of Blood.
- **What an action changed is worked out above the layer**, as the difference of two lists of windows and the app in front.
- **`Refused` is the only error.** Its code, reason and next step go to the agent as they are.

### In Blood

`System` is a `pub shareable service`, and each system is a `layer` of it. `World` holds it.

- `main` asks `std.os.target()` and provides one layer. The compiler drops the other branch, and with it all symbols of the other system.
- A layer may need `Native`. A tool that runs everywhere may not: when it reaches a call of macOS, the build for Linux fails at the link with the name of the symbol.
- A layer cannot call code that needs the same service. What `System.OnMac` calls takes `Native`, and never `System`.
- A shareable service cannot need `std.sys.Env`. Pass what the environment says as a parameter of the layer.

### Sessions of Linux

One layer, `System.OnLinux`, serves all of Linux. At the start it looks at the session and picks a route for each task: X11, a protocol of the compositor, or the portal. A window says which kind it is, because X11 apps and Wayland apps live side by side under a compositor. Two layers would split that desktop.

## The build

- One tree, one package, one entry. `blood build --target aarch64-unknown-linux-musl` and `x86_64-unknown-linux-musl` give static programs that need no library of the desktop (proven for `driver/linux`).
- Build inside Linux. From the Mac the link fails, so a release for Linux needs the test machine or a runner with Linux.
- Build x86_64 with `BLOOD_CPU=generic`. The normal build needs AVX2.
- `./drive linux cases` builds the real program first, so a call of macOS that a tool reaches on Linux shows there.
- The package `image` comes from the store of Blood. `blood pkg fetch` gets it and needs `git`.

## The app on Linux

- **One app serves all agents**, as on the Mac. `blood-drive mcp` finds its socket or starts it. The socket is `$XDG_RUNTIME_DIR/blood-drive/drive.sock`, a folder that only the person can read. Settings and limits live in `$XDG_CONFIG_HOME/blood-drive`. `BLOOD_DRIVE_HOME` still names another folder. A service that lacks `XDG_RUNTIME_DIR` looks in `/run/user/UID`. (Works)
- **It starts at login**, through `~/.config/autostart/blood-drive.desktop`, which `install-linux.sh` writes unless it gets `--no-autostart`. Chromium and Qt ask only at their own start whether accessibility is on, so the app sets `IsEnabled` at its start. When `mcp` has to start the app later, a window that shows no controls gets the hint that its app can need a new start. (Proven: `harness/installer.blood`)
- **It runs in the session of the person.** An agent in SSH, in a console or in a service has no `DISPLAY` that works. The program then takes the words about the desktop from the environment of a program that runs there, and starts the app with them (`desktop.blood`). A key of the agent never comes from there or goes there. Without a desktop it says so and starts nothing. (Proven: `harness/outside.blood`)
- **It ends with the desktop.** When the X server is gone for 5 seconds, the app ends, and the next call starts it in the desktop that is there then. (Proven: `harness/outside.blood`)
- **Each job has a thread of its own**, and the main thread only starts them (`stand_on_linux` in `linux_app.blood`): the server, the end of sessions that rest, the front window of the person, the pages of browsers, the clipboard, the cursors, the recordings and the vision add-on. So an app that hangs holds up one job and not the others. (Works)
- **Every agent has its own thread**, with an X connection and a bus connection of its own. One action runs at a time, so one pair is enough: `take_turn` in `with_hands` and in `make_room` makes every other thread and program wait, up to 10 seconds, and then says `hands_busy` (proven: `turns` in `harness/trouble.blood`).
- **One more thread keeps the way free for the person.** Each new window calls `make_room` there, because a Chromium that starts beside a pair hears only the agent's keyboard. `make_room` and each action can leave `x.owes` true: an app does not read its events, and the pair cannot go yet. Then this thread calls `tend` every 100 ms until `owes` is false. Both can wait seconds for a frozen app, so they share a thread with nothing else. (Works: `keep_room`)
- **A killed app leaves nothing behind.** What an action changes for a moment stands in properties of the root window, and the next `with_hands` or `make_room` puts it right: it lets go of buttons and keys, closes holes and takes the pair away. The same holds for the person's own pointer and keyboard in a foreground action. `blood-drive mcp` outlives the app, so it calls `make_room` when the socket closes and no app runs any more, and the app calls it at its start. A display of the agent has a mode whose name begins with "Blood Drive", and the same two take it away (`harness/displays.blood`). (Proven: `killed` in `harness/outside.blood`, and in `harness/trouble.blood` for one action, also in the foreground)
- **Permissions.** X11 asks for none: every program of the person can see and use every other one. `check_permissions` says "given" there and says why. On KDE and GNOME, `blood-drive permissions grant` asks the person once for the windows of Wayland. On COSMIC the portal `RemoteDesktop` asks once for the pointer, and gives a token for the next start (`ei.blood`). Sway and labwc ask for nothing. (Works)
- **Prompts.** No action reaches a window that asks for a password or a permission (`prompts.blood`). The program behind the window tells: an agent of polkit, `pinentry`, `gcr-prompter`, an `askpass` of SSH, or a dialog like `zenity --password`. A portal shows questions and also windows to choose a file, so there the elements decide. With the hands of the person, a prompt anywhere on the screen also stops all keys. The shell of GNOME asks inside of itself, where no name helps, but it holds the keyboard for that time. So a keyboard or a pointer that another program holds stops the hands of the person too, unless an app has a menu open. The agent goes on in the background meanwhile. On Wayland a prompt can be a layer over the desktop and no window. Sway gives it the keyboards of all seats, so there the agent waits too when its target is a native window. (Proven: `harness/prompts.blood`)
- **The lock.** Three sides tell of it: the service `ScreenSaver` of the desktop, `LockedHint` of the login service, and the window of a program that only locks, such as `i3lock`. While the screen is locked no input goes out, but the agent can still read. Only the two services can say that the screen is not locked. So on a desktop that has neither of them, `screen_lock` and `active_context` say `unavailable`, and `screen_locked` is null. `locked_input` allows keys in the background to an app with one window, as on the Mac. A lock of Wayland is no window: its program runs, such as `swaylock`, and it gets all keys, so `locked_input` reaches only X11 apps there. (Proven: `harness/prompts.blood`)
- **The cursor of an agent** is a window without a frame on X11: `override_redirect`, a shape for what the person sees and an empty shape for input. Clicks go through it, and the front stays (proven on all four window managers, as `cursor` in `harness/proofs.blood`). A thread of its own draws it (`stage.blood`), and it never waits for the desktop: on KDE and GNOME, which tell no events about their windows, another thread asks them ten times a second while a cursor shows (`keep_look`), and the drawing reads the last answer. The drawing is pure Blood: the shapes (`brush.blood`), the letters of its name out of the font of the desktop (`face.blood`), and one picture for each moment (`cursor_sketch.blood`). Without a compositor X11 mixes no colors, so there the drop has hard edges and no glow. Mutter and KWin keep such a window in front of all others, so its shape leaves out what covers the target. No picture for an agent has a cursor in it. (Proven: `harness/cursor.blood` on all four window managers) Under Wayland it is the same window, and Xwayland shows it in front of everything, so there too its picture leaves out what covers the target. (Proven: `cursor` in `harness/wayland.blood`) On Sway and labwc a window of the cursor shows nothing until the window manager knows of it, because wlroots never shows a window whose first picture it read before that. (Proven on Sway: `cursor_again` in `harness/wayland.blood`)
- **Updates.** The program is one static file. `install.sh` of a release sees that it runs on Linux, and hands over to `install-linux.sh`, after a check of its SHA-256. That one picks the archive by `uname -m`, checks its SHA-256, puts the program beside the old one and renames it, without sudo. `check_for_update` gets its page with the program `curl`, because the guide of Blood says of its own TLS "Don't use them in production". (Proven: `harness/installer.blood`)

## The tools

A tool that is not in this table needs nothing from the system and only has to compile: `start_session`, `end_session`, `get_session`, `list_sessions`, `get_config`, `set_config`, `get_agent_cursor_state`, `run_script`, `run_steps`. `computer` and `apps` call the tools below.

"Proofs" means `./drive linux proofs`. Under Wayland, X11 apps take the way of X11, and the last column is about native Wayland apps. "Works" in it means the cases with `--native` on Sway, labwc, KDE and GNOME, and `tests/linux/harness/wayland.blood`. KDE and GNOME want the person's word first: `blood-drive permissions grant`.

| Tool | X11 | Wayland |
| --- | --- | --- |
| `list_windows` | `_NET_CLIENT_LIST` in the order of the server. Proofs. | Sway tells everything over its own socket (`SWAYSOCK`), and a window has the number of its container with the highest bit set. Labwc: `zwlr_foreign_toplevel_manager_v1` for title and state, `ext_foreign_toplevel_list_v1` for a lasting name, and accessibility for the process and the size. No place, and the text of the tool says so. KDE: a script that Blood Drive hands to KWin tells windows, places and order (`kwin.blood`). GNOME: an extension of its shell tells the same (`gnome_shell.blood`). Works. |
| `list_apps`, `launch_app` | Desktop files, and `/proc` for what runs on this display. `default_apps` names the app that the lists `mimeapps.list` and the desktop files give for a type, and a terminal, a chat app and an app for notes by their categories. A process of its own starts the app, so it goes on without Blood Drive. The start says that nobody asked for the front, and a watch gives it back to the person when the app takes it. Works. | The same files, and the same watch gives the front back. Works. |
| `kill_app` | A signal, and only for an app that this session started. Works. | A signal. Works. |
| `bring_to_front` | `_NET_ACTIVE_WINDOW`, then read back. Works. | Sway: its socket. Labwc: `activate` of the list for taskbars. KDE: the script. GNOME: the extension. Works. |
| `set_window_frame` | `_NET_MOVERESIZE_WINDOW`, then read back. A maximized window gets its normal size first, and a full-screen one refuses. Works. | Sway: its socket, also for X11 apps. KDE: the script. GNOME: the extension. Works. Labwc moves no native window for a program, so the tool refuses with `window_not_movable`. X11 apps move there with a plain `ConfigureWindow`, because the compositors of wlroots do not know `_NET_MOVERESIZE_WINDOW`. COSMIC moves no window at all for a program, and changes only the size of an X11 one, so another place refuses with the same code. Hyprland and niri have sockets of their own. Named. |
| `get_window_state` | AT-SPI and a picture of the window. Proofs. | The tree works on a covered window. On KDE and GNOME the picture works on a covered window too (`org.kde.KWin.ScreenShot2`, and the extension). On Sway it is a part of the display (`zwlr_screencopy_manager_v1`), so the agent's cursor leaves for it, a covered window has none, and a window on labwc has none. The reply says why. Works. |
| `get_desktop_state`, and a part of a window (`region` of `get_window_state`) | `GetImage` of the root window, and of a window. The window is in the proofs. | `zwlr_screencopy_manager_v1` for a display. Works. A covered window needs `ext_image_copy_capture_v1` with a toplevel source: Sway 1.10 and labwc 0.8 do not offer it, so a covered window shows no part there. KDE and GNOME give both. Works. |
| `get_desktop_state` with `metadata_only` "display" | RandR. Works. | `zxdg_output_manager_v1`. Works. |
| `get_desktop_state` with `display_id`, and with `capture_filter` | The display that `agent_display` or `active_context` numbers has a place, and the picture is the same `GetImage` of that part of the root window. A filter paints the places of the windows black before the picture is cut or made smaller. Works. | The same picture of the display at its place. A filter needs the place of each window that shows. Labwc tells no place of a native window, so the tool refuses there with `capture_unavailable` and the `reason` "window_place_unknown". Works. |
| `capture_timeout_ms` of `get_window_state` | The server gives the pixels in one answer that nothing ends early. So the clock is read between the steps: the time that a covered app gets to paint, the pixels, and the packing. A picture that is not ready at the limit is left out, and the reply says `capture_timed_out`. Works. | The same. Works. |
| `click` | An action of the element, or the agent's own pointer. A text near a button that says something else after its action confirms the press. A click at a point is read back the same way when a button stands there, or a control that goes on and off; at every other point it stays `unverifiable`. `hold` refuses with `input_unsupported`: the way through the windows above lasts for one call, so no button stays down between two calls. Proofs. | An action of the element works on a covered window. Sway gives the agent a seat of its own with a virtual pointer, so a point in a window that nothing covers works while the person goes on. A covered point refuses with `target_occluded`. Labwc has one seat, and tells no place: a point refuses with `window_place_unknown`. KDE and GNOME have one seat too, so a click at a point goes to the control that accessibility knows there. A point without one, or a control that opens a list, needs `delivery_mode` "foreground". Works. |
| `scroll` | Lines are turns of the wheel from the agent's pointer, buttons 4 to 7. A page goes through the scroll bar in GTK, and in measured turns elsewhere. The scroll bar or the places of the content prove it. Works. | The scroll bar of GTK, and on Sway the wheel of the agent's pointer. Labwc, KDE and GNOME: the scroll bar, or it refuses. Works. |
| `drag` | The same pointer, with moves between press and release, through each point of `path`. The way through the windows above goes along with it, so drag and drop finds the covered window. A page of WebKitGTK is the exception: it drags with the pointer of the person, so Blood Drive ends that session and refuses, and `delivery_mode` "foreground" works. When the app asks the window manager to move or pull its window, Blood Drive does that itself. Works. | Sway: the agent's pointer. A drag that starts drag and drop in an app of Qt or WebKitGTK drops nothing in the background, because these take the first seat of the desktop. The others refuse in the background. With the person's pointer, a drag works on KDE and GNOME in a window, and on all three over the whole desktop. Works. |
| `hover`, `set_agent_cursor` | The window above. A hover moves the agent's pointer into the covered window. A tooltip comes with `delivery_mode` "foreground", which gives the front and the person's pointer back. Works. | The same window of X11, which every compositor with Xwayland shows in front of all others. So the driver itself leaves out what covers the target. Works on Sway, KDE and GNOME. On labwc it shows only over X11 apps, because nobody knows the place of the others. |
| `get_desktop_state` with `metadata_only` "pointer" | `XIQueryPointer` of the person's pointer. Proofs. | No protocol tells it. A clear surface over the display hears the pointer come in, for a moment. KDE: the script. GNOME: the extension. Works. |
| `type_text` | `insert` puts the text at the caret: `EditableText` in GTK and in the areas of Qt. Else the agent's keyboard, also for a field of one line in Qt: `EditableText` goes past its validator and its input mask there. Works. | `EditableText` works on a covered window, and a field of one line in Qt refuses where the agent has no keyboard. On Sway the agent has a virtual keyboard on its own seat. An app that started before Blood Drive does not hear that seat, and gets its text through accessibility. Works. Chromium and Electron hear the first seat alone as native apps: the tool refuses and names `--ozone-platform=x11`. |
| `press_key` | The agent's keyboard, with modifiers held inside one piece. Works. No key `fn`: it refuses. | Sway: the agent's own keyboard. Labwc, KDE and GNOME: only in front, else it refuses with `background_unavailable`. Works. |
| `set_value` | `EditableText`, `Value`, `Selection` and the actions of switches and page items, each read back. A field of a page and a field of one line in Qt get a selection of everything and then the agent's keyboard. Works. | The same through accessibility, which needs no input. Fields of Chromium and Qt as with `type_text`. |
| `invoke_menu` | The items of a closed menu are in the tree of GTK and run without opening. Else the agent's pointer opens the menu step by step, and the person can type meanwhile. Works. A global menu of KDE speaks `com.canonical.dbusmenu`. Named. | The same in GTK. The menus of Qt open with the agent's pointer on Sway, and in front on KDE and GNOME. Works. |
| `verify_state` | Compares what `read` and `windows` give. | The same. |
| `clipboard_read`, `clipboard_write` | The selection `CLIPBOARD`. A thread of the app hands out what an agent copied, for as long as nobody copies something else. A secret of a password manager stays out of the reply. Works. | `zwlr_data_control_manager_v1`. Works. An app of X11 gets the clipboard only while a window of X11 is in front, so a paste into it refuses until then. Others give it only to the front window. Named. |
| `agent_display` | An output without a screen gets a mode of ours, so the X server, the window managers and every pointer use it like any display. The person's pointer stays out of it behind a fence (`x11_displays.blood`). It needs an unused output and a window manager that uses one, or it refuses with `display_unavailable`. Works on the driver `dummy` of Xorg, on all four window managers. On a real graphics card: not checked. Cua Driver has no such tool on Linux. | Sway: `create_output`, far right of the person's displays, with a workspace whose name begins with "Blood Drive". Works. KDE: KWin makes one for a program that films it, when it drives the graphics card itself (`kwin_display.blood`). Works. GNOME: the same with a helper in `gjs`, and a wall around the display (`gnome_display.blood`). Works. Labwc makes none, so it refuses with `display_unavailable`. |
| `start_recording`, `stop_recording`, `get_recording_state` | The recorder of `driver/base/tape_*.blood`, with pictures as in `get_window_state`. The film: `ffmpeg` with `x11grab` when the person has it, else the reply names the package. Works. | The same recorder. The film is a series of pictures from the compositor into `ffmpeg`. A part of its file ends with each second of the clock, so a film that ends at once loses at most one second and one picture, however slowly the desktop gives pictures. Works on Sway, labwc, GNOME and KDE. |
| `check_permissions`, `health_report` | Facts of the server, the bus and the window manager. Works. | The same, and which protocols the compositor offers. KDE and GNOME: whether the person let Blood Drive in, and the command that asks. Works. |
| `check_for_update` | `curl`. Works. | The same. |
| `blood-drive vision install` | `curl`, as for `check_for_update`. The add-on for Linux has its text models inside. Works. | The same. |
| `parse_visual_regions` | The program `blood-drive-vision` with its models in pure Blood ([vision.md](vision.md#without-macos)). The kernel ends it with the app: `tests/linux/harness/addon.blood`. Works. | The same. |
| `get_guide`, `blood-drive guide` | A text for each system. Works. | The same. |

`parallel_mouse_drag` exists only on Linux. It drags in up to 10 places at the same moment, in one window or in several, also when other windows cover them.

- **On X11**, and in apps of X11 under a compositor, each drag gets a pair of its own for that time (`x11_together.blood`). All buttons are down before the first one goes up, and each drag ends at its own time. The driver checks each drag before the first press.
- **When an app starts drag and drop, or wants its window moved**, all drags end without a drop, and the tool refuses. Only one pointer at a time can do that, so the next step is `drag`, one after the other.
- **Apps of Qt and Chromium know only one mouse in a window.** The reply says so when two drags go into one window there.
- **A window of Wayland** refuses with `background_unavailable` before anything is sent, because an agent has at most one pointer there.

### Wayland

Wayland gives an app no way to send raw input to a covered window of another app. Three facts shape the design:

- **X11 apps under a compositor keep the whole way of X11**: click at a point, typing and pictures of covered windows. `./drive linux proofs --wm labwc,sway,gnome` proves it. Cua Driver calls this "not verified". On KDE the cases hold it.
- **Native apps give their elements and actions through AT-SPI**, also when covered. The same command proves it with GTK 3.
- **A second seat gives the agent its own hands.** Sway makes one when a program names it (`seat blood-drive hide_cursor`), and puts virtual devices on it. Its focus, its pointer and its clipboard are apart from those of the person. Labwc has one seat for all, so there the agent acts through accessibility, or in front.
- **Everything else depends on the compositor.** Sway and labwc speak the protocols of wlroots. KDE takes a script and offers its own protocols to a program that the person let in. GNOME takes an extension of its shell, which the person adds. The driver asks both in the same words, and `teller.blood` reads the answer of whichever is there.
- **Everything counts in pixels of the X server.** A dense display has more pixels than points. KWin, COSMIC, GTK, Qt and WebKitGTK tell places in points, so the driver multiplies each of them once, where it comes in (`grain`). `tests/linux/harness/dense.blood` holds it for each toolkit.

Wayland passes file descriptors over its socket. `std` has no call for that, so `driver/linux/socket.blood` needs `sendmsg` and `recvmsg` in an `extern service`. `./drive linux run 'cd tests/linux/descriptors && blood run'` does it.

## The pieces of the work

All are done. Each line names the commands that hold it.

1. **Acting.** Done: `./drive linux cases` for `click`, `type_text`, `press_key`, `set_value`, `invoke_menu`, `drag`, `scroll` and `bring_to_front`.
2. **The app.** Done: `harness/installer.blood` for the install with one command and the start at login, `harness/outside.blood` for an agent over SSH, a killed app and the end of the desktop. The checks of `harness/trouble.blood` run with `./drive linux proofs`.
3. **The cursor.** Done on X11, with and without a compositor: `tests/linux/harness/cursor.blood`.
4. **Apps, frames and displays.** Done on X11: their cases, and `tests/linux/harness/displays.blood`.
5. **Clipboard and recording.** Done on X11: their cases, and `tests/linux/harness/recording.blood`.
6. **Safety.** Prompts, the lock, limits. Done on X11: `harness/prompts.blood`, `harness/limits.blood` and `./drive linux unit`.
7. **The cases.** Done: a case that needs other words there has a member `linux`, such as Control in place of Command, and `./drive progress` counts every tool of Linux.
8. **Wayland on Sway and labwc.** Done: `./drive linux cases --wm sway --native` and `--wm labwc --native`, the same without `--native` for X11 apps, `tests/linux/harness/wayland.blood`, `displays.blood`, `prompts.blood`, and `recording --wm`.
9. **Wayland on KDE.** Done: `./drive linux cases --wm kde --native`, the same without `--native`, and `dense`, `wayland`, `displays`, `prompts` and `recording --wm kde`, with and without `--native`.
10. **Wayland on GNOME.** Done: `./drive linux cases --wm gnome --native`, the same without `--native`, and `dense`, `wayland`, `displays`, `prompts` and `recording --wm gnome`.
11. **Wayland on COSMIC.** Done: `./drive linux cases --wm cosmic --native`, the same without `--native`, and `dense`, `wayland`, `displays`, `prompts` and `recording --wm cosmic`. How each part works there:
    - Windows: `ext_foreign_toplevel_list_v1` names them, `zcosmic_toplevel_info_v1` adds place, state and display, and `zcosmic_toplevel_manager_v1` brings one to the front. No request moves or resizes a window, so `set_window_frame` refuses that and names the drag of the title bar.
    - Pictures: `ext_image_copy_capture_v1` with a window as its source, covered or not. A native window has one pixel for each point there, also on a dense display.
    - Input: `zwp_virtual_keyboard_manager_v1` for keys. The pointer comes through the portal `RemoteDesktop` and libei, after the person allows it once. It is the pointer of the person, so a point in a native app works only in front.
    - X11 apps: the agent has its own pointer and keyboard, as on the other desktops.
    - Prompts: a layer of its own hears through `zcosmic_overlap_notify_v1` what lies over the windows. The lock screen leaves a file, and polkit a process.
    - Displays: COSMIC makes none for a program, and Blood Drive says so.

### Cua Driver in the test machine

Its 0.90.0 release passes 126 of the 445 cases that it runs on Xfce (`./drive linux cases --wm xfwm4`, on 2026-12-31). It does not run 76 cases of Blood Drive alone, and 40 more do not run on Linux at all. The runner starts it with `--legacy-mcp`, because only then it lists its single tools, and with its telemetry and its update check off. The image holds its vision add-on 0.2.1, which its own command `cua-driver perception install` put there, and the runner links it into the folder of the person in each case that needs an add-on. That add-on has a release for x86_64 only, so on aarch64 Cua Driver runs those cases without it. Read a failure before you follow a behavior, because most have one of these reasons:

- It refuses input to a window in the background in the container, with `background_unavailable`. Its second pointer and keyboard need `/dev/uinput`, which the container leaves out on purpose: a keyboard from there would type into the console of the virtual machine that runs Docker.
- Its release for Linux refuses inputs that its release for the Mac lists, such as `post_action_wait`, `action` and `debug_image_out` of `click`. The contract has them from the Mac.
- `run_steps` takes no read as a step, and `computer` knows fewer actions.
- The words of macOS in a case. The member `linux` of a case replaces them.
- Faults to leave behind. `bring_to_front` with the wrong process acts anyway. A click at 5000,100 is accepted. `set_value` with 900 for a slider that ends at 500 is not refused.

### KDE in the test machine

KWin takes pictures only with the cards `vgem` and `vkms` (`tests/linux/README.md`), so KDE runs only on a computer that has them. KWin draws with OpenGL in software there, so a desktop of KDE counts for two processors: on eight processors four desktops run at once. The cases that film the agent's cursor run after all others, one at a time, and their film takes only the part of the screen in which the cursor flies. With native apps 512 of 512 cases pass in one run (`./drive linux cases --wm kde --native --ours`), and with X11 apps 518 of 518 (`./drive linux cases --wm kde --ours`). Both runs: a computer with kernel 7.2.15, on 2026-12-31.

## Not checked

- Java as a target. The image has no Java.
- KDE on a real graphics card, and versions of KWin other than 6.3.6.
- KDE with the libdrm of the image on another computer than the one of "KDE in the test machine".
- COSMIC on a real graphics card, and versions other than 1.12.0.
- GNOME on a real graphics card, and after a real login. The cases ran in versions 46 to 51 without a screen.
- A display whose scale is no whole number under KWin with native apps. `harness/dense.blood` holds 1.5 for Qt on X11.
- X servers older than 21.1.16, and a real screen with a graphics card. X may draw the second pointer there. A blank cursor for it is the way out.
- An open menu of Qt in a covered app. The one of GTK 3 is in the proofs.
- `launch_app` with an address for a Chromium that runs already.
- Displays of different sizes: X clamps a pointer that would go into the corner that no display shows.
- An app that asks for the place of the agent's pointer all the time. Before a pair goes, its pointer is off between two requests that follow each other, and a question in that gap ends the X server. Xorg lets nobody in between. Xwayland can, and thousands of actions under load never met it.
