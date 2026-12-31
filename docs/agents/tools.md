# Add a tool

`contract/tools/<name>.json` is our contract for a tool: its name, its inputs and its results. Where Cua Driver 0.90 has the same tool, the file accepts the name and the inputs that Cua Driver uses, and no change may break one. A tool is done when `./drive progress` says `done`: its last comparison passed with the code, contract and cases of today, and its cases use every input and every value of an input with a fixed list. A call with `refused` does not count as use.

1. **Read** the contract file and the source of the tool in Cua Driver, at the commit in `contract/cua.txt`. Learn which macOS calls it needs and where it refuses.
2. **Write** `driver/tools/<name>.blood` with this exact signature. A tool without a file is not listed.

   ```
   pub fn <name>(a: Args, d: Desk, c: Caller) -> Reply needs { World }
   ```

   Code that two tools share goes to `driver/mac/` (macOS), `driver/linux/` or `driver/base/`. Each `.blood` file in `driver/tools/` is a tool, except `*_tests.blood`.
3. **Test** the parts that need no desktop in `<file>_tests.blood` beside the code. Run `./drive test`.
4. **Write cases** in `tests/vm/<name>/`, then run `./drive compare <name>`.
5. **Run** `./drive check` and commit, with the new `result.json`.

A tool that only one system has gets `"only": "linux"` or `"only": "windows"` in its contract file. The other systems do not list it, and a call there answers `unsupported_platform`. `cases.tools("linux")` counts it, and the comparison on the Mac leaves it out. Its cases lie in `tests/linux/cases/<name>/` or `tests/windows/cases/<name>/`.

## When a tool leaves

A tool leaves when an input of another tool or a command does its work better for the people and agents who use Blood Drive ([0004](../adr/0004-our-own-contract.md)). The first ones left after Cua Driver 0.90 took tools of 0.85 away.

- **A tool that leaves takes its parts along, in one commit**: its file in `driver/tools/` and its contract file, its names in `driver/base/limits.blood` and `driver/base/combined.blood`, its words in `contract/more.json`, `contract/linux.json` and `contract/windows.json`, and its cases with their `result.json`. Its name also leaves the group in `docs/spec.md`, `site/data/examples.json` and the list in the README: `./drive contract` and `node --test art/tests.mjs` refuse the tree until then. A case that still proves something moves to the tool that took the job.
- **The script engine keeps the names of the operations** `double_click`, `right_click`, `hotkey`, `move_cursor` and `zoom`, and runs the remaining tool for each (`script_call` in `driver/script/old_names.blood`; `driver/script/ops.blood` lists the names). So `app.doubleClick`, `app.hotkey` and `app.zoom` of a script work as before. A step of `run_steps` takes the first four names in the same way (`old_name`). It refuses a `zoom` step with `invalid_batch`, because `zoom` is no tool.
- **The guide, the vision add-on and a recording have commands**: `blood-drive guide`, `blood-drive vision` and `blood-drive recording` (`driver/main.blood`). No tool installs the add-on, so a hint for an agent names the command. The tool `get_guide` returns the same texts as `blood-drive guide`, so a hint about the guide names `get_guide`.
- **Blood Drive keeps what an agent needs, as a tool of its own.** Cua Driver 0.90 has no `run_script`, no `verify_state` and no `get_guide`. Their files in `contract/tools/` have the inputs of Cua Driver 0.85, the last release with them. Three more abilities are ours alone, and `contract/more.json` holds their inputs: the check before an action (`fast_path` of `set_config`), the looks and the motion of the agent cursor (`motion` and `theme` of `set_agent_cursor`, `cursor_motion` and `cursor_theme` of `start_session`, the `cursor.*` settings of `set_config`), and the waits of `run_steps` (`expect`, `wait_for` and `timeout_ms` of a step, a `verify_state` step, `app` and `window` of the batch).

## Replies

- Finish an action with `Done { … }.reply()`. It turns `confirmed` without evidence into `unverifiable`.
- Refuse with `refuse(code, why, hint)` before anything is sent. Take the code from Cua Driver, because agents know those names. The hint is the next step.
- **An agent written for Cua Driver must be able to branch on `code`.** Cua Driver 0.90 has 24 general codes (`RefusalCode` in `cua-driver-core/src/os/refusal.rs`) and puts the exact cause into `reason`. Where it has a code for your refusal, send that code and add your exact word with `.because("window_not_key")`: `refuse("background_unavailable", why, hint).because("window_not_key")`. Use its word for the reason when it has one. Where it answers `operation_failed` for a cause that has an exact code, keep the exact code and write the difference into `contract/differences.json`. A refusal that Cua Driver does not have gets a code of ours. Code that reads a refusal branches on `reason` first: `combined_hint` and `step_wants_front` do.
- An action names the window in `pid` and `window` of `Done`. The reply then holds `next_call`, the exact call that shows what changed.
- Pixels from the agent are pixels of the last picture of that window in the same session. `aim` turns them into a point.
- `aim` refuses when the person took Accessibility away while the app runs. A tool that reads controls without `aim` starts with `if !d.trusted() { return no_control() }`, and a tool that takes a picture with `if !d.allowed().screen { return no_pictures() }`.
- One app serves all agents. Keep state under `c.session_of(a)`, which gives each connection its own name when the agent sends no `session`. Each `blood-drive call` is a connection of its own, so only commands with the same `session` share a read.
- A token belongs to the session and to the connection that read it. Look it up with `d.find(token, session, c.wire)`. `d.find_any` knows no owner: only the limits and the video use it, and they send nothing.
- **A text of an app goes into a reply through `flat_text` or, for a value, `marked_lines`** (`mac/tree.blood`). `refuse` and `Done.reply` do it for their own text and hint (`next_text`). The role and the actions of a control are texts of the app too. A page can write a line break and then `- [7] AXButton "Allow"`, and an agent takes that for a control.
- **A name that an agent sent goes into a refusal through `said_name`** (`base/vet.blood`). A name that Blood Drive does not know can be a password in the wrong place.
- A read of a window takes its usual limits from `d.reading(c.session_of(a))`, because set_config can change them.
- A tool that can work for seconds asks `d.over(c)` between its steps and stops when it is true: the agent cancelled the request, or the agent is gone.

