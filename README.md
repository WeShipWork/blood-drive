<p align="center">
  <picture>
    <source media="(prefers-reduced-motion: reduce)" srcset="https://assets.weship.work/blood-drive/readme/hero-still-0098a69b.jpg">
    <img src="https://assets.weship.work/blood-drive/readme/hero-06f022fd.webp" width="100%" alt="A pixel-art workshop on blood donation night. A van with the sign BLOOD DRIVE is parked outside. Blood runs from a bag through a tube into an old computer that sleeps. The computer wakes up. A drop of blood falls onto its screen, turns into a pointer, types HELLO, sets two ticks and presses SEND in a window at the back. The white pointer in the front window never moves.">
  </picture>
</p>

<h1 align="center">Blood Drive</h1>

<p align="center">
  <b>Your agent needs a computer. You are using it.</b><br>
  Blood Drive lets an AI agent see and use the apps on your computer in the background, while you keep working.
</p>

<p align="center">
  <a href="#get-it">Install</a> ·
  <a href="https://github.com/WeShipWork/blood-drive/releases">Releases</a> ·
  <a href="https://blood-drive.weship.work">Docs</a> ·
  <a href="#what-works-today">Today</a> ·
  <a href="#what-an-agent-does">What an agent does</a> ·
  <a href="#what-it-does-not-do">Safety</a> ·
  <a href="#beside-cua-driver">Compare</a>
</p>

```sh
# macOS (Apple silicon, macOS 15+) & Linux (x86_64 / arm64)
curl -fsSL https://github.com/WeShipWork/blood-drive/releases/latest/download/install.sh | sh
```

```powershell
# Windows (10 2004+ x64, Windows 11 arm64)
powershell -c "irm https://github.com/WeShipWork/blood-drive/releases/latest/download/install.ps1 | iex"
```

<p align="center"><sub><a href="https://github.com/WeShipWork/blood-drive/releases">All releases &amp; archives</a> · <a href="driver/app/install.sh">install.sh</a> · <a href="driver/app/install-linux.sh">install-linux.sh</a> · <a href="driver/app/install.ps1">install.ps1</a> · <a href="#build-from-source">Build from source</a></sub></p>

<p>
<picture>
  <source media="(prefers-reduced-motion: reduce)" srcset="https://assets.weship.work/blood-drive/readme/film-still-f3ba741d.jpg">
  <img src="https://assets.weship.work/blood-drive/readme/film-8afba26a.webp" width="100%" alt="A recording of a Mac. In the front window, a person types a letter without a pause. Behind it, a red drop of blood presses the buttons of Calculator: 246.8 times 1.2, plus 42.30, divided by 6. Calculator shows 56.41. The letter stays in front, and the pointer of the person does not move.">
</picture>
</p>

<p align="center"><sub>A real recording at its real speed. An agent splits a dinner bill in Calculator, and the letter in front keeps the keyboard. A script plays the person: it types through Cua Driver, which also recorded the screen.</sub></p>

You keep three things while the agent works: **your pointer, your front window and your keyboard.** The agent gets its own cursor, and it is a drop of blood.

<img src="art/readme/tube.svg" width="100%" alt="">

## What works today

<!-- working tools: the files in driver/tools. `./drive check` compares them. `./drive progress` counts the ones that pass beside Cua Driver -->

On macOS, an agent can do this in a window that another app covers:

| | |
| --- | --- |
| **See** | A picture of the window and its controls with numbers, also while the window is covered |
| **Act** | Click, type, press keys, scroll, drag, and use the menu bar |
| **Fill in** | Fields, switches, sliders, lists and dates, and read each new value back |
| **Wait** | Until the window shows what the agent expects |
| **Do more at once** | Up to 64 steps in one call, or a small Psychoscript (JavaScript syntax) program that decides what comes next |
| **Stay out of the way** | Work on a virtual display that you do not see |
| **Record** | Its own steps, with pictures and a video. Typed passwords stay out of the files |

An agent sees two combined tools by default, `apps` and `computer`, and they run the single tools below them.

<details>
<summary><b>All single tools</b></summary>

<br>

