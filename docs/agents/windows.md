# Windows facts

Learned in `./drive windows` (Windows 11 Enterprise 25H2, .NET Framework 4.8, Edge and Electron), unless a line says otherwise. Each guard in `driver/windows` rests on one of these. [docs/windows.md](../windows.md) has the design and the order of the work.

## A click in a covered window

- **A posted mouse message works off in a covered window**, when it goes to the deepest child under the point. The person's pointer and front stay.
- **An app asks Windows, and not the message, whether Shift or a button is held.** So our thread joins the thread of the app (`AttachThreadInput`) and says it with `SetKeyboardState`. Nothing between the join and the end of it may leave the thread: wait with `WinCore.nap`.
- **A sent message goes ahead of posted ones.** So one answer to `WM_NULL` says nothing about a posted key. An app answers only when it asks for its next message, so N posted messages are worked off after N + 1 answers (`drained`). Give the keys back only then.
- **A drag must not send its moves faster than the app takes them.** An app with more work than time left most moves of a drag in its queue, the drag answered that it was done, and the read or the value that came next went ahead of the moves. The value was set in the middle of the drag, and the last moves changed it again. So a drag behind waits for the app after each move (`Pane.haul` in `dragging.blood`), and a slow app gets a slow drag. Donor with `--slow-drag` is such an app (`tests/windows/cases/run_steps/slow_app.json`).
- **A scroll behind has the same fault, and its answer shows it.** The turns of the wheel and the pages are posted messages too. With an app that needs longer for a turn than the next one takes to come, the scroll ended while turns still waited. Its evidence told the way of the turns that the app had taken, and the app scrolled on after the answer. So `WinTrail.turn` and `WinTrail.pages` in `scrolling.blood` wait for the app after each message, as the drag does. Donor with `--slow-wheel MS` is such an app (`scroll/slow_app.json` and `scroll/slow_pages.json` in `tests/windows/cases`). A read after the scroll does not show the fault, because a read waits behind the turns: the case has to hold the evidence of the scroll.
- **One answer after a posted message is not enough: the next question must come a moment later.** An app answers a question while it looks for its next message. A question that comes in that same moment is answered at once, before the app has taken the message out. A slow list answered twelve questions in a row that way, and twelve of fifteen pages waited in its queue while each had its answer. The answer of the scroll told 12 pages, and the app scrolled 15. So `follows_queue` in `act.blood` sleeps 4 ms after each answer, as `drained` does: the app takes the message in that time, and the next answer comes only after its work on it. A case sees the fault only when it holds the exact way that the answer tells.
- **Windows joins turns of the real wheel that wait.** In front, a slow app gets fewer messages than turns were sent, each with a longer way, and the content ends at the same place. So the scroll in front needs no wait for each turn (`scroll/slow_front.json`).
- **Typing into a field that tells its text needs no answer after each sign.** `WinField.settle` waits while the text of the field still changes, so the next step comes after the last sign also with a slow app (Donor with `--slow-keys MS`, `type_text/slow_app.json`).
- **A click at a point can be read back when the control under it has a window of its own.** A button, a check box and a radio button of a classic app are such windows, and `ElementFromHandle` of that window gives the control without a walk through the whole window (`control_of_pane` in `press.blood`). The app takes the click out of its queue first, so the state is read for up to 300 ms. A page of Chromium is one window for all its controls, and a question for it would switch its accessibility on: such a click stays `unverifiable`.
- **A button of Windows Forms looks which window lies under the real pointer** when the press ends, and does nothing when that is another one. `BM_CLICK` presses it. Posted, it does not wait for a dialog that the button opens. A radio button there ignores `Select` of UI Automation and takes `BM_CLICK` too.
- **`HTTRANSPARENT` as the answer to `WM_NCHITTEST`** gives the pointer to the window that holds the part. A title bar that an app draws itself works so.
- **An open list lies in a window of its own** (`ComboLBox`). `Select` of UI Automation chooses an item there and leaves the list open. A click on the item closes it.
- **`Select` of UI Automation changes a list box and a tab bar of Windows itself, and tells the app nothing.** The tab is on, and its page does not come. `choosing.blood` sends the word that a click would: TCM_SETCURFOCUS for a tab, and LBN_SELCHANGE to the parent of a list box. A list view, a tree and a field tell their app by themselves. The test app writes "unheard" in place of "change" when it sees a new value and heard nothing.
- **A date field takes keys only after WM_SETFOCUS.** Before that, `DTM_SETSYSTEMTIME` and the arrow keys change nothing that its app hears of.
- **The entry of the File Explorer takes no folder**: it opens its start page. `explorer.exe FOLDER` opens the folder.
- **`WaitForInputIdle` does not say that an app still starts.** A .NET app counted as ready before it took its first message. `GetUpdateRect` tells it: a window that waits for its first picture wants all of its inside drawn.

