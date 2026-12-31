# Blood Drive: specification

Agreed on 2026-12-24. [GLOSSARY.md](../GLOSSARY.md) defines the terms. The [decision records](adr/) give the reasons.

## What it is

Blood Drive is a tool that people install so that an AI agent can see and use the native apps on their computer. The agent works in the background: the person keeps their pointer, their front window and their keyboard. The driver is written only in Blood.

## The end

Blood Drive is done when all of this is true. Nothing here waits for a later release.

1. Every tool below works on macOS, then on Linux, then on Windows. That order is the order of work, not a list of things that can drop off.
2. For each tool, the same task gives an equal or better result than Cua Driver, in the same test app. `./drive progress` counts only tools that passed this.
3. The vision add-on, our own, finds text and icons in a screenshot.
4. A person installs it with one command, grants the permissions once, and an update keeps them.
5. The README has the scene and the demo.

macOS means Apple silicon with macOS 15 or newer, because Blood needs both.

Linux starts with X11 because Wayland does not let one app send raw input to another app's hidden window. Wayland comes right after it. On Linux the vision add-on runs its model in pure Blood.

## Tools

The contract in `contract/tools/` is ours: the combined tools `apps` and `computer`, and 40 single tools for each system, in the groups below. Three of the 40 are tools of Blood Drive alone: `run_script`, `verify_state` and `get_guide`. Where Cua Driver 0.90 has a tool of the 40, Blood Drive accepts the name and the inputs that Cua Driver uses. Agents also use the single tools of the full list, so they count.

- **Apps and windows:** `list_apps`, `list_windows`, `active_context`, `launch_app`, `kill_app`, `bring_to_front`, `set_window_frame`, `invoke_menu`
- **See:** `get_window_state`, `get_desktop_state`, `verify_state`, `parse_visual_regions`, `screen_lock`
- **Act:** `click`, `hover`, `type_text`, `press_key`, `set_value`, `drag`, `scroll`, `run_steps`
- **Scripts:** `run_script`, which runs on [Psychoscript](https://github.com/anomalyco/psychoscript)
- **Clipboard:** `clipboard_read`, `clipboard_write`
- **Cursor:** `set_agent_cursor`, `get_agent_cursor_state`
- **Sessions:** `start_session`, `get_session`, `list_sessions`, `end_session`
- **Recording:** `start_recording`, `stop_recording`, `get_recording_state`
- **Display:** `agent_display`
- **Setup:** `get_config`, `set_config`, `check_permissions`, `health_report`, `check_for_update`, `get_guide`

Two more tools belong to one system each. `parallel_mouse_drag` exists only on Linux, and it works in windows of X11 there. `debug_window_info` exists only on Windows, where it tells what a program and its windows are made of.

Blood Drive also keeps three abilities that Cua Driver 0.90 does not have. `fast_path` of `set_config` checks the target before each action. `motion` and `theme` of `set_agent_cursor`, `cursor_motion` and `cursor_theme` of `start_session` and the `cursor.*` settings of `set_config` change how the agent cursor looks and moves. A step of `run_steps` waits with `wait_for` and `expect`, and a `verify_state` step checks a state between two actions.

Three jobs are commands of `blood-drive`. `blood-drive guide` prints the guide for agents, and the tool `get_guide` returns the same texts. `blood-drive vision` shows the vision add-on, and `blood-drive vision install` installs it after the person answers `yes`. No tool installs it. `blood-drive recording` starts and ends a recording for the person.

**No browser tools:** Blood Drive has no `browser_prepare`, `get_browser_state` and `browser_cdp`, and no combined tool `browser`. The guide sends agents to [Browse](https://github.com/anomalyco/browse) for web pages. `computer` works in a browser window either way.

## Safety

The rules match the standard mode of Cua Driver:

- Seeing, clicking and typing in any app work without a prompt.
- Blood Drive refuses input to password and privacy prompts of macOS.
- It does not close an app that it did not open.
- A strict mode limits an agent to a list of approved apps and tools. The README tells the person how to write the list. A list that Blood Drive cannot read allows nothing.
- An agent cannot change the mode. Only the person who starts Blood Drive can.

An action reports `confirmed` only when Blood Drive read the change back. If it cannot know, it says so.

Blood Drive does not track usage. It checks for updates only when someone asks.

## Permissions and signing

macOS gives Accessibility and Screen Recording access to one signed app. So a signed app holds the permissions and does the work, and the small command that an agent starts talks to that app.

Development uses a certificate made on the Mac. The public version needs a paid Apple Developer account.

## Proof

- Tests that click or type run in a macOS virtual machine, never on the desktop that a person uses.
- Each action must change a test app, and the app itself must report the change. The driver's own answer is not proof.
- Each background test also checks that the front window and the pointer did not move.
- Blood Drive and Cua Driver do the same tasks in the same test apps. We publish success, speed, memory and file size, including each test that Cua Driver wins.
- The final speed numbers come from a real Mac that does nothing else at that time.

## Look

It is blood donation night at the WeShipWork Workshop, in a world of pixel art. A donation van is parked outside. A tube runs from a blood bag into an old computer. As the blood flows, a red cursor wakes up and starts to work alone.

- Baku renders the 3D scene.
- The agent's cursor is a drop of blood.
- The README has an animated scene, a demo, measured numbers, and a still image for people who turn motion off.

## Repository

The repository is `WeShipWork/blood-drive` with an MIT license.

## First proof

**Passed on 2026-12-24.** [docs/agents/macos.md](agents/macos.md) holds what it taught, and the cases in `tests/vm/` replaced it.

Before the real build starts, one small Blood program had to do these things in the virtual machine:

1. Read the controls of a window.
2. Take a screenshot of that window while another window covers it.
3. Click a button in that window, both through accessibility and through a pixel position, while another app stays in front.
4. Do the same with a Chromium-based app, which refuses simple background clicks.