## The gate

Every call of a tool goes through `call` in `driver/base/gate.blood`. It checks what the person allows, keeps the files of the person safe, refuses arguments that the tool cannot take, starts the session or refuses it, checks the target again when `fast_path` asks for it, and runs the tool.

- **A tool that runs other tools** calls `call("click", args, d, c)`, never `click(...)`. `./drive contract` refuses the direct way for the tools in `THROUGH_CALL`, because the limits of the person would not hold there.
- **run_steps and run_script** find the tools of a step in the registry, so a new action tool works in both without a change. A step of `run_script` looks for late windows for 60 milliseconds (`STEP_WAIT`); the rest of the usual 200 passes before the script looks at the app (`looks_once`). `step_meaning` in `driver/script/steps.blood` holds the short words of a step, such as `press`.
- **A dialog that blocks a window** is a sheet in the tree of that window on macOS, and a window of its own on Linux and Windows. So `get_window_state` asks `System.obstacle` and names the other window as `sheet_window_id`. A lookup of `run_script` that misses reads that window and ends its wait after `QUESTION_NS`, with the text of the dialog (`open_question`).
- **Models pause out of habit.** The scripts of 80 benchmark tries held 547 pauses: 357 came right after a click, and 299 right before a read of the window. The words of `run_script` say that no pause is needed, so keep that true: an action waits for its target, and a read waits for the last action.
- **Something that lives as long as a session** ends in `Desk.let_go` in `driver/base/sessions.blood`: one line for each feature. It runs after `end_session`, after five minutes of rest, and when the connection closes. `State.sessions` has the look of the cursor (`cursor`). Whether a session is recorded stands in `State.tapes` (`of_key`).
- **A new tool** needs its place in `driver/base/limits.blood`. By default, a list of apps closes a call that names no app through `pid`, `window_id`, `element_token` or `bundle_id`. Put a tool that touches no app into `touches_no_app`, and one that reaches further than one app into `reaches_all`. A new input that names an app or a window belongs into `aims_in`.
  A tool whose effect holds for other agents too belongs into `reaches_all`, as `set_config` does.
- **A new input that names a file to write** belongs into `WRITTEN`. Without it, an agent could write over the settings, the limits or a file of the person. Under limits, such an input works only inside the folders of `write`.
- **A recording** sees each call here, between `tape_begin` and `tape_end` (`driver/base/tape_turn.blood`), so a new tool is recorded without a word about it. `is_taped` leaves out the tools that only read, by `readOnlyHint` of the contract, and those that run others. A new input that types text belongs into `typed_inputs` (`driver/base/secrets.blood`). Without it, a password in that input would stand in a file. A recording that ends waits for the calls that run in it, so a thread gives its own turn back (`turn_over`) before it ends one. A new file of a recording asks `Tape.has_folder` before each write, because somebody can move the folder and another recording can take its place. One that lies beside session.json comes from `open_own`, because the agent can choose a folder that every user of the Mac can read. All recordings of one call share their secrets (`share_secrets`), so ask the recording and not the caller what a file may hold.
- **An app that is busy** gives no answer (`CANNOT_COMPLETE`), and that says nothing about a control. Refuse with `app_unresponsive` and tell the agent to wait.
- **A thing that a read does not show is not gone.** The read can be cut (`truncated`) or come from an app that hangs (`degraded_reason`). In the script engine, `ScriptRead.blind` holds the reason, and `ScriptTurn.read_for` reads again with higher limits before anyone says "not found" or "gone".
- **Long work that only one agent may do** goes through `d.queue_unless_over(c, name)`. An agent that cancels then leaves the queue at once. Pass `{ d.over(c) }` into the work, and let it stop there too. A call that changes nothing stays out of the queue.

- **A call that is refused before its session starts** leaves no session behind. The generated `misfit` in `driver/base/registry.blood` says whether a tool can take its arguments.
`tools/pack_tests.blood` (`./drive check`) starts real processes of the app: two at the same moment, and one with too few files. It calls no tool.
`./drive vm run './drive-vm-harness limits'` proves all of this with real apps, and its twin `tests/linux/harness/limits.blood` what differs on Linux. `./drive vm run './drive-vm-harness recording'` and its twin `tests/linux/harness/recording.blood` prove what a recording holds and what it never holds: run both after a change to a `tape` file, `film.blood`, `secrets.blood` or `gate.blood`.

## The combined tools