## Chromium, Edge and Electron

- **They hear posted clicks, keys and signs while others cover them**, and call them trusted. Cua Driver 0.90 sends a click there, and refuses keys and signs.
- **UI Automation gives a control the keyboard only together with the front.** `SetFocus` and `LegacyIAccessible.Select` both bring the window forward for some 20 ms, also with the front locked. A posted click on a text field and the Tab key do the same work and leave the front (`page_keys.blood`).
- **`GetGUIThreadInfo` says that a covered browser still has the focus in its queue.** So `SetFocus` of Windows sends it no message.
- **A line break is heard only as the key.** `WM_CHAR` with 13 does nothing.
- **A page that nobody can see loses its inner window.** 1 to 2 seconds after another window covers all of it, `Chrome_RenderWidgetHostHWND` moves below a hidden window, and only the outer window hears. The page then draws no pictures and joins all moves of a drag into one before the release.
- **One piece of news wakes a page that nobody can see.** Chromium marks a window as hidden when others cover all of it: the page gives no controls, draws nothing and hears no input. While the task bar shows small pictures of the windows, Chromium keeps all pages alive, and it learns that from the event `EVENT_OBJECT_SHOW` of a window with the class `TaskListThumbnailWnd`. `awake.blood` sends that event for a window of ours. The page gets `visibilitychange`, and nothing on the screen changes. A test must cover **all** of the browser, because a strip of some points already keeps the page alive.
- **Chromium drops a posted wheel message under another window.** It asks `WindowFromPoint` which window lies there. `SetScrollPercent` of UI Automation scrolls the part.
- **A date of a page is a row of small fields**, and it takes no date as a whole. Each part takes a click and then its digits.
- **An editor of a page shows several spaces as one**, when they come through UI Automation. U+00A0 in every second place stays.
- **After Tab the page tells its new selection first**, and only some 100 ms later which control has the keyboard.
- **The outer window asks for the news that the pointer left**, after each move without a button. Windows sends that news at once, because the real pointer is elsewhere. A page that follows a held thing would lose it. So a drag sends one plain move, waits 60 ms, and presses only then.
- **HTML drag and drop starts a real session of Windows.** It follows the person's pointer and drops into the window there. The window with the class `CLIPBRDWNDCLASS` has the mouse then. Escape ends the session, and the button has to count as held until it is gone.
- **The controls of a page come a moment after the first question.** Until then the window shows only its frame.
- **A second right click at the same place** hits the menu that the page drew itself.
- **Electron ends at once when an option follows an address** on its command line. The address comes last.

## The front

- **`SetForegroundWindow` is refused** to a program that got no input. One empty event of `SendInput` makes Blood Drive that program (`nudge`).
- **`LockSetForegroundWindow` keeps other programs from the front**, but not one that got input of its own, one that UI Automation asks, or one that the system starts for us. `staying.blood` looks each 4 ms and gives the front back.
- **With that lock, nothing comes to the front when the front window closes.** Blood Drive brings the next one forward.
- **A new window lies over the front window also without the front.** Blood Drive puts it below.
- **A window that comes to the front lies over the others only a moment later.**
- **The key of Windows opens a panel that keeps the front**, such as the clipboard with V. In the background no window gets it, so the tools refuse it.

