# Blood Drive on Windows

The design for Windows, and the order in which to build it. Read [spec.md](spec.md) for the goal and [agents/tools.md](agents/tools.md) for when a tool is done.

Four marks say how sure a line is:

- **Proven**: a command in this repository shows it on Windows.
- **Tried**: it ran in Wine, which is not Windows.
- **Named**: the documentation of Microsoft or the source of Cua Driver 0.85 says it, and nobody here ran it.
- **Proposed**: a choice of this design.

## The build

Blood 0.0.30 makes programs for `windows-x64` and `windows-arm64` on any system. Only the link needs help: Microsoft gives its libraries with Visual Studio alone. So the test machine for Linux links with `lld-link` and the free import libraries of MinGW-w64, and `tests/windows/start.c` holds the four symbols that the C runtime of Microsoft adds to each program. (Tried: a program that lists windows through a callback and reads an element through UI Automation)

- The import libraries of the build machine are for x86-64 only, and `start.c` has assembly for that processor. So Blood compiles for `windows-arm64`, and nothing links it yet.
- `ar` of GNU makes no index for these objects. `lld-link -lib` does.
- The libraries lie outside of the package, because Blood reads no symbolic link inside one.
- An `@c_fn` may not need a service that has an `@indirect` call. So calls through a table of COM stand in a service of their own.

## The system layer

`System.OnWindows` in `driver/windows` fills the service of [`driver/base/system.blood`](../driver/base/system.blood), as the layers of macOS and Linux do. Each place that asks `std.os.target()` gets a third answer.

A control is a number in a table of the layer, and the table holds the object of UI Automation. An identity of a process is its number and the time of its start, because Windows gives numbers again.

**All calls that ask another app run on a thread that Blood Drive can leave behind.** Windows cannot stop a call of COM that waits for an app. So one worker belongs to one window, a call that is late leaves it to that window, and the next call for the same window says that the app hangs. (Named, proposed)

**Places are pixels.** Blood Drive says at its start that it knows the density of each display (`DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2`), or Windows gives it wrong numbers. (Proven at 150 percent, also in an app that knows nothing of it: `./drive windows dense`)

## How input reaches a covered window

Windows has no second pointer. What an app hears depends on how it was built, so the layer asks for the kind of the window first. The kind is the name of its window class.

| Kind | Class | Controls | Point in a covered window | Keys behind |
| --- | --- | --- | --- | --- |
| Win32, WinForms, MFC, VCL of Delphi | many | UI Automation | Messages to the deepest child | Messages to the child with the focus |
| Chromium, Electron, WebView2 | `Chrome_WidgetWin_*` | UI Automation | Messages | Messages |
| WPF | `HwndWrapper[*` | UI Automation | Ignores messages | Ignores messages |
| WinUI 3, UWP | `WinUIDesktopWin32WindowClass`, `ApplicationFrameWindow` | UI Automation | Ignores messages | Ignores messages |
| GTK | `gdkWindowToplevel`, `gdkSurfaceToplevel` | Nearly none | Ignores messages | Ignores messages |
| LibreOffice | `SAL*` | The older MSAA, because UI Automation hangs | Messages | Messages |

The lines of WinForms, Chromium and WPF are proven, and that of UWP in the Calculator of Windows (`./drive windows kits`). The others are named. [agents/windows.md](agents/windows.md) holds what the test machine showed.

- **An element of a covered window works through UI Automation**: press, toggle, select, open, set a value, scroll. A request for the keyboard brings Chromium to the front, so there a click or the Tab key does it. (Proven)
- **A page of Chromium that nobody can see is asleep.** Blood Drive wakes it for the time of its work and 10 seconds more, without a change on the screen. (Proven)
- **A point in a covered window that ignores messages** becomes the element under that point, when it has exactly one action that a click stands for. Else the tool refuses with `background_unavailable` and names the way in front.
- **A point in a window that nothing covers** can take a pen that Windows itself makes (`InjectSyntheticPointerInput`), which leaves the person's pointer alone. `WS_EX_NOACTIVATE` keeps the window from the front for that moment.
- **In front**, `SendInput` does it. The person's pointer, front window and focus come back.
- **A posted message carries no Shift or Control.** An app asks `GetKeyState`. So the thread of Blood Drive joins the thread of the app for that moment and says that the key is held. (Proven)
- **A program without rights of an administrator reaches no window of one that has them.** The answer says so with a code of its own.

## The tools