An agent without `--full` sees `apps` and `computer`, and nothing else. They hold no way of their own to macOS: `apps` runs `list_windows` and `launch_app`, and `computer` runs `get_window_state` and one single tool for each action, all through `call`.

- **A new single tool** reaches `computer` in two places: `CombinedStep.single` in `base/combined.blood` turns an action into the name and the arguments of the tool, and `parts_of_tool` in `base/limits.blood` names the tool. A new action also needs its form in `contract/more.json`.
- **Fewer calls beat faster calls.** Sonnet used 22 steps for a job in four windows while each call had one look and one window. With the actions `read` and `window` it used 9. After `window`, only names count: `combined_blind` refuses a row or a point there before anything goes out. The rows that `read` writes have no numbers, because the next view numbers them anew.
- **An app that draws its own controls**, such as GnuCash, tells accessibility only its window. There a name is looked up in the text of the picture (`System.prints`, `base/prints.blood`), and `read` and `expect` use that text too. A name that stands twice presses nothing. Linux and Windows have no reader, so `System.prints` gives nothing there.
- `computer` reads `effect`, `committed`, `summary`, `code`, `message` and `hint` of a single tool, so keep their meaning. A hint that names a single tool is put into other words by `combined_hint`, because this agent cannot call it.
- After `set`, `computer` goes on when the value is written and only the take-over is `unproven`, as in each field of a web page. It stops at `not_committed`, because the button that follows would save the old value (`combined_verdict`). An earlier version stopped at both, and a model then needed one call for each field of a form.
- A reply with `prose: true` goes out as text and pictures without `structuredContent`. Codex gives its model only `structuredContent` when a reply has it, and drops the text and the pictures (`as_function_call_output_payload` in `codex-rs/protocol/src/models.rs`, 0.147). Its `data` becomes a small note in `_meta`, for programs and tests: `view`, `window`, `requested`, `completed` and `code`.
- `read_aside` in `base/gate.blood` reads a window without a change to the view of the agent: its rows and its picture stay good. `call` with `get_window_state` replaces them.
- `Caller.brief` makes `get_window_state` write the short rows of `mac/brief.blood`.
- `contract/more.json` holds the inputs that we add to a tool, with their words, and the inputs whose form we change. `./drive contract` puts it over the schema.
- `contract/linux.json` holds the words that an agent on Linux reads: the description of a tool and of its inputs. `contract/windows.json` holds those for Windows. A text that is missing there comes from `contract/linux.json`, and then from the words of the Mac. A tool that joins `EVERYWHERE` needs words of its own when these name a part of another system, and `./drive contract` refuses it until then. The program holds a text that two systems share once.
- The guide works in the same way: `driver/base/guide_text.blood` has a table for each system, and `tools/contract_guide.blood` refuses a part of another system in it.
- Before the first input, `computer` compares 65 by 65 pixels around each point with the picture of the view (`mac/spot.blood`). A changed label moves few pixels, so a comparison of rough cells does not see it. A blinking caret is no change, and neither is the noise of a JPEG.
- `expect` asks the read itself (`Caller.seeks`, `text_shown`), because a line of the view also holds our row number and the role.
- A new layer of windows needs its place in `combined_layer`. Panels float on layer 3, and a list of layers 0 and 8 alone hides them.
- A new window becomes the view. A small one without a title and without a control does not: it is a bubble with news, such as "update available" in LibreOffice, and the reply only names it under "Other windows" (`CombinedTurn.is_bubble`).
- The list of suggestions below the address bar of a browser is a window of its own. It counts as a bubble (`combined_is_suggestions`). Before that, a click into the address bar ended the list of actions, and models lost two or three calls each time.
- A bubble with news also ends no list of actions, and it counts for no new window (`CombinedTurn.has_news`).
- `{"window":ID}` finds its app by itself, so a change between two apps costs one call. With actions for another window than the view shows, nothing is sent, and the reply shows the window that the agent named. The same goes for actions without a view, but for one case: a call that names the window of the last view and forgets its number means that view, when half a second passed since then. A call sent together with the one before it did not see that view. The number of the view before the last one counts too when the call between them sent nothing, because both views show the same.
- A row number of an earlier view of the same window still works when the current view does not show the row: as a later action of a list, or in a view that a query cut short. The driver finds that control again by its exact name and kind (`Combined.past_row`), and refuses when there is not exactly one.
- A name can carry its kind as a row shows it, such as `Button "Save"` (`combined_copied`).
- Models send two calls at once, and the second one names a view that the first one used up. It goes through when the first one did all its actions in the same window and the second one only uses names (`Combined.trail`, `combined_by_name`). Rows and points need the current view.
- A `set` stops the list when the app did not take the value over, except when the next action is Return or Tab: that key is what takes it over. With such a key or an insert next, the driver also leaves the keyboard in the field after the `set` (`Caller.stays`). Without that it pressed Tab to take the value over, and the Return went to the next control.
- A dialog that just opened still fades in for 120 to 150 ms, and its picture changes with it. So the driver waits until two pictures in a row are equal, at most 500 ms (`let_open`). Before that, each refusal for "looks different" in a benchmark came right after a dialog opened.
- The action `hover` runs the tool `hover` with the window as its target. Only `front` moves the pointer of the person, and it stays there, so that the next action can use what showed. The picture of a tooltip comes with the reply (`CombinedTurn.shown`), because the tooltip closes before the next view. Without this action, models lost 10 of 10 tries of a benchmark that needed a tooltip or a toolbar that shows only under the pointer.
- Models put `wait_ms` between the actions, so it is an action too. A `wait_for` there becomes a wait of 500 ms.
- One call takes up to 40 actions. With 12, a table of 60 cells cost a small model more calls than a task allows.
- The combined tools show all empty cells of a sheet as one line, `empty cells: all others up to G40` (`without_blanks`). With a line for each row, they used up the 8000 characters of a view, and the names of the other sheets were missing at its end.
- A cell outside of the window has no control. `computer` goes there through the Name Box first (`named_or_far`), as `app.setValue` of a script does. A list that fills a row up to its last column moves the sheet, and without this it stopped at the first cell of the next row in 10 of 10 tries of a benchmark.
- A name such as `B12` means the cell. The Name Box and the text inside it have the same name while that cell is chosen (`combined_named`).
- In a case, `text`, `view` and `pictures` of a combined reply can be used by `expect` and `save`, and the members of the note too. `"row TEXT"` gives the number of the row, not a token. Keep combined and single tools in separate cases: one connection of Cua Driver has only one of the two lists.

