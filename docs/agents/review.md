# Review Blood Drive

For a reviewer who may be new to Blood. Each point below is a fault that this project had, so look for its next copy first.

## Before you judge

- **Read the `blood` skill** (`.agents/skills/blood/SKILL.md` and its `references/traps.md`), then [blood.md](blood.md). Blood 0.0.28 is new: look a rule up before you report code as wrong. `blood guide TOPIC` and `blood show --docs SYM` answer most questions; run them inside `driver/`.
- **A refusal can be the design.** `contract/differences.json` lists where Blood Drive differs from Cua Driver on purpose, each with its test. `docs/adr/` holds the decisions.
- **`driver/script/psychoscript` and `driver/script/regex` are changed copies.** Review only what `driver/script/psychoscript/ORIGIN.md` lists as changed, and how `driver/script/engine.blood` uses them.
- Prove a finding with a line of code and the input that leads there. A unit test in a scratch copy is good proof. Clicks and keys run only in the test machine.

## One app serves all agents

A fault that ends the app takes the connection from every agent on the Mac. macOS writes no crash report for a Blood trap, so it hides.

- **Arithmetic on a number from outside**: `u64` below zero, a sum or product that overflows, an index, a division. `timeout_ms: -1` ended the app once. Follow each number from the agent, from macOS and from a file to its first calculation.
- **`to_u32()` wraps** and `parse_f64` reads `nan` and `inf`. Then a wrong value travels on without an error.
- **A framework that is not safe on two threads**, called from the thread of an agent. Two clipboard reads at once ended the app.
- **Memory that stays**: an autorelease pool that is missing in a loop, a list in `State` that only grows, a script that outgrows its limit.
- **A lock that one agent holds for all**: a macOS call inside `d.with`, or a wait inside `d.act`. One frozen app then stops every agent.

## The reply tells the truth

An agent acts on each word of a reply, so a false one does harm.

- **`confirmed` without a value that the driver read back.** An app that died during an action once counted as a success.
- **An input that is accepted and ignored.** `click` once took `button: right` and pressed the left one.
- **A reason or a next step that does not fit this case**: a hint names a tool, an input or a wait that cannot help here.
- **An old picture, tree or token** that a later call uses as if it were new, or that another agent can use.

## The person comes first

- **Input that leaves by another way than `Desk.deliver`**, or a check that ran before the wait and not again after it.
- **The front app, the front window, the pointer or the Space** changed and did not come back: look at every early return and at an app that dies in between.
- **Something of the person that was given back over a newer choice**: a pointer that the person moved during the action, or an app that the person chose while the action waited for a queue, a guard or a menu.
- **Keys or text that can reach a password field or a permission prompt.**
- **A button or key that stays down** when the program ends between press and release.

## Limits, sessions and secrets

- **A tool that runs tools** must go through `call`, so that the limits, the session and the recording see each inner step.
- **A limit that fails open**: a mistyped option, a path with a link, a name that looks like an allowed one, two JSON members with one name.
- **Text that an agent typed, or a secret, in a file or a reply**: recordings, errors, logs, names of windows and folders.
- **Text of a page that reads like Blood Drive's own words**: a line break and a row of the tree in a name, a value or a title.
- **Two agents without a session name**, two agents that start the same app, an agent that leaves in the middle.

## The tests tell the truth

- **A case that nobody runs.** The runner on Linux once left out every case of `computer`, `apps` and `recording`, and its last line still said that all passed. A runner names each case that it leaves out, with the reason.
- **A test app that ended by itself.** The next window comes to the front then, and that looks as if the driver took the front. Look first whether each test app still runs.
- **Something of the system in the picture.** Notes of macOS covered the place that a test looked at, and the cursor of the agent seemed to be gone.
- **A question for the system in shared code** (`std.os.target()` in `driver/base`) that names the wrong ones. The work for Windows once changed "not Windows" into "macOS alone", and Linux lost the keys to a locked screen. All cases passed, and only `prompts` failed. So after a change in `driver/base`, run the proofs beside the cases on each system, not the cases alone.
- **A note about Cua Driver that stopped being true.** Notes of `contract/differences.json` from Cua Driver 0.85 stayed stale after 0.90 mended the fault, because the judge let a listed check pass, and counted a check that never ran as passed. Hold each sentence of a `why` against `dist/vm/compare.json`, and ask of each `some` whether a run still shows the fault.
- **A moment that a test calculates from the start of one recording.** A test with two recordings gave the pointer a place 50 ms after the start of the first one. In a full check the second recording can start later than that: it then takes no place of the pointer (`follow_pointer`), and the test fails now and then. Calculate such a moment from the latest start.
- **A member of a case that a join dropped or brought back.** A call of a case is one long line, so a conflict in it keeps one side as a whole. After a join `drag/path_electron` had lost its member `linux`, and `computer/same_view` had one again that the driver had outgrown: two failures on each desktop with X11 apps (`./drive linux cases --wm xfwm4 --ours`, on 2026-12-31). Compare each such line with both sides, member by member.
- **A case that asks the internet.** `check_for_update/current` passed for Cua Driver on Linux and on Windows until the day of its next release, because only the test on macOS wrote the answer that Cua Driver keeps. A case gets each answer of a server from the test machine (`world.keep_answer`, `BLOOD_DRIVE_RELEASES`).
- **A new input that only refusals test.** The move to Cua Driver 0.90 gave `capture_id` to hover, press_key, scroll and type_text, and each case for it sent a wrong one. On Linux and Windows a key or a text at a point of a picture was refused after its own click, because the click had used the picture up, and no case saw it. `./drive progress` names such an input ("no case for"). It said only "old" or "FAIL" in that place while the result file was old or held a failure, and so `capture_id` of drag came to light one run later than the others. Now it names the input beside each of these words. So give each new input a case with a call that must be accepted, and read `./drive progress` before the comparison.

## Report

For each finding: the severity (`breaks`, `wrong` or `weak`), the file and line, the input or the order of events, what happens, what should happen, and how you know. Say what you did not look at. A finding that you could not prove says so.
