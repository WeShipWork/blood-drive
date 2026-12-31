# Test apps for Windows

`donor` and `cover` in C# with Windows Forms. They have the options, pages, controls and log lines of `tests/linux/apps/gtk3/donor.blood` and `cover.blood`. [tests/apps/README.md](../../apps/README.md) explains the options and the log.

`donor-old.exe` is the same `donor` as an app that knows nothing of dense displays.

`build.ps1 [FOLDER]` makes the programs with the compiler that belongs to Windows. The default folder is `C:\drive\apps`. That compiler knows C# 5 and nothing newer.

| File | What it holds |
| --- | --- |
| `log.cs` | The log and the options. |
| `native.cs` | The calls of Windows that Windows Forms does not have. |
| `kit.cs` | Hears the messages of each window and writes them down. |
| `donor.cs` | The window, the options and the start. |
| `pages.cs`, `lists.cs`, `canvas.cs`, `dialogs.cs`, `menus.cs` | The pages, the dialogs and the menus. |
| `cover.cs` | The app of the person. |
| `board.cs` | A plain window that `./drive windows cursor` moves around. |
| `wpf.cs` | An app of WPF for `./drive windows kits`, all controls in one window. |
| `eye.cs` | Plays the vision add-on for `./drive windows addon`. |
| `app.manifest` | Says that the programs know the density of each display. |

## What to know

- Each place counts from the visible frame of the window, in pixels. `frame`, `--at` and `--size` mean that frame too.
- The menu bar is inside the window, under the title bar.
- `id` of a control is its `AutomationId`, and its label is its `Name`.
- A raw line comes from a window message. `device` and `origin` say what Windows knows about its source.
- `key_code` is the virtual key code of Windows. `command` is the Windows key, and `option` is Alt.
- `dy` counts notches of the wheel.
- A menu, a popover and a dialog are windows of their own.
- The submenu `Recent Bags` holds `(empty)` until it opens.

## Options that only Windows has

| Option | What it does |
| --- | --- |
| `--layout NAME` | Gives Donor alone this keyboard layout: `00000407` is German, `00000809` British, `0000040c` French and `00000419` Russian. |
| `--gulp` | Donor reads all signs that wait before it writes the first one. A driver that sends several at once then writes the last one again and again. |
| `--slow-drag MS` | Donor needs so many milliseconds for each move of the pointer with the left button held. The moves of a driver that sends them faster wait in the queue of Donor, and what the driver asks next goes ahead of them. |
| `--slow-keys MS` | Donor needs so many milliseconds for each key and each sign that waits in its queue. |
| `--slow-wheel MS` | Donor needs so many milliseconds for each turn of the wheel and each word of a scroll bar that waits in its queue. |
| `--tip X,Y` | Cover opens a second window of 120 by 40 pixels there, in the color `#ffe680`, without a title and without a bar, as a tip beside the pointer is one. No list of windows names it. |

## Where a control of Windows differs

| Control | Difference | Cases |
| --- | --- | --- |
| Slider | Whole numbers only. | `set_value/numbers`, `drag/slider`, `drag/desktop`, `run_steps/drag_set_scroll`, `run_script/drag_set_scroll` |
| Rows and files to drag | Windows follows the real button and the real pointer during the drag. A posted message starts no drag. | `drag/row_covered`, `drag/row_open`, `drag/file_covered` |
| Button | It looks at mouse up which window lies under the pointer. A posted click on a covered button presses nothing. | each case that clicks a covered button by position |

## Left out

| What | Why | Cases |
| --- | --- | --- |
| The menu `Donor` with `About Donor` and `Hide Donor`, `hide`, `unhide` | An app of Windows has no such menu and cannot be hidden as a whole. `Quit Donor` is in `File`. | `invoke_menu/app`, `invoke_menu/hidden`, `bring_to_front/hidden` |
| `reopen` | Windows tells an app nothing when a person opens it again. It starts a second process. | `launch_app/runs_already`, `kill_app/foreign`, `kill_app/foreign_link`, `kill_app/own_again` |
| `--follow` | It waits for a display that the driver makes. The Linux app has no such option. | `agent_display/name`, `position`, `retina`, `work` |
| `--late-leave` | It holds back the way to the Dock. | `invoke_menu/late_window` |
| `--palette` | It is for a window of macOS that never takes the keyboard. | none |
| `custom_action`, `show_alternate` | UI Automation has no actions with a free name. | `click/token_actions`, `hover/covered` |
| `Undo`, `Redo`, `Select All` in `Edit` | The Linux app has none of them. | `invoke_menu/edit` |

Except for `--follow`, only the form of these cases for macOS needs these things. For `agent_display`, Linux has cases of its own in `tests/linux/cases/agent_display`, and they need no `--follow`.