## Controls and text

- **The text field of Windows Forms has no text pattern.** `EM_GETSEL` tells the selected part.
- **The slider of Windows Forms says percent** in its value. `TBM_GETPOS` tells the number of the app.
- **UI Automation cuts the value of such a text field after 4096 units.** `WM_GETTEXT` gives all of it.
- **An upright slider of Windows Forms counts from the bottom**, and the slider of Windows itself from the top.
- **The text that shows the effect of a button is often no sibling of it.** Windows Forms puts the button into a pane, and the status line lies beside that pane. So `texts_beside` in `windows/beside.blood` keeps the texts in the box of the button and, when that box is a pane or a group, those one level up. The top window lends none: its texts belong to the whole window.
- **Rows of a list that are out of view are no limit of the reply.** A long list gives only the rows in sight. The walk has to count the others as `away`, and not only as `skipped`: else the note says that `max_elements` is used and sends the agent to a larger `max_elements`, which changes nothing. The note about rows out of view names `full_output` as one remedy, so a read with `full_output` has to go to every row, as a read with `query` does (`get_window_state/native_table` and `get_window_state/far_rows`).
- **`AssocQueryStringW` names a question of Windows when the person chose no app.** For such a kind of file the program is `OpenWith.exe` and the name is "Pick an app". An app of a package has an entry id (`ASSOCSTR_APPID`) and no program.
- **A command line runs on most computers without a person**, because scripts and other programs start `powershell.exe` and `cmd.exe`. So a command line that runs is no sign of the terminal that the person uses.
- **The calendar of Windows Forms allows several days**, also when its app allows one. Only `MCM_SETSELRANGE` sets it, and only a key tells the app.
- **`EM_REPLACESEL` puts a long text in as one change.** An app that looks at its whole text after each sign needs half a minute for 4000 signs.
- **A control on a hidden page of a tab bar stays alive** for UI Automation. `IsWindowVisible` of its own window tells that nobody sees it.
- **The check mark of a menu of Windows Forms** shows only in the older state (`LegacyIAccessible`, 0x10).
- **Text on the clipboard has two signs for the end of a line**, and the owner is asked for it at the first read.
- **`ElementFromHandle` can wait over 40 seconds in session 0**, which has no desktop.
- A field of WPF puts its text cursor at 0 each time it gets a whole new text through UI Automation, so the next text would go before this one. Blood Drive puts the cursor behind its text again with a range of the text (`put_cursor`). That needs no keyboard.
- A field with styles of WPF (`RichTextBox`) has no value. Only the property `IsReadOnly` of its text says that a person can write there.
- A check box of WPF that UI Automation turns over raises `Checked` and `Unchecked`, and no `Click`. An app that listens to `Click` alone hears nothing of an agent.
- **`SetFocus` over joined threads comes back only when the app has worked off the change.** A field that opens a dialog while it loses the keyboard keeps the caller for as long as the dialog stands. So `focus_pane` lets a thread of its own do it, and waits 1.5 seconds. `click/dialog_in_the_way` holds it.
- A message with an address inside of the app (`VirtualAllocEx`) that was not answered in time still comes. Its memory has to stay.
- **Each thread has a keyboard layout of its own**, so the layout of the front app says nothing about a covered one. `VkKeyScanExW` answers for a text: "/" is Shift and 7 in German, "[" is AltGr and 8, and "c" is nothing in Russian. A shortcut with these extra keys is another shortcut. `chord_key` takes the key without Shift, and else the one of the American keyboard.
- **A sign of `SendInput` with `KEYEVENTF_UNICODE` is not in its message.** Windows keeps the sign of the last such key that the app has read, and `TranslateMessage` takes that one. An app that reads ahead writes the last sign several times. So `signs_as_person` sends one sign, and waits until the app asked four times for a message, with a rest between the questions. On a busy computer one look can still answer several questions, so it also stains one pixel with `InvalidateRect` and waits until `GetUpdateRect` says that it is clean: Windows lets an app paint only when no key and no character waits. `donor --gulp` reads ahead.