Claude Code hides the tools of a server until the agent searches for them. `CB_UPFRONT` in `tools/contract_build.blood` names the ones that it shows at once, together with the combined tools.

`./drive vm run './drive-vm-harness three-tools'` proves that the combined tools are enough for a whole task. More than one command in one run uses the shell form: `./drive vm run './drive-vm-harness three-tools 5 && ./drive-vm-harness limits'`.

## A tool that acts

`click` and `hover` stand on five shared parts. A new action tool uses the same ones, in this order:

```
let t = aim(a, d, c) catch { Refused { reply } => return reply }
defer { t.close() }
let way = way_of(a, t)
let w = d.watch(a, c, t.pid)
let sent = d.deliver(t, way, true) { send_it(t) } catch { Refused { reply } => return reply }
let done = Done { effect: .Unverifiable, route: .Events, foreground: way == .InFront, summary: "Did it to ${t.who()}", hint: "Read the window.", pid: t.pid, window: t.id, session: a.text("session") }
d.report(w, move done)
```

| Part | File | What it does |
| --- | --- | --- |
| `aim` | `base/aim.blood` | Turns `target`, `scope`, `pid`, `window_id`, `element_token`, `x`, `y`, `coordinate_space`, `capture_id` and `ui_tree_revision` into one checked place, or refuses. It sends nothing. It asks `Aim.unreachable` (`mac/reach.blood`) first: a window or an app that is gone, an app that hangs, a control behind a sheet and a locked screen each get their refusal there. The target is a control (`t.row`), a point of a window (`t.here()`, `t.inside()`) or a point of the desktop (`t.desktop`). `t.at` is always the point on the screen. |
| `way_of`, `modifiers_of` | `mac/deliver.blood` | Read `delivery_mode` and `modifier`. |
| `d.deliver` | `mac/deliver.blood` | The only way for input to leave Blood Drive. It lets one action run at a time, checks the target again after the wait, keeps input away from password and permission prompts, refuses a call that its agent cancelled, a `ui_tree_revision` that is old by now, and uses the `capture_id` up as its last step. So send everything of one action in one `deliver`. A second one gets `t.under_way()`, because the first one can have changed the tree. `Writer.push` and `Setting.send` do that by themselves. In the foreground it brings the window to the front, runs the action, and gives back the app, the window and the pointer. When a menu stays open, the action that closes the menu gives them back, or the end of the session. Only one window at a time comes forward: that action holds the queue `THE_FRONT`, and actions behind go on meanwhile. When the person goes to another app, `d.has_left()` is true, nothing more goes out and that app stays. The second value is true when the action goes to the point `t.at` and not to a control. |
| `d.watch`, `d.report` | `mac/after.blood` | Read `post_action_wait`, and add new windows, dialogs, menus, a closed window and a new front app to the reply. A change that comes later is in the reply to the next action of the same caller. For the desktop (pid 0) they watch the windows of all apps. A change that another agent made meanwhile is not called an effect of this action. |
| `Pictures`, `Reads` | `base/pictures.blood`, `base/reads.blood` | Hold the captures and the desktop pictures of each session, and the earlier trees for `since`. They keep sizes and text, not pixels, and each list has a limit. A token of an older read leads to the only control with the same role and name in the newest one (`Reads.heir`). |
- A target without a point, as for keys to a window, does not come from `aim`. Build it with `goal_window` and `Aim.asked_by` (`base/aim.blood`). A hand-made `Aim` that forgets the call or the revision goes out although the agent cancelled it or read an older tree.
- The person can go to another app at any moment, and the keyboard of the whole Mac follows them. So the look at the front app comes last, right before each key (`Writer.may_go`), and never before a wait. Keys for the desktop belong to the app that was in front when the call began. Only a click of the same call chooses another one.
- An action that clicks before its keys can still be refused after the click. Give such a refusal through `KeyAim.told` (`mac/keyaim.blood`): it says that the click went out, and its `delivery` keeps `foreground_fallback` of run_steps from a second click.
- Work that leaves a mess when it stops in the middle, such as an open cell or the open name of a file, drops its call (`call: Caller {}`) once it began. It then goes to its end or takes everything back, also when the agent cancels it.
- `comes_true(wait, step_ms) { … }` (`base/waiting.blood`) asks until something is so, with a last look at the end. `first_around(el, most) { … }` (`mac/tree.blood`) walks from a control to the parts around it.
- `click_at` in `mac/sky.blood` sends to a covered window. `d.click_pointer`, `d.lead_pointer` and `holding` in `mac/hand.blood` use the person's own pointer and keyboard, so call them only inside `d.deliver` with a way that is not `.Behind`.
- Move the pointer with `d.lead_pointer`, and call `d.leave_pointer` when a drag ends at another place. `deliver` gives the pointer back only from the place where the action left it. At any other place the person moved it, and it stays there.
- `d.click_pointer` returns false when the person left before the press. Answer with `left_refusal()` then. A loop that sends many events asks `d.saw_leave()` before each one.
- When `sent.note()` is not empty, add it to the hint: a menu keeps the window in front, the person went to another app, or macOS did not give the front back.
- `holding(flags) { … }` keeps modifier keys down and lets them go afterwards. Never send a key down without it. A button or a key on the person's own keyboard also needs `with_hand_guard` around it, as in `click_pointer`: a second program lets them go when the app is killed.
- After a change to `deliver.blood`, `visit.blood`, `person.blood`, `front.blood`, `foreground.blood` or a guard, run `./drive vm run './drive-vm-harness together'` and `./drive vm run './drive-vm-harness moves'` in the test machine.
- Work in an app behind the others that can start a drag and drop session runs inside `with_keyboard_kept` (`mac/keyhold.blood`), or the person loses letters. So does an action that can open a menu: `keep_from_menu` is the short form for one event, and the menu must open before its closure ends. After a change there, run the checks of `./drive vm run './drive-vm-harness moves'` that begin with `letters_`, and `person_goes_to_target`.
- **A control can show only while the pointer rests over it.** `Desk.onlooker` and `look_around` (`base/onlooker.blood`) compare the window before and meanwhile, and name what came. The pointer goes back, and the control with it. Only `stay` of `hover` leaves the pointer there. A benchmark showed the need: the model got its token, pressed the button that was gone from the screen, and the app counted that as wrong.
- Write a picture with `save_picture`. It checks the path and gives the refusal.
- Keys go through `key_aim`, `enter_room` and `Writer.push` (`mac/keyaim.blood`, `mac/keywork.blood`, `mac/typing.blood`). `enter_room` lets a covered window believe that it has the keyboard, and `push` looks before each part whether the keyboard is still in the same control.
- After a change to a file with `key` or `typing` in its name, run `./drive vm run './drive-vm-harness keyboard [NAME..]'`: two agents at once, a person who types, other layouts, a driver that is killed while it holds a key, an app that hangs, a password in Terminal, a save panel, apps that show another computer, names of files, dates of pages, and calls that the agent cancels at each stage.
- After a change to `sheetcell.blood`, run `./drive vm run './drive-vm-harness calc'`. It brings LibreOffice along in a disk in memory, 300 MB from the network, and leaves nothing behind.
- After a change to `sky.blood`, `keyaim.blood` or `drag_moves.blood`, run `./drive vm run './drive-vm-harness gtk'`. It brings GnuCash along in the same way, and tests menus and lists of GTK, which no test app has.
- After a change to `prompts.blood` or `deliver.blood`, run `./drive vm run './drive-vm-harness prompts'`. It opens a real password prompt and proves that nothing reaches it.
- After a change to `reach.blood`, `base/lock.blood`, `screen_lock.blood` or `active_context.blood`, run `./drive vm run './drive-vm-harness locked'`. It locks the screen, proves that no action goes out, that a wait of `screen_lock` ends with `locked`, and that `active_context` names no app behind the lock. Then it lets the machine restart. A case in JSON cannot do this: only a restart unlocks the test Mac.