| Tools | Way |
| --- | --- |
| `list_windows`, `bring_to_front`, `set_window_frame` | `EnumWindows` gives the order from front to back. A window that DWM hides (`DWMWA_CLOAKED`) is on another desktop or asleep. Its frame is `DWMWA_EXTENDED_FRAME_BOUNDS`, because `GetWindowRect` counts an invisible edge. A move adds that edge, makes a maximized window a normal one first, and gives a minimized window its later frame |
| `list_apps`, `launch_app`, `kill_app` | Processes with a window, the entries of `shell:AppsFolder`, `CreateProcess` with `SW_SHOWNOACTIVATE`, `IApplicationActivationManager` for apps of the Store. The id of an app is that of its entry (Proven for the entries), and a program without an entry has its path as id. For `default_apps`, `AssocQueryStringW` names the app that Windows opens for a web address, a mail address, a text file, a PDF file and an MP3 file. Windows keeps no choice for chat, notes and a terminal, so `windows/usual_apps.blood` knows some apps for these |
| `get_window_state`, `verify_state` | UI Automation with a cache for each level, so that a page of 5,000 controls needs no call for each property |
| Pictures, and a part of one (`region` of `get_window_state`) | `PrintWindow` with `PW_RENDERFULLCONTENT`. An app that does not answer gives the last picture that `GetWindowDC` holds of it. `PrintWindow` has no end of its own. So with `capture_timeout_ms` a second run of Blood Drive takes the picture (`blood-drive window-picture`), and the first one ends it when the time is over |
| The picture of the screen, and `capture_filter` | `BitBlt` of the main display. The filter gives the places that stay and the places that go black (`driver/base/picture_filter.blood`), and `photo.blood` paints them into the pixels before the picture is scaled. A window without a title and without a bar, such as a tip, is not in `list_windows`. When it belongs to an app that the filter leaves out, it goes black too |
| `set_value`, `type_text` | `ValuePattern`, and the own messages of a classic combo box, field, slider or date, because the app hears nothing of the other way (Proven with WinForms). At the caret, `EM_REPLACESEL` or the text pattern |
| The proof of a press (`evidence` of `click`) | Before the `Invoke` of a button, UI Automation gives the texts in the box of the button, and those one level up when that box is a pane or a group. A text that says something else after the press confirms it. A press that writes the same text again stays `unverifiable`. A plain click at a point is read back the same way when the control under the point has a window of its own, as a button, a check box and a radio button of a classic app have: the new state of a check box or a radio button confirms it, or a text beside a button that changed. A click at a point of a page of Chromium stays `unverifiable` |
| `press_key` | `WM_KEYDOWN` and `WM_KEYUP` behind, `SendInput` in front. The key of a shortcut comes from the layout of the app that gets it, and else from the American keyboard (`chord_key`) |
| `invoke_menu` | `GetMenu`, `WM_INITMENUPOPUP` and `WM_COMMAND` for a classic menu, which stays closed (Proven with WinForms). UI Automation for the others. A kit that makes its items late has to open the menu for a moment |
| `drag`, `scroll` | Messages or the scroll pattern behind, `SendInput` in front. A drag with `path` passes each point of the list, behind and in front. A drag behind waits for an answer of the app after each move, so that no move still waits in the app when the drag ends. A scroll behind does the same after each turn of the wheel and each page, so its evidence tells the whole way. A second process watches over a drag with the person's pointer, and lets the button go when Blood Drive is killed (`driver/windows/holdguard.blood`). A click or a key needs no such guard, because its press and its release go to Windows in one call (Proven) |
| `hold` of `click` | The press and the release are two posted messages, so the pointer and the buttons of the person stay as they are. A second process waits for the end of Blood Drive and sends the release then (`driver/windows/hold.blood`). The button also comes up before each action that would be wrong with it: `Desk.act_on_windows` asks before it sends anything (Proven: `./drive windows kits held`) |
| `clipboard_read`, `clipboard_write` | The clipboard of Windows. `ExcludeClipboardContentFromMonitorProcessing` marks a secret. A tool that only borrows the clipboard gives each form back |
| Agent cursor | A window for each cursor that no press reaches, just above the window that the agent uses. See below |
| Recording | A second process of Blood Drive takes the main display 15 times a second with `BitBlt`, draws the pointer into it, and packs it as H.264 with the sink writer of Media Foundation. The file has parts, so it plays also when the program ends at once. A hold and the end go through a page of memory that both processes share. `driver/windows/film.blood` (Proven: `./drive windows recording`) |
| `blood-drive vision install`, `parse_visual_regions` | The add-on is the one of Linux as a program for Windows: our own runner and text reader, with no library beyond Windows. It gives the same regions (Proven in a session without a screen). It ends with the app through a job (`driver/windows/keeper.blood`), and the installation moves its folder in two steps ([vision.md](vision.md#how-the-driver-uses-it)) (Proven: `./drive windows addon`) |
| `agent_display` | Refuses with `display_unavailable` and names the way behind other windows. Windows makes a display only through a driver that Microsoft signed. [choices.md](choices.md) says why Blood Drive uses no hidden desktop in its place |
| The front | A thread looks each 4 ms while an agent works behind or an app starts, and gives the front back to the window that had it. After five times, or when the person clicks the new app, the app keeps it. `driver/windows/staying.blood` |
| Limits for all people of a computer | `C:\ProgramData\Blood Drive\limits.json`. Every user can make files there, so a list counts only when an administrator or the person wrote it. When another user can change it, no agent works until that is corrected |
| Safety | No input to `consent.exe`, `LogonUI.exe`, `CredentialUIBroker.exe`, or while another desktop than `Default` has the input |
| `debug_window_info` | Exists only here: the class, the styles and the kit of each window of a program, the path and the rights of the program, and the control that has its keyboard. It only reads. `driver/windows/window_info.blood` |

## The cursor of an agent

`driver/windows/stage.blood` decides what shows and when, and `glass.blood` holds the window. The pictures are those of Linux (`driver/base/cursor_sketch.blood`). (Proven)

- **The window** has `WS_EX_LAYERED`, `WS_EX_TRANSPARENT`, `WS_EX_NOACTIVATE` and `WS_EX_TOOLWINDOW`. It covers the whole way of a move, and `UpdateLayeredWindowIndirect` takes over only the part that changed.
- **The order.** `SetWindowPos` puts a window *behind* the one that the call names. So the cursor goes behind the next window above its target. When only windows that always stay on top lie above the target, `HWND_TOPMOST` and then `HWND_NOTOPMOST` bring the cursor there. `HWND_TOP` needs the right to take the front.
- **News.** `SetWinEventHook` tells the thread when a target moves, hides or closes, and when the order changes. An app with the rights of an administrator tells nothing, so the thread also looks 5 times a second while a cursor shows. While none shows, it has no window and no hook, and it waits without an end.
- **Pictures.** `PrintWindow` draws one window alone, so a cursor is never in it. For a picture of the screen, the thread sets `WDA_EXCLUDEFROMCAPTURE` and takes it away 0.25 seconds after the last one. The person sees the cursor all the time. The mark does not stay on for good, because then no recording would show the cursor. A film misses the cursor for the time of such a picture, as on Linux.
- **The windows of Blood Drive** have the class `BloodDriveCursor`, and no list shows them.
- **The letters** of the name come from the files of the fonts of Windows, first `segoeui.ttf`.

## What cost time

- A message that somebody sends overtakes one that somebody posts. An answer to `WM_NULL` therefore does not say that the app worked off a posted key. Wait for the outcome. (Proven)
- `GetMenuStringW`, `GetMenuState`, `GetSubMenu` and `GetMenuItemID` read the closed menu of another process. (Proven)
- `ElementFromHandle` waited more than 40 seconds in a session without a screen, although both limits of UI Automation were set. So ask `ProcessIdToSessionId` first: the session 0 has no desktop. (Proven)
- A message of the date field carries an address inside of the app. `VirtualAllocEx` makes room there. (Proven)
- The editions N of Windows have no Media Foundation. A program that names `mfplat.dll` in its link does not start there at all, so the video loads it when it needs it. (Named)
- To build for Windows as far as the link, on any system: `blood build drive.main --dev --target windows-x64 --emit ir -o FOLDER`. Each `declare` in the result must be a name that `GetProcAddress` finds.

## The app

The app runs in the session of the person and starts with the first call, as on Linux. Agents reach it through a door of its own (`driver/windows/door.blood`), because the library of Blood has no socket of a file on Windows. (Proven)

The door is a port of this computer and a secret in a file, so other users must not read that file. Windows closes `%LOCALAPPDATA%` to them. A folder that the person names with `BLOOD_DRIVE_HOME` is made with rights for the person, Windows and its administrators alone. When it is there already and another user can open it, the app does not start, and says how to close it. `driver/windows/rights.blood` (Proven)

**One command of PowerShell installs it**, and the same command updates it: `driver/app/install.ps1`. It needs no rights of an administrator. The program is one file in `%LOCALAPPDATA%\Programs\blood-drive`, and the settings lie in `%LOCALAPPDATA%\Blood Drive`. (Proven: `./drive windows installer`)

- **The archive.** The script holds its SHA-256, unpacks it only when that fits, and starts the new program once before it changes something.
- **The exchange.** Windows lets nobody write to a program that runs, but the file can get another name. So the old app stops through its own command, its file goes into a folder `.blood-drive.…` beside it, and the new file takes its name. An agent can start the old one again in between, so the app is stopped once more. After an error and after Ctrl+C the old file comes back.
- **The login.** An agent can live in a service or in a remote shell, where Windows has no screen. An app that such an agent starts sees nothing. So the app starts with the desktop, through the key `Run` of the person, and all agents find that one. The entry runs `blood-drive permissions`, which starts the app and ends. `conhost.exe --headless` keeps the window of a terminal away.
- **The Path** of the person gets one entry in front. The names in it, such as `%USERPROFILE%`, stay names. The uninstall takes only this entry out.
- **A terminal of an administrator** installs the program and does not start the app, because the app would lend those rights to every program of the person. The app itself refuses such a start too (`start_fault`), unless Windows gives all programs these rights.
- **There is only a program for x64.** The linker gets the libraries of Windows from MinGW-w64, which the image of the build has for x64 alone, and `start.c` holds assembly of x64. Blood itself makes the code for arm64 from the same source. Windows 11 on arm64 [runs programs for x64](https://learn.microsoft.com/en-us/windows/arm/apps-on-arm-x86-emulation), and Windows 10 there does not. (Named)
- **Nobody signs the program.** [releasing.md](releasing.md#once-a-signature-for-windows) says what SmartScreen and Smart App Control do then.

`check_for_update` and `blood-drive vision install` use the `curl.exe` that belongs to Windows, with its full path. Wine has none.

## The test machine

Tests that click run in a virtual machine with a real Windows, never on a computer that a person uses. A container of [dockur/windows](https://github.com/dockur/windows) holds the test edition of Windows 11 Enterprise, which Microsoft gives away for 90 days. The 90 days begin with the setup, so a script makes the machine again from nothing. Wine shows early whether a call has the right form. It is no proof, because its UI Automation, its pictures and its rules for the front are its own.

The test apps are one app in WinForms, one in WPF, one in plain Win32 and the page in Electron. .NET Framework is part of every Windows, so they need no tool to build.

## Compared with Cua Driver

`./drive windows cases` runs each case of `tests/vm` and `tests/windows/cases` through both drivers, and a case of Blood Drive alone (`"ours": true`) through Blood Drive only. In the run of 2026-12-31, Cua Driver 0.90.0 passed 116 of the 416 cases that both drivers run, and Blood Drive passed all 492 of its cases.

Each driver has its own vision add-on in the cases of `parse_visual_regions`. `tests/windows/setup/tools.ps1` installs `cua-perception` 0.2.1 for Cua Driver, and the C++ runtime of Visual Studio, which the worker of that add-on needs and which a new Windows does not have. A case without an add-on gives Cua Driver an empty home.

This is no score, because the cases describe what Blood Drive has to do. In 141 of the 300 cases that Cua Driver fails, only the reply differs, or one driver refuses what the other one does. In the rest, the app did not get what the case asks for, or the person lost the front. In 13 cases, Cua Driver 0.90.0 refuses the input `post_action_wait` on Windows. These differences count most:

| What the agent does | Cua Driver 0.90 | Blood Drive |
| --- | --- | --- |
| Opens a menu of a covered window | The window comes to the front for a moment, in 13 cases. It takes the person's keyboard for that time | The front stays |
| Types, presses a key, drags, scrolls or clicks with the right button in a covered page of Chromium or Electron | Refuses, and asks for the front | Works behind |
| Presses a chord in a covered window of Windows Forms | Refuses, and asks for the front | Works behind |
| Starts an app by the name `s` | Starts the console Services as administrator | Refuses, and names no app |
| Sets a date of Windows Forms, or a date, a slider or a long text of a covered page | The app never hears of it | The app hears of it |
| Clicks at a point outside of the window, or names an action that does not exist | Sends a click | Refuses |
| Presses a key with a name that no keyboard has, such as `banana` | Types the first letter into the field, and answers that it pressed the key | Refuses |

## The order of the work

1. **The build and the seam.** `blood-drive version` and all unit tests run. Each choice between two systems knows a third.
2. **Seeing.** Windows, apps, controls, pictures, displays.
3. **The app.** Socket, `mcp`, `call`, `stop`, the guards.
4. **Acting.** Clicks, text, keys, values, menus, drag, scroll, the front.
5. **The cursor, the clipboard, the recording.**
6. **Safety.** Prompts, the lock, limits, rights of an administrator.
7. **The cases.** Each gets a member `windows`. Both drivers run side by side.
8. **Install and update.** One command (`install.ps1`), a signature, the vision add-on.