## Rights, the lock and pictures

- **`WM_NULL` passes to an app of an administrator, and nothing else does.** `PrintWindow` fails there with 5, UI Automation gives an empty tree, and `SendInput` over it does nothing and says nothing. So ask for the rights of the program first (`rights.blood`).
- **The lock screen has two steps.** The first shows a picture, and an app of Windows (`LockApp`) draws it on the desktop of the person. `OpenInputDesktop` still says "Default" then, and posted keys still reach the apps. `WTSSessionInfoEx` tells the lock from its start.
- **A video goes on through the lock.** While the screen is locked it repeats the last picture of the desktop, so no part of the password screen gets into it. `locked_video` in `tests/windows/harness/prompts.blood` holds that the video ends whole.
- **`PrintWindow` waits without an end for an app that hangs.** Ask with `pane_answers` before it. Only the end of the process that calls it ends the wait, so a picture with `capture_timeout_ms` comes from a second run of the program (`blood-drive window-picture`).
- **A list of windows is not all that a picture of the screen shows.** `windows_windows` leaves out a window without a title and without a bar, such as a tip. `capture_filter` paints by the places of windows, so it asks `System.bare_windows` for those too. `get_desktop_state/bare_window` holds it, with `--tip` of the test app Cover.
- **The words of an input come from `contract/linux.json` when `contract/windows.json` has none.** An input that Linux refuses says "Refused on this system" there. So an input that Windows builds needs its own text in `contract/windows.json`, and `./drive contract` does not ask for it.
- **An app that knows nothing of dense displays** draws itself at 96 dots for each inch, and Windows makes that larger on the screen. Windows also changes the place in a posted mouse message for it, and UI Automation gives places of the screen. Only `PrintWindow` gives the small picture, so `photo.blood` makes it larger.
- **An area of Windows Forms without a name takes the text of the label before it** as its name for UI Automation. With a secret in that label, the whole area would count as secret.
- **`IsClipboardFormatAvailable` tells the mark of a password manager without `OpenClipboard`.** A program that opens the clipboard again and again keeps others from it.

## Files and programs

- **Windows removes no program that runs, and nobody can write to it.** Its file and the folder around it can still move. After the end of the program, the file goes at the first try. (Tried with .NET in PowerShell, with the vision add-on)
- **A file that somebody reads keeps its folder in its place.** The move of the folder says "access denied" until the reader closes the file. A look of our own at the add-on is such a reader too.
- **`std.sys.Fs.exchange` always fails on Windows.** Move the old thing away, move the new one in, and bring the old one back when that fails (`take_place` in `driver/base/addon.blood`).
- **`std.path.parent` knows only `/`.** For `C:\a\b` it gives nothing. Use `folder_above`.
- **The mode of `create_dir_mode` means nothing on Windows.** A folder has the rights of the folder around it.
- **`std.sys.Fs.resolve` fails with the kind `Invalid` for a name that Windows does not take**: one with a colon, such as `tape:hidden`, or one with a dot or a space at its end. Windows drops that dot or space, so such a name can stand for a protected folder. The guard for the files that a tool writes refuses each of them with `path_protected`, and its words name no missing folder (`unresolved_refusal`).
- **The standard input and output of Blood carry bytes as they are**, without a change of the end of a line.
- A helper that has to outlive the app starts with `own_group: false` and `detached: true`. Else Windows ends it together with the app, and only sometimes before its work is done: test it with `TerminateProcess` right after the press, because `taskkill` is so slow that the fault hides.