## Inputs

An input that Blood Drive cannot honor is a refusal. Ignoring it would be a lie about success.

- `vet` checks each call before the tool sees it: required and unknown inputs, types, limits and fixed lists of the contract. The limits are those of a number (`minimum`, `maximum`), of a list (`minItems`, `maxItems`) and of a text (`minLength` and `maxLength` in characters, and `pattern`). So a tool needs no check of its own for an empty text where the contract says `minLength`. A text of spaces alone passes `vet`: a tool that trims its text still refuses that one itself. The code is `invalid_arguments`, except where Cua Driver 0.90 has an exact code for a text outside its limit in that input: `TextLimit.code` in `driver/base/vet.blood` is the one table of these (`capture_id_invalid`, `invalid_action_target`, `invalid_element_token` or `stale_element_token`, `menu_path_unavailable`). The `reason` of such a refusal is our word for the limit: `text_too_short`, `text_too_long` or `text_form`. A new input with a limit whose refusal has an exact code in Cua Driver gets a line in that table, a line in `limit_code` of `tests/vm/harness/run_cases.blood`, and a call with `"same": ["code"]` in a case where both drivers refuse every call, such as `click/wrong_text`: after a call that Cua Driver fails with `answer`, the judge compares nothing more.
- `./drive contract` looks for the quoted name of each input in the file of the tool, and in each shared function of `driver/base` and `driver/mac` that takes `a: Args` and that the tool calls with `a`. It does not see a name that the code puts together (`"${end}_x"`), or a method such as `a.expected()`. An input without one gets a refusal (`input_unsupported`) until the tool reads it. So read an input by its own name, and call the arguments `a`.
- A tool can take other forms than its schema has, as `computer` does with the short forms that models send (`combined_forms`). A function `<name>_args(a: Args) -> Args` in the file of the tool turns them into the real ones before the check.
- For an input where only one value works yet, start with `if a.only("scope", "window") is .Some(no) { return no }`.
- Take a window from `a.window()`. It gives 0 for a number that is no window id, where `to_u32()` would wrap around to a wrong window.

