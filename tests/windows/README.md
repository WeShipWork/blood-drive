# The Windows test machine

A virtual machine with the free test edition of Windows 11 Enterprise, in a container of [dockur/windows](https://github.com/dockur/windows). It needs a computer with Linux and KVM. `export DRIVE_WINDOWS_HOST=HOST` names one that you reach by SSH. `./drive windows help` lists the commands, and `./drive windows start` makes the machine from nothing. All checkouts share it through a lock.

| File | What it does |
| --- | --- |
| `tools/windows_machine.blood` | Runs on your computer (`./drive windows`): makes and starts the machine, builds the program, copies this checkout in, runs a command on the desktop, and brings the results back to `dist/windows/`. |
| `image/`, `setup/` | The program that links for Windows, and what the setup of Windows runs once. |
| `apps/` | The test apps, in C#. [apps/README.md](apps/README.md) tells about them. |
| `cases/` | The cases that only Windows can have. All others come from `tests/vm`. |
| `guest/desk.ps1` | Runs the Windows harness binary on the desktop of the person. SSH itself has no desktop. |
| `harness/seen.blood` | Tells what a person sees, without any driver: windows, front, focus, pointer, pixels and the clipboard. |
| `harness/run_cases.blood` | Runs the cases through Cua Driver and Blood Drive. |
| `harness/recording.blood`, `tools/judge.blood` | What a recording holds, how its video ends, and that no password gets into it. `tools/judge.blood` reads the videos on your computer with `ffmpeg` and `tesseract`. |
| `harness/cursor.blood` | What a person sees of the agents' cursors. |
| `harness/prompts.blood` | The password prompt of Windows, an app with the rights of an administrator, the question for these rights and the lock screen. An agent tries every way in, and then the person answers. |
| `harness/dense.blood`, `harness/density.blood` | The same work on a display at 150 percent, also in an app that knows nothing of dense displays. |
| `harness/kits.blood` | Apps of WPF and of the Store, which hear only UI Automation and the person. |
| `harness/addon.blood` | The vision add-on: how it comes, what it sees, and that it ends with the app. |
| `result.json` | How the cases of each tool went the last time that all of them ran. `tools/windows_machine.blood` writes it, and `./drive progress` counts it. |

Nothing here touches the desktop of your computer. Windows ends the machine after the 90 days of the test edition: `./drive windows remove` and then `start` make a new one.