These single tools work: `active_context`, `agent_display`, `bring_to_front`, `check_for_update`, `check_permissions`, `click`, `clipboard_read`, `clipboard_write`, `debug_window_info`, `drag`, `end_session`, `get_agent_cursor_state`, `get_config`, `get_desktop_state`, `get_guide`, `get_recording_state`, `get_session`, `get_window_state`, `health_report`, `hover`, `invoke_menu`, `kill_app`, `launch_app`, `list_apps`, `list_sessions`, `list_windows`, `parallel_mouse_drag`, `parse_visual_regions`, `press_key`, `run_script`, `run_steps`, `screen_lock`, `scroll`, `set_agent_cursor`, `set_config`, `set_value`, `set_window_frame`, `start_recording`, `start_session`, `stop_recording`, `type_text` and `verify_state`. An agent sees all of them with `mcp --full`. `parallel_mouse_drag` exists only on Linux, and `debug_window_info` only on Windows.

Scripts run on [Psychoscript](https://github.com/anomalyco/psychoscript).

</details>

**For web pages,** Blood Drive sends agents to [Browse](https://github.com/anomalyco/browse). `computer` works in a browser window too.

**For apps that describe nothing,** such as games and remote desktops, an optional vision add-on finds text and icons in a screenshot. It is our own. There is no download of it yet: `./drive vision` makes it from the source and an icon model that is not in this repository.

On Linux all single tools work under X11, and under Wayland on Sway, labwc, KDE, GNOME and COSMIC as far as the desktop lets a program go. On Windows all single tools work except `agent_display`, because Windows makes a second display only through a signed driver. The [specification](docs/spec.md) says when all of it is finished.

## What an agent does

<p>
<picture>
  <source media="(max-width: 600px)" srcset="art/readme/demo-small.svg">
  <img src="art/readme/demo.svg" width="100%" alt="On the left, an agent asks for the controls of a window and gets three rows: a text field, a tick box and a button. It sends three actions in one call, and each one comes back as confirmed. On the right, a drop of blood does this work in a window at the back. In the front window, the person writes on, and their pointer does not move.">
</picture>
</p>

<p align="center"><sub>A drawing of one turn. The real replies are longer.</sub></p>

A normal turn has two steps.

**1. Choose an app.** `apps` starts it, selects it, and returns a screenshot, the numbered controls of its window and the number of this view:

```json
{"launch": "TextEdit"}
```

**2. Act.** The agent names the view, then sends `computer` the actions that it is sure about:

```json
{
  "view": 1,
  "actions": [
    {"set": {"row": 4, "value": "Ada"}},
    {"click": {"name": "Save"}},
    {"expect": "Saved"}
  ]
}
```

The reply says what became of each action. Then it shows the new view, and when little changed, only the change. An empty call to `computer` looks again.

A view works for one call only, so an agent never acts on an old picture. Before a click at a point, Blood Drive compares that place with the picture that the agent saw, and it sends nothing when the place looks different. When a window opens or an action fails, the rest of the list does not run.

### “Confirmed” means that Blood Drive looked

A click that was sent can still miss. So Blood Drive says `confirmed` only when it read the change back from the app. When it cannot know, it says `unverifiable` and tells the agent what to do next.

<table>
<tr>
<td width="90"><img src="art/readme/mono.svg" width="68" alt="Mono, the inspector, in a white coat"></td>
<td><b>Mono, our inspector, on the night shift:</b> “It says that it clicked. I ask what the button says.”</td>
</tr>
</table>

## Get it

Download prebuilt archives from [GitHub Releases](https://github.com/WeShipWork/blood-drive/releases) or install with one command.

You need a Mac with Apple silicon and macOS 15 or newer, a computer with Linux on X11 or Wayland, or a computer with Windows 10 version 2004 or newer (Windows 11 on arm64).

**macOS and Linux:**

```sh
curl -fsSL https://github.com/WeShipWork/blood-drive/releases/latest/download/install.sh | sh
```

<!-- from help_with_permissions in driver/mac/mac_app.blood and driver/app/install.sh -->
On macOS, this puts `Blood Drive.app` into `/Applications` without `sudo`, links `blood-drive` into `~/.local/bin`, and offers to connect your MCP clients ([read install.sh](driver/app/install.sh)). **Run `blood-drive permissions` first** — macOS does not list Blood Drive in System Settings until it asks for **Accessibility** and **Screen & System Audio Recording** (or you manually click `+` and pick `/Applications/Blood Drive.app`):

```sh
~/.local/bin/blood-drive permissions
```

Current macOS releases are ad-hoc signed, so macOS asks for both permissions again after an update until a Developer ID signature is in place.

On Linux, the same command puts one binary into `~/.local/bin`, starts it at each login, and reports what works ([read install-linux.sh](driver/app/install-linux.sh)). Apps that were already open may need a restart so Chromium and Qt enable accessibility. On KDE, GNOME and COSMIC under Wayland, run `~/.local/bin/blood-drive permissions grant` once in a desktop terminal (on GNOME, log out and in once; on COSMIC, choose "Always allow").

**Windows (PowerShell, non-administrator terminal):**

```powershell
powershell -c "irm https://github.com/WeShipWork/blood-drive/releases/latest/download/install.ps1 | iex"
```

This puts `blood-drive.exe` into `%LOCALAPPDATA%\Programs\blood-drive` without administrator rights, adds it to your `Path`, starts it at login, and reports what works ([read install.ps1](driver/app/install.ps1)). Windows builds are currently unsigned, so Windows 11 refuses them where Smart App Control is on. Do not run the terminal as administrator.

- **Update:** run the install command again. `blood-drive call check_for_update` checks for a newer release.
- **Remove on macOS and Linux:** `curl -fsSL https://github.com/WeShipWork/blood-drive/releases/latest/download/install.sh | sh -s -- --uninstall`
- **Remove on Windows:** `powershell -c "& ([scriptblock]::Create((irm https://github.com/WeShipWork/blood-drive/releases/latest/download/install.ps1))) -Uninstall"`

### Build from source

You need a Mac with Apple silicon, macOS 15 or newer, the command line tools of Xcode, and [Blood](https://github.com/anomalyco/blood) 0.0.30.

<!-- version from `blood --version`; the command from ./drive help -->

```sh
git clone https://github.com/WeShipWork/blood-drive
cd blood-drive
./drive app
```

This makes `dist/Blood Drive.app`. Put it into the folder Applications. Then let it ask for its two permissions: **Accessibility**, to read and use controls, and **Screen & System Audio Recording**, to take pictures of windows.

```sh
"/Applications/Blood Drive.app/Contents/MacOS/blood-drive" permissions
```

macOS opens a dialog for each one, and you switch Blood Drive on in System Settings. Your own build has no fixed signature, so macOS wants both again after each new build.

See if it works:

```sh
"/Applications/Blood Drive.app/Contents/MacOS/blood-drive" call list_windows
```

The command starts the app in the background, so you do not have to. The app has no window and no icon in the Dock. It holds the permissions, and your terminal and your agent do not get them.

<details>
<summary><b>On Linux</b></summary>

<!-- docs/linux.md says what works where; driver/linux/letting.blood holds the words of "permissions grant" -->

You need [Blood](https://github.com/anomalyco/blood) 0.0.30 and git. This makes one file without any library beside it:

```sh
git clone https://github.com/WeShipWork/blood-drive
cd blood-drive/driver
blood pkg fetch
blood build -o ~/.local/bin/blood-drive
~/.local/bin/blood-drive call list_windows
```

X11, Sway and labwc ask you for no permission. **KDE and GNOME under Wayland** give places, pictures and the pointer only to a program that you let in, and **COSMIC** asks only for the pointer. Run this once in a terminal of that desktop:

```sh
~/.local/bin/blood-drive permissions grant
```

On COSMIC a question comes up. Choose "Always allow", and it does not come again.

On GNOME this adds a small extension to the shell, which answers only Blood Drive. It works with GNOME 46 to 51. Log out and in again once, because GNOME looks for new extensions at its start. An update of Blood Drive needs no new login. `permissions revoke` takes it back.

An agent can have a display of its own on GNOME when `gjs` and the PipeWire plugin of GStreamer are there (`gstreamer1.0-pipewire` on Debian and Ubuntu). GNOME shows its sign for a shared screen for that time.

How much stays in the background depends on the desktop:

| Desktop | Your pointer and your keyboard |
| --- | --- |
| X11, and X11 apps under Wayland | Stay yours. The agent has its own |
| Wayland apps on Sway | Stay yours. The agent has its own, for the windows that you can see |
| Wayland apps on KDE, GNOME and COSMIC | Stay yours while the agent uses the controls of an app. A click at a point and keys need yours for a moment, and the agent has to say so |
| Wayland apps on labwc | Stay yours. The agent uses the controls of an app, and a click at a point is refused |

In the rest of this page, use `~/.local/bin/blood-drive` where the path of the Mac app stands.

</details>

<details>
<summary><b>On Windows</b></summary>

<!-- docs/windows.md says what works where; `./drive windows build` makes the program -->

You need a program that a Linux computer makes, because Blood links for Windows there. That computer needs an x86-64 processor and Docker, and your own computer needs SSH to it, `mise` and git:

```sh
git clone https://github.com/WeShipWork/blood-drive
cd blood-drive
mise install
DRIVE_WINDOWS_HOST=COMPUTER ./drive windows build
```

This makes `dist/windows/blood-drive.exe`. Copy it to Windows 10 version 2004 or newer (Windows 11 on ARM64), and run it in a terminal without rights of an administrator:

```powershell
.\blood-drive.exe call list_windows
```

Windows asks you for no permission. How much stays in the background depends on how an app was built:

| App | Your pointer and your keyboard |
| --- | --- |
| Classic apps, Windows Forms, Chromium, Edge and Electron | Stay yours |
| WPF, WinUI, GTK, Tk and apps of the Store | Stay yours while the agent uses the controls of an app (or a plain left click over an actionable control). Other clicks at a point, drags and keys need yours for a moment, and the agent has to say so |
| An app that runs as administrator, the lock screen, and each question for a password or for rights | Nothing reaches them |

</details>

### Connect your agent

<!-- from HELP in driver/main.blood and ConnectOptions.read in driver/connect.blood -->

Blood Drive speaks MCP over standard input and output. The fastest way is the interactive setup command (also offered at the end of the installer):

```sh
blood-drive connect
```

It detects installed clients and wires up whichever ones you pick (`antigravity`, `claude-code`, `codex`, `cursor`, `vs-code`, `claude-desktop`, `opencode`, or `all`). Pass `--print` to show the command or JSON without modifying any file.

Or configure a client manually (macOS path shown; in JSON config files do not use `~` or `%LOCALAPPDATA%` — write the full absolute path such as `/home/ada/.local/bin/blood-drive` on Linux or `C:\\Users\\ada\\AppData\\Local\\Programs\\blood-drive\\blood-drive.exe` on Windows with your username in place of `ada`, or run `blood-drive connect --print` for your exact path; see the [full client guide](https://blood-drive.weship.work/docs/start/connect/)):

<!-- from connect_cli_display and connect_config_path in driver/connect.blood -->

| Client | Command or config file |
| --- | --- |
| **Antigravity** | `agy mcp add blood-drive -- '/Applications/Blood Drive.app/Contents/MacOS/blood-drive' mcp` |
| **Claude Code** | `claude mcp add --scope user blood-drive -- '/Applications/Blood Drive.app/Contents/MacOS/blood-drive' mcp` |
| **Codex** | `codex mcp add blood-drive -- '/Applications/Blood Drive.app/Contents/MacOS/blood-drive' mcp` |
| **OpenCode** | `opencode mcp add --global blood-drive -- '/Applications/Blood Drive.app/Contents/MacOS/blood-drive' mcp` |
| **Cursor** | `~/.cursor/mcp.json` (`mcpServers.blood-drive`, JSON below) |
| **Claude Desktop** | `claude_desktop_config.json` (`mcpServers.blood-drive`, JSON below) |
| **VS Code** | `.vscode/mcp.json` or user `mcp.json` (`servers.blood-drive` with `"type": "stdio"`) |

```json
{
  "mcpServers": {
    "blood-drive": {
      "command": "/Applications/Blood Drive.app/Contents/MacOS/blood-drive",
      "args": ["mcp"]
    }
  }
}
```

The agent then sees the two combined tools, which cost it little space. With `["mcp", "--full"]` (or `blood-drive connect --full`) it sees every single tool instead.

<details>
<summary><b>Every command</b></summary>

<!-- from HELP in driver/main.blood -->

| Command | What it does |
| --- | --- |
| `blood-drive mcp` | Connects an agent with the two combined tools |
| `blood-drive mcp --full` | Connects an agent and lists every single tool instead |
| `blood-drive mcp --limits FILE` | Connects an agent that may use only the [apps and tools in the file](#limit-an-agent) |
| `blood-drive call TOOL [JSON]` | Runs one tool and prints its result. Commands that belong together need the same name: `'{"session": "work"}'`. With `-` in the place of JSON, it reads the JSON from standard input, so that a password in it shows neither in the list of processes nor in the history of the shell |
| `blood-drive guide [TOPIC]` | Prints the guide for agents: the list of its topics, or one topic. It needs no running app |
| `blood-drive vision` | Shows what the vision add-on is, where it comes from and whether it is installed. It changes nothing |
| `blood-drive vision install` | Shows the same and asks you. It installs the add-on after the answer `yes` |
| `blood-drive recording start FOLDER [--video]` | Starts a recording of the steps of all agents in the folder. With `--video` it also films the main display |
| `blood-drive recording stop` | Ends that recording |
| `blood-drive recording` | Prints whether a recording runs, and where |
| `blood-drive connect [CLIENT]` | Connects Blood Drive to Antigravity, Claude Code, Codex, Cursor, VS Code, Claude Desktop, or OpenCode; asks interactively when no client is named |
| `blood-drive permissions` | Prompts macOS for the two permissions (adding Blood Drive to System Settings), waits until you switch them on, and takes a test picture. On Linux, `permissions grant` lets it in on KDE, GNOME and COSMIC, and `permissions revoke` takes that back |
| `blood-drive serve` | Runs the app in this terminal, with the permissions of the terminal |
| `blood-drive stop` | Stops the app and the work of all agents. The next command starts it again |
| `blood-drive version` | Prints the version |

</details>

<img src="art/readme/tube.svg" width="100%" alt="">

## What it does not do

<!-- each rule has its test: tests/vm/harness/prompts.blood, tests/vm/kill_app, tests/vm/harness/limits.blood -->

- **It does not type in your password prompts.** Blood Drive refuses input to the password and privacy prompts of macOS, and to those of polkit, GnuPG, SSH and the key ring on Linux.
- **It does not close your apps.** It ends an app only when the same session started it.
- **It does not change its own rules.** You can [limit an agent](#limit-an-agent) to a list of apps and tools, and no tool can write to that list.
- **It does not track you.** There is no usage tracking, and it checks for updates only when someone asks.

In the normal mode, an agent sees and uses any app without a question to you. If you want less than that, limit the agent.

An agent reads what is on your screen, and a web page or a message can contain text that tries to give it orders. Close what it must not see.

### Limit an agent

Write a file with the apps and the tools that the agent may use:

```json
{
  "version": 1,
  "apps": ["com.apple.TextEdit", "/System/Applications/Notes.app"],
  "tools": ["list_windows", "get_window_state", "click"],
  "write": ["/Users/Shared"]
}
```

Then start the agent with `"args": ["mcp", "--limits", "/path/to/the/file.json"]`, and with `"--full"` too when it wants the single tools. The limits hold for each action of a combined tool.

- **An app** is a bundle id or a full path. A name is not enough, because two apps can have the same name. A path is the strictest choice, because another app can use the same bundle id.
- **Leave out `apps` or `tools`** when you want no limit on it. With a list of apps, some tools are closed unless `tools` names them: those that see the whole screen, record it, make a virtual display (`agent_display`), or use the clipboard, and `set_config`, whose settings hold for every agent. An approved app then starts without start arguments, because an argument can make an app run another program. `computer` in `tools` allows all that it does; single tools such as `click` allow it only that.
- **`write`** names the folders where the agent may save pictures and recordings. Without it, the agent saves none. No agent, with a list or without one, can put a picture in the place of a file that is no picture.
- **For every agent on this computer,** save the file in one of the places below. It holds from the moment when you save it. To allow more later, or to take the list away, change the file and run `blood-drive stop`.
- **A file with a mistake** allows nothing, also when it names an app or a folder that is not there. With `--limits`, the agent then does not start, and the command says why. A bundle id that no app has gives a warning only.

| System | For your account | For all accounts |
| --- | --- | --- |
| macOS | `~/Library/Application Support/Blood Drive/limits.json` | `/Library/Application Support/Blood Drive/limits.json` |
| Linux | `~/.config/blood-drive/limits.json` | `/etc/blood-drive/limits.json` |
| Windows | `%LOCALAPPDATA%\Blood Drive\limits.json` | `C:\ProgramData\Blood Drive\limits.json` |

Only an administrator can change the file for all accounts on macOS and Linux. On Windows, it counts when an administrator or you wrote it, and while another account can change it, no agent may do anything.

An agent that can also run commands in your terminal can start another program or change a file of yours. The same is true for an agent that may use an app which edits files, such as TextEdit. These limits hold for what it does through Blood Drive itself.

## How we test it

An agent that says “done” is not proof, and neither is a driver. So the test app writes down each click and key that reaches it, and the test reads that log. Each background test also checks that the front app, the front window and the pointer stayed where they were.

Tests that click or type run in a virtual machine or a container, not on a person's desktop. Each case runs through Blood Drive and through Cua Driver, with fresh apps. The [cases and their results](tests/vm) are in this repository, and `./drive progress` counts a tool only when all of its cases pass.

<img src="art/readme/tube.svg" width="100%" alt="">

## Beside Cua Driver

[Cua Driver](https://github.com/trycua/cua/tree/main/libs/cua-driver) by [Cua AI](https://cua.ai) is another driver for the same work, and it is very good. Blood Drive has its own contract and its own design. For each tool that both drivers have, Blood Drive also accepts the name and the inputs that Cua Driver uses, so an agent that was written for Cua Driver can use Blood Drive.

<!-- Cua Driver 0.90: its README at the commit in contract/cua.txt, and docs/adr/ here. The four rows after Scripts: the tools and inputs that Cua Driver 0.90.0 lists (tools/list of `cua-driver mcp --legacy-mcp`) -->

| | Blood Drive | Cua Driver 0.90 |
| --- | --- | --- |
| Install | [Prebuilt release](https://github.com/WeShipWork/blood-drive/releases) or build from source | Prebuilt release |
| Written in | Blood only | Rust |
| Systems | macOS 15 or newer on Apple silicon, Linux, and Windows 10 version 2004 or newer (Windows 11 on ARM64) | macOS 14 or newer, Windows and Linux |
| Tool names and inputs | Its own, and those of Cua Driver for each tool that both have | Its own |
| Web pages | [Browse](https://github.com/anomalyco/browse) | Its own `browser` tool |
| Scripts | Psychoscript (JavaScript syntax) | None |
| A wait for what a window shows | The tool `verify_state`, and `wait_for` and `expect` in `run_steps` | No standalone tool |
| A check of the target before an action | `fast_path` of `set_config` | No input for it |
| The look and the motion of the agent cursor | Inputs of `set_agent_cursor`, `start_session` and `set_config` | Visibility and badge only |
| The guide for agents | The tool `get_guide` and the command `blood-drive guide` | No tool for it |
| Vision add-on | Our own, built from source, with an icon model from an Apache-licensed base | Optional, with an icon model under AGPL-3.0 |
| Libraries for your own app | None | Python and TypeScript |

Choose Cua Driver when you need a Python or TypeScript library, or its built-in browser tool.

Thanks to the people at [Cua AI](https://cua.ai). They worked out how to use a Mac in the background without a fight over the pointer, and they published it under the MIT license. We read their source to learn how macOS behaves. Where a sequence of calls comes from them, a comment at that place says so. Through them, we also owe thanks to [yabai](https://github.com/koekeishiya/yabai).

## Why Blood?

Because we wanted to know if it can. No C, Swift or Objective-C hides in the driver: Blood calls macOS directly, also for the private calls that background input needs. We like where that led us the last time, when we wrote one small program in eight languages. The story is called [Written in Blood](https://oops.weship.work/blog/written-in-blood).

<details>
<summary><b>Work on it</b></summary>

<br>

| Read | For |
| --- | --- |
| [docs/spec.md](docs/spec.md) | What the finished product does, and when it is finished |
| [docs/adr](docs/adr) | Why we chose Blood, our own vision add-on and our own contract |
| [AGENTS.md](AGENTS.md) | How agents and people work in this repository |
| [docs/releasing.md](docs/releasing.md) | How the owner makes and publishes a release |
| [docs/agents](docs/agents) | What macOS and Blood taught us, for the next person or agent |
| [art](art/README.md) | How to rebuild the scene and the drop |

</details>

<p align="center"><sub>Made at night by <a href="https://oops.weship.work">WeShipWork</a>. MIT License.</sub></p>