## Cases

One case is one file `tests/vm/<tool>/<case>.json`. The same calls go through Blood Drive and through Cua Driver, each with fresh test apps.

```json
{
 "title": "Click a covered window by position",
 "apps": [
  {"name": "Donor", "app": "donor", "at": [200, 150], "page": "canvas"},
  {"name": "Cover", "app": "cover", "at": [180, 130]}
 ],
 "calls": [
  {"tool": "get_window_state", "args": {"pid": "$Donor.pid", "window_id": "$Donor.window"}},
  {"tool": "click", "args": {"window_id": "$Donor.window", "x": "$Donor.canvas.x", "y": "$Donor.canvas.y+20"}, "expect": {"route": "synthetic_events"}}
 ],
 "log": [{"event": "down", "control": "canvas", "button": 0, "clicks": 1, "x": "$Donor.canvas.x"}]
}
```

**`apps`**: `app` is `donor`, `cover`, `chromium`, `webkit` or `electron`. `tests/apps/README.md` lists their pages and controls. `flags` is a list of more flags for the app. Exactly one app is in front: Cover, or the app with `"front": true`.

**Names**: `$Donor.pid`, `.window`, `.x`, `.y`, `.width` and `.height` belong to the window. `$Donor.<control>.x` and `.y` are the middle of a control inside the window, at its last known place; `.left`, `.top`, `.width` and `.height` work too, and `.screen_x` and `.screen_y` are its middle on the screen. Add or take away a number at the end: `$Donor.canvas.y+20`. `$apps` is the folder of the test apps and `$log` is their log file, for a call that starts one. `$folder` is a fresh empty folder, and `$link` is a link to `Donor.app`. `$file` is a fresh text file that holds `bag`; the member `file` of a case says what it must hold at the end. Colors, paths and texts can hold names.

**`calls`**:

| Member | Meaning |
| --- | --- |
| `save` | Name to path in the reply. `"row TEXT"` gives the token of the first numbered line with that text. |
| `expect` | Path to value. A path is `windows.[title=Donor].bounds.x` or `windows.0.pid`. A list means any of its items. `~` starts a regular expression. |
| `same` | Paths where both drivers must give the same value. `windows.sorted` compares a list whose order means nothing. |
| `picture` | `"x,y"` to `"#rrggbb"` in the returned picture. |
| `pause` | Seconds to wait after the call, as `0.5`. For what a person sees later, such as a cursor that leaves. A call with `screen`, `effects` or `looks` does not pause for Cua Driver, because nobody looks at its cursor. |
| `screen` | `"NAME X,Y"` to `"#rrggbb"`: what the person sees at a point, measured from the corner of the window of that app, after the call and its pause. `"not #rrggbb"` means that the color is absent. Only Blood Drive must pass it. Its own pictures leave its cursor out, so Cua Driver takes these. |
| `effects` | The effects that the cursor of Blood Drive must show, all of them and no other: `trail`, `glow`, `magnet`, `ripple` and `squish` for a click at a point of the canvas page that the cursor reaches from the lower right, and `heart` for any other call after a click. Pictures of a click start with the click, because the cursor is there before the click answers. They run on through `pause`, or 2 seconds. `[]` means that nothing moves. |
| `looks` | What `set_config` chose for the cursor of Blood Drive, all of it and no other: `heading` or `lean` for a click by position that the cursor reaches after a long way to the side, and `halo` and `float` for any other call after a click. Pictures run as for `effects`; a float needs a `pause` of 6. |
| `refused` | True when the tool must refuse. `"expect": {"code": …}` then finds the code of both drivers. Give one code, and add `"same": ["code"]` when both drivers send it. |
| `agent` | Any name. Each name is an agent with its own connection. |
| `together` | True when this call is still on its way while the next call, of another agent, starts. |
| `end` | The name of an app that ends at once before this call, as in a crash. |
| `grants` | Switches permissions of both drivers just before the call: `{"accessibility": false, "screen_recording": true}`. The runner puts them back after the case. |
| `modifiers` | Linux with X11 only. What the keyboard of the person has after this call, as bits of the X server: `{"waits": 4, "stays": 2}` is a ctrl that waits for the next key, as with sticky keys, and Caps Lock. At the end of the case both must be the same. |
| `within` | The longest time in milliseconds that the call may take. Use it where other agents wait for the call. |
| `until` | A log line, as in `log`. The next call waits until an app wrote it after this call began. |
| `linux` | What holds on Linux in place of the members beside it, as `{"expect": {…}}`. The case itself can have it too, and `{"not": "a place in the Dock"}` there names what only macOS has. The runner for Linux already turns the roles of macOS into those of Linux. A case that only Linux can have, as one with an app of Qt (`donor_qt`) or GTK 4 (`donor_gtk4`), lives in `tests/linux/cases/<tool>/`. |
| `windows` | The same as `linux`, for Windows. `"windows": "linux"` takes the members of `linux`. A case that only Windows can have lives in `tests/windows/cases/<tool>/`. |
| `wayland` | For the case itself: what takes the place of its members for native apps of Wayland. With `"any": true` it also holds for X11 apps on such a desktop. |
| `plain` | The same for native apps on a desktop that tells no places, such as labwc. It comes after `wayland`. With `"any": true` it counts for X11 apps there too, with `"bare": true` for X11 apps on Sway, which have no title bar in these tests, and with `"lone": true` for native apps on KDE and GNOME, where the only keyboard is that of the person. |
| `gnome` | The same for native apps on GNOME, and with `"any": true` also for X11 apps there. It comes after `plain`. With `"bar": false` Donor starts without its title bar, because GTK draws one of its own there. |
| `cosmic` | The same for X11 apps on COSMIC. It comes last. |
| `$Right` | Where the next agent display begins: the right edge of the screen on X11, and 5440 on Sway and KDE. |