## What an app of Windows does on its own

- **The Notepad of Windows 11 copies and pastes only with its window in front**, also from its own menu. `Edit > Time/Date` and `File > Save` work behind.
- **Notepad opens its old tabs again after it was ended.** A tab whose file is gone asks for a name at `File > Save`. So the test machine deletes the saved tabs after each case (`forget_tabs`).
- **A list of 500 rows costs one call for the row and its cells, 1 to 2 ms each.** A read from the top ran out of time before it came to the rows in sight. So a read asks for no cells of a row out of sight, when the list has more rows than the reply has lines.
- **Windows needs its time for each row of such a list, whatever the read asks of the row.** `FindAll` over the rows of a `SysListView32` took as long with the kind of the row alone as with the fact `IsOffscreen` alone, and that one call took most of the time of the whole read. No request makes it shorter, and nobody can stop it. On a busy computer the read ends with `PARTIAL TREE` and the way to the rest, which is true. So a case that reads a long list gives `timeout_ms`, and it proves with `nodes_visited` of a `verbose` read that the read left the rows out of sight alone (`tests/windows/cases/get_window_state/far_rows.json`).
- **A button of Windows Forms without a stop for the keyboard ignores `BM_CLICK`** and hears the press of UI Automation. Nothing tells the two kinds apart, also not `IsKeyboardFocusable`.
- **A dialog that opens inside of a press of UI Automation shows no controls** until that call ends, because the app is still inside of it. After `BM_CLICK` it shows them.
- **Windows Forms can put the old frame back** when a window opens again that got a new frame while it was minimized. So `bring_to_front` gives it the frame of the agent once more.
- **`GetForegroundWindow` names a window before it lies over the others**, and `WindowFromPoint` can name no window at all in that moment. A click went into the app of the person that way, once in 40 first clicks. Ask twice, and take no window for an answer of "not yet".
- **A control of Windows Forms costs 2 ms to read**, whatever the number of its facts (5000 buttons: 10 seconds).
- **`GetWindowDC` holds the last picture of a window whose app hangs**, also under other windows, when the app draws without the graphics card.

## The installer and PowerShell

- **A program that runs can get another name or folder on its disk.** Nobody can write to it or delete it until its last process ends. `QueryFullProcessImageNameW` then gives the new place, and `Process.Path` of PowerShell still gives the old one.
- **`New-Object` turns a text into what the first fitting call wants.** `'DeleteOnClose'` became `true` for "asynchronous" in place of an option of `IO.FileStream`, and no error came. Give such calls typed values: `[IO.FileOptions]::DeleteOnClose`.
- **`irm ADDRESS | iex` runs inside of the terminal of the person.** `exit` closes that terminal, and each name stays in it. So everything stands in `& { … } @args`, and a failure is a `throw`: it leaves the terminal open, and `powershell -c` ends with 1.
- **`iex` takes no words for a script.** `& ([scriptblock]::Create((irm ADDRESS))) -Uninstall` does, and `@args` hands the options down with their names.
- **With `$ErrorActionPreference = 'Stop'`, a line that a program writes to standard error ends the script**, also with `2>$null`. `Ask` in `install.ps1` switches this off for its call.
- **`GetValue('Path')` of the registry replaces the names in the value**, and `[Environment]::SetEnvironmentVariable` would write that back for good. Read it with `DoNotExpandEnvironmentNames`, and keep its kind.
- **A block that a function gets sees the names of that function first.** A parameter with the name of a variable that the block uses hides it.
- **`blood-drive.exe` belongs to the console**, so an entry in `Run` would open a terminal at each login. `conhost.exe --headless` starts it without one, and the app that it starts lives on.
- `blood-drive serve` from outside lacks `BLOOD_THREADS`. Each other command starts the app with it.
- `shutil.which` of Python looks into the current folder first on Windows, also with a `path` of your own.
- **The virus scanner of Windows lets no program start whose command line loads a script from an address of numbers and runs it.** `powershell -c "irm http://127.0.0.1:50999/install.ps1 | iex"` ends with "Access is denied" before PowerShell starts, and `Get-MpThreatDetection` shows the line. The same line with a name, such as `localhost`, starts. So the test of the installer names `localhost` in the command that a person copies.