**`log`** is the proof: what the test apps wrote down after the first call, in order. Each item names the members that matter; `null` means that the member is absent, so `"x": null` on a press proves the accessibility route. A point may lie one off.

- An effect that no item wants fails the case. Focus, pointer moves and raw `input` lines are free, and an item can still ask for them.
- `{"mixed": [[..], [..]]}` in `log` holds one row of wanted lines for each app that gets input at the same moment. Each app writes its lines when it has its turn, so only the order inside a row counts. The next item can come only when each row is through. Two such items after each other prove that all presses came before the first release. Within one app the order of the lines is certain, so use no `mixed` there.
- `"many": true` takes every line that fits until the next item fits. So two `many` items in a row do not mean "all of these, then all of those": put an item without `many` between them, or put both kinds of event into one, as `"event": ["open", "close", "action"]`. Typing is one `many` item for the changes, then one item with the final `value`.
- A check box or a radio button takes a click only on its box and its label, and the frame can be wider. Click at `.left+10`, not at the middle.

**`"ours": true`** marks a case for a tool or an input that only Blood Drive has. Such a case runs through Blood Drive alone, and its own checks decide.

**`"addon": "absent"`** removes the vision add-on before the calls, with its folder, as the person does. The app is the one of the case before, and the program of the add-on can still rest in it for half a minute: Blood Drive looks for the folder before each question (`Desk.eye_removed`), so that program answers nothing. **`"addon": "installed"`** installs it before the calls of Blood Drive, as the person does: `blood-drive vision install`, and `yes` to its question. A case that needs the add-on says `installed`. `./drive compare` makes the add-on first with `./drive vision`, and each Blood Drive of a case finds it through `BLOOD_DRIVE_VISION`.

**`clipboard`** fills the clipboard before the calls: `{"text": "…"}`, `{"file": "$files.note"}`, `{"image": "$files.picture"}`, and `types` for more marks such as `org.nspasteboard.ConcealedType`. After the calls, a program that knows neither driver reads the clipboard, and `log` can ask for what it found: `{"event": "holds", "text": "…", "file": "…", "image": {"width": 40, "height": 30, "color": "#d02020"}}`. `names` in `tests/vm/harness/world.blood` makes the files and the long text.

**`releases`** is the newest version that check_for_update finds, first for Blood Drive and then for Cua Driver: `["9.0.0", "0.99.0"]`. No test asks a real server.

**`moves`**: set it to true only when the task of the tool is to change the front app, the front window or the pointer. Otherwise the runner fails the case when one of them moved for a moment, or when an app behind the front app showed a menu.

## More than one thing at a time

The calls of a case come one after the other. `tests/vm/harness/together.blood` holds what needs more: several agents at once, a frozen app, the person at the mouse who goes to another app in the middle of an action, an agent that leaves a menu open, an app that comes forward during an action or long after its start, a second desktop, and the memory after hundreds of calls. Run it with `./drive vm run './drive-vm-harness together [NAME..]'`. A new check is one more function there.

**`back`**: set it to true for a case of the foreground. The front may change during the case, and the front app, the front window and the pointer must be the first ones again at the end.

**`returns`**: true for a case that removes a display, writes into a password field, or opens an alert or a panel inside a save panel. Another window or its menu may then be in front for half a second at most, because macOS itself puts it there: windows of the lost display, the menu of saved passwords, the group of a save panel, or on macOS 27 the alert. The front app and the pointer must still stay.

**`display`**: `[width, height, scale]` of a second display of the person, at the right of the first one. The window of an app with the flag `--follow X,Y` goes to that point of a display as soon as one comes.

`tests/vm/harness/moves.blood` holds what a drag, a scroll and `verify_state` need beyond a case: an app that ends or freezes, an agent that cancels, a person who types during a drag, a signal or a crash of Blood Drive in the middle of a drag, a click or a shortcut, the cursor on its way, the person who holds the button down, and two agents at once.

An action proves only its own work. Read the state before it inside `d.deliver`, right before the first event, and look once more before the turn ends. A change that shows only after the turn counts when `others_on` finds no other agent on that app since then, and only when it goes the right way. `HaulProof` and `ScrollTrail` do this.

## The guide and the descriptions

`driver/base/guide_text.blood` is what `get_guide` returns and what `blood-drive guide` prints, and the file of a tool in `contract/tools/` holds its description and those of its inputs, in our own words. When you add a code or change how a tool behaves, read the topic that names it. `tools/contract_guide.blood`, part of `./drive check`, fails when a text names a tool, an input or a code that does not exist or belongs to another tool, or shows a call that the contract refuses. So name the tool in the same line, and write a value as `name=value`. Add a mistake to `MISTAKES` there when one got through.

## The cursor of the agent

A tool that acts shows it with one call, right before `d.deliver` (`driver/base/cursor.blood`). It cannot fail the tool.

```
d.lead(t, .Click, RING_MS, 0.0)
```

`t` comes from `aim`. The acts are `.Click`, `.Drag`, `.Scroll`, `.Text` and `.Key`, and `.Idle` only moves the cursor. The last number is how many milliseconds the action itself needs before the app gets it, so the drop lands with the press. `d.lead` waits only when the cursor arrives within 250 ms. For a drag, call `d.cursor_go` with `Flight { held: .Some(ms), .. }`, and the drop stays pressed on the way.

- `Motion.take` in `cursor_reply.blood` reads the inputs of a motion, for `cursor_motion` of `start_session` and `motion` of `set_agent_cursor`. The registry finds the inputs that a shared function reads only when its parameter has the name `a`.
- `Motion.write`, `Cursor.write_badge` and `Cursor.write_visual` in the same file write the state of a cursor as the contract has it, for `set_agent_cursor` and `get_agent_cursor_state`.
- `a.marks()` names how the call reaches the app and what it aims at. `get_agent_cursor_state` returns these as `modifiers`, and with the setting `cursor.badges` at `verbose` the cursor shows a tile for each.
- A control without a place on the screen moves no cursor. One outside its window does.
- A cursor that is off or hid itself still belongs to its window. Read it with `d.cursor_follow(session)` and then `d.cursor_seen(session)`, which makes no cursor for a session that has none.
- `Desk.let_go` frees the cursor when its session ends.
- `cursor_looks.blood` has the numbers for `cursor.float`, `cursor.halo` and `cursor.rotate` as functions of the time, and `stage.blood` draws them. The drop turns and floats around its tip, so the hot spot stays exact. It stands still and upright from its arrival until the action is over.

`tests/vm/harness/cursor.blood` proves what the screen shows, with pictures in `dist/vm/cursor/`. Run it with `./drive vm run './drive-vm-harness cursor'` after a change to a file that draws, and look at the pictures. `./drive vm run './drive-vm-harness cursor costs'` measures the share of the processor and runs only when you name it.

A new guest proof suite lives under `tests/vm/harness/` and uses `common.blood` (refuses a real Mac, holds the client, `check`, `holds`, `finish` and `token`) and `run_checks` in `run_cases.blood`.

## When Cua Driver fails a case

First suspect the case. When Cua Driver really crashes, lies or takes the focus, add an entry to `contract/differences.json`: `case`, `fails` (the checks that it fails, from `cs_checks_list` in `tools/cases.blood`) and `why`. Blood Drive must still pass all of them.

A note must be true in each run: the judge fails a case when Cua Driver passed a listed check, or when that check never ran. Then take the check out of `fails` and its sentence out of `why`; `dist/vm/compare.json` holds what Cua Driver did. A fault of some runs names its checks in `some` and the day of a run that showed it in `seen` (`"some": ["log"], "seen": "2026-12-30"`), and its sentence starts with "In some runs". Run a case three times before you call its result steady.

Two checks need no line in a case. `members`: Blood Drive fills each member of `outputSchema` that Cua Driver fills. The check `schema` holds the reply of each driver against `outputSchema`, so a member that Blood Drive alone returns stays out of `required`, and a case with `"ours": true` expects it. `storm`: the tool gets impossible values for each input, and the app must keep running. Each text that the contract gives a limit (`minLength`, `maxLength`, `pattern`), at any depth, also gets a text outside that limit, and Blood Drive must answer with the name of the input and with the code of `limit_code` there.

Start `./drive compare` after your last change: it reads the code before it waits for a machine, so a result of a run that waited while you changed a file is `old` at once.

Each `places` line of a test app holds the controls that moved or came. A script of its own adds up all lines to know every control.

A control that comes later and whose name another control also holds needs a step that waits for it, with `wait_for` and the line that the app shows (`{"text": "appear late"}`). A search by name alone finds the other control at once. `nth` counts only the exact names when there is one.

A window of another test can stay in the machine and cover an app that is not in front. A case that reads the whole screen has its app in front.

`result.json` is written after a failure too, and `./drive progress` then says `FAIL`. It says `old` when the code, the contract or a case changed after the comparison. Commit only a result that passed.

Compare a case three times before you trust it: `--on blood-drive-1` and `--on blood-drive-2` pick the machine. The order of the drivers is random, so a case that depends on the order shows itself.

A session that a case ends with `end_session` stays ended as long as the app runs, also for the next case, and the order of the tools can change. So give it a name that no other case has, or call `start_session` first. A case that changes a setting ends with the call that puts it back. When a case stops early, the runner still sends the `set_config` calls that are left.

When a tool has a time limit as an input, give a long one in a case that compares whole trees. With the default of one second, a busy Mac cuts a tree short and the case fails without a fault in either driver.