## The test machine

- `./drive windows build` makes the program here. Only a command that sends the files, such as `cases` or `kits`, brings it into the machine.
- **`./drive windows cases` builds nothing.** It sends the program that `dist/windows` holds, also when the code changed after it. Run `./drive windows build` first after each change of the driver. A whole run once tested a program that was two hours old, and three new cases failed.
- **A run that is stopped here goes on in the machine.** The next run starts beside it, and each one ends the programs of the other: a driver "closed the connection with 1", and no test app starts in 30 s. Before a new run, end `python` in the machine (`./drive windows run 'Stop-Process -Name python -Force'`).
- **SSH closes the connection when the account is locked out.** Edge tries an empty password of Windows with each new profile, and ten wrong tries lock the account for ten minutes. `install.ps1` switches the lockout off.
- A round holds a lock. When you end it by hand, also end its `drive-tools windows` process.
- **A job of PowerShell lives on after its SSH connection ends.** Load that `Start-Job` makes in the machine for a test stays until `Stop-Process` ends each job by its number.
- `./drive windows tools` runs `tests/windows/setup/tools.ps1` in the machine again. The script installs only what is missing or has another version, so a machine gets a new tool without a new setup.
- **The vision add-on of Cua Driver needs the C++ runtime of Visual Studio, and a new Windows 11 has none.** Without `vcruntime140.dll` its worker `cua-perception.exe` ends with the status 0xC0000135, and Cua Driver 0.90.0 answers `worker_crashed` ("perception worker exited before completing its response"). `tools.ps1` installs both.
- **Cua Driver keeps its add-on in its home**, `%USERPROFILE%\.cua-driver\perception`, and `CUA_DRIVER_RS_HOME` names another home. A case with `"addon": "absent"` gives Cua Driver an empty home in `run_cases.blood`, and each other case leaves it the home with the add-on.
- `./drive windows cases --show TOOL` prints each answer and the log of the apps. The output of a case stands above its line with the result.
- Two wanted lines with `many` in a row never match: the reader passes only one of them.
- **A test app that ends with the code 1 had a fault on its window thread, and nobody reads what it writes as an error.** In 5 of 83 runs of `invoke_menu/app` (2026-12-31) a label painted while `Environment.Exit` ended the runtime, `Graphics.GetHdc` failed with "Parameter is not valid", and the handler of the app ended it with 1. The driver reads no shortcut from an item of an old Windows Forms menu, so only the exit code tells it that the app quit in order, and it said that the app can have crashed. The app now passes over a fault while it ends itself, and writes each other fault into its log as the event `fault`. The call took the same time in each bad run (276 ms against 182 ms): that points to one path in the code, and load gives many times.
- **OneDrive shows the notification "Turn On Windows Backup" five minutes after each start**, for 25 seconds. When the front window closes in that time, Windows gives the front to the notification, and the next test app does not get it. `tools/windows_machine.blood` switches all notifications off at each start (`QUIET`). The value `ToastEnabled` alone changes nothing: the service `WpnUserService` reads it when it starts.
- **`EnumWindows` does not list the window of a notification.** `FindWindowExW` finds it by the class `Windows.UI.Core.CoreWindow` and the title `New notification`, and `DWMWA_CLOAKED` tells whether it shows. The file `wpndatabase.db` of the person names the app that sent it.
- **An effect of the cursor that lasts a moment is in two pictures of a film at most.** The glow is strongest for one picture. A limit for the look at the screen belongs where the pictures before and after that one pass it too, far above what the other styles show.
