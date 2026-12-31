# The Linux test machine

One container on this Mac holds a desktop without a screen: an X server, four window managers, four compositors for Wayland, D-Bus, AT-SPI, GTK 3 and 4, Qt, Chromium, Electron, WebKitGTK, Blood and Cua Driver 0.90 with its vision add-on 0.2.1 (on x86_64: the add-on has no release for aarch64). `./drive linux help` lists the commands. All checkouts share it through a lock, as with `./drive vm`.

| File | What it does |
| --- | --- |
| `tools/linux_machine.blood` | Runs on the Mac (`./drive linux`): makes the image, holds the lock, copies this checkout in, runs a command, brings `~/drive/out` back to `dist/linux/`. |
| `image/Dockerfile` | The machine. A change here makes a new image at the next start. |
| `harness/session.blood` | One desktop for one test: starts the X server, the bus and the window manager, and ends all of it. |
| `harness/witness.blood` | Tells what a person sees, without any driver: front app, front window, active window, focus, pointer, all windows, and the holes in their input. |
| `harness/clipboard.blood` | Fills or reads the clipboard for a case, as a program that knows neither driver. |
| `harness/proofs.blood` | Proves the first pieces of `driver/linux` against the log of the test apps. |
| `harness/trouble.blood` | The proofs for what goes wrong: twin windows, an app that hangs, a killed program, a window off the screen, two programs at once, and the long run of `--long`. `proofs` runs them. |
| `harness/cursor.blood` | What a person sees of the agents' cursors, on all four window managers at the same time. The agent's steps are scripts of `run_script`, and the pictures come from the X server. They stay in `dist/linux/cursor/`. |
| `harness/recording.blood` | What a recording holds, how its video ends, and that no password gets into it. It reads the frames with `ffmpeg` and the text in pictures with `tesseract`. How far a video may be from the length that its recording tells follows from the pictures of that video, which `ffprobe` lists. On KDE its parts run one after the other. The recordings stay in `dist/linux/recording/`. |
| `harness/installer.blood` | Installs, updates and removes the program, as a person does it. |
| `harness/outside.blood` | An agent outside of the desktop, a killed app, and a logout. |
| `harness/together.blood` | Drags at the same moment, when something else happens in the middle: a cancelled call, an app that ends, and an X server without room for more pointers. On Xfce and Sway. |
| `harness/displays.blood` | The displays of the agents: the fence for the person's pointer, a crash, and desktops that can have none. The same on Sway. |
| `harness/wayland.blood` | What the cases cannot see on Wayland: a covered native window, an app that ran before the agent had a keyboard, Chromium, the drop of the agent over and under other windows, dense displays, two windows with one title, and the kind of a window that an app makes during a drag. `--wm` names the desktops, and a word names a part. |
| `harness/dense.blood` | A press by element and one by position on a display with twice the pixels, for each toolkit. |
| `harness/land.blood`, `harness/desk.blood`, `harness/kde.blood`, `harness/gnome.blood` | The harness's own words of Wayland, KWin and the shell of GNOME, and what a person sees on each desktop. |
| `harness/login.blood` | Plays the login service of systemd, which hands KWin its graphics card. |
| `harness/prompts.blood` | Real password prompts and lock screens. An agent tries every way in, and then the program tells which text it got. The same on Sway and labwc, where neither is a window. |
| `harness/limits.blood` | An agent with a list of approved apps. |
| `harness/build_unit.blood` | Runs the unit tests of the driver. In its copy of the checkout the shared tests get the system layer of Linux. |
| `harness/run_cases.blood` | Builds Blood Drive and runs the cases of `tests/vm` through Cua Driver and through it. When the film of a case does not show the look or the effects that the case names, its pictures stay in `dist/linux/films/<case>-<desktop>-<call>/`, and the failure tells for each picture when it came and what it shows. |
| `result.json` | How the cases of each tool went the last time that all of them ran on Xfce. `tools/linux_machine.blood` writes it, and `./drive progress` counts it. |
| `tools/hold.blood` | Ends everything that a run left behind. |
| `descriptors/` | A program that hands a file over a socket, which Wayland needs. |
| `apps/` | Pure-Blood test apps: `gtk3/` (`donor`, `cover`, `twins`, `restless3`, `board`, `webkit`), `gtk4/` (`donor_gtk4`, `restless4`), and `qt/` (`donor_qt` with `qt6_bridge.cpp`). Chromium and `tests/apps/electron` in the Electron of the image show the page of `tests/apps/web`. |

Nothing here touches the desktop of the Mac, and `./drive check` needs no Docker.

## Desktops

| Name | Server | Why |
| --- | --- | --- |
| `xfwm4` | Xvfb | Xfce. Runs without a compositor, so a cover really hides a window. |
| `openbox` | Xvfb | A small window manager. It says "active" as soon as a window gets a focus. |
| `mutter`, `kwin` | Xvfb | GNOME and KDE on X11. Both draw through a compositor. |
| `sway` | Xwayland | A compositor with a socket that tells and does everything, and with a second seat for the agent. |
| `labwc` | Xwayland | A compositor that tells no program where a window lies, and has one seat. `harness/session.blood` puts its windows in place with rules of labwc. |
| `gnome` | Xwayland | The whole shell of GNOME. It needs the person's step `blood-drive permissions grant` before the shell starts, which the harness does. Give the container more than one processor. |
| `kde` | Xwayland | KWin. It needs the virtual graphics cards (below), and the person's step `blood-drive permissions grant`, which the harness does before each case. The cases with a display of the agent take the card alone, one after the other. The cases that film the agent's cursor run after all others, one at a time, and the film takes only the part of the screen in which the cursor flies. |
| `cosmic` | Xwayland | COSMIC in a window of Sway. Debian does not have it, so it runs in a machine of its own on Fedora (`image-cosmic/`): `./drive linux cosmic run …` starts something there, and `cases --wm cosmic` finds it by itself. The harness clicks "Always allow" for the pointer. |
| any other, with `--server xorg` | Xorg with the dummy driver | The server that a real desktop has. |

On these, a run without `--native` starts the test apps as X11 apps, and one with `--native` as apps of Wayland. A case can have the members `wayland`, `plain`, `gnome` and `cosmic` for that ([tools.md](../../docs/agents/tools.md)). On labwc a case ends early and passes when the driver refuses because of the desktop, with a next step, and nothing reached the app. The line then says `refused`. The harness puts each window beside the one of the person on Sway, because no pointer reaches a covered native window.

The machine can run on another computer that you reach by SSH: `export DOCKER_HOST=ssh://HOST` before `./drive linux`. It works with both processors, and it leaves the memory of this Mac alone.

A new container gets two processors, and `DRIVE_CPUS=6` gives it six. The cases then run on six desktops at once, and on three of KDE, because KWin draws in software in the machine. Give the Docker below it as many. The processors are whole ones: the first of the computer, and the last ones for the machine with COSMIC. A container with another number of them is made again at the next start.

### Graphics cards for KDE

KWin takes pictures only with a graphics card, and makes a display for an agent only on one that it drives itself. Linux has two cards without a screen, the modules `vgem` and `vkms`. `tools/linux_machine.blood` gives them to the container when the system that runs Docker has them, and never a real card. A second Docker keeps this apart from other work on the Mac:

```sh
colima start blood-drive-cards --cpu 2 --memory 4 --disk 20 --mount none
colima ssh -p blood-drive-cards -- sh -c 'sudo apt-get update -qq; sudo apt-get install -y -qq linux-modules-extra-$(uname -r)'  # once
colima ssh -p blood-drive-cards -- sudo modprobe -a vgem vkms
DOCKER_CONTEXT=colima-blood-drive-cards ./drive linux cases --wm kde --native --ours
```

Colima forgets the modules at each start. A container that was made without them never gets a card: `./drive linux remove`, then start again. `harness/login.blood` plays the login service that hands the card to KWin.

A computer with Linux itself has the cards after `sudo modprobe -a vgem vkms` there. Two things differ on it:

- An engine without root rights, such as rootless Podman, cannot open the cards for the container. `tools/linux_machine.blood` then stops and names the `sudo chmod 666` for them.
- A display server that runs there takes the `vkms` card as a screen of its own, and KWin gets no display on it. Stop the display manager for the run: `sudo systemctl stop NAME`, with the name that `systemctl status display-manager` shows, and `sudo systemctl start NAME` afterwards.

A new kernel puts both cards on the bus `faux` (seen with 7.2.15). The image has a libdrm of its own for KDE that knows this bus, and the container gets the main node of `vgem` under the name of its render node, because KWin 6.3 draws only there (`CARDS` in `tools/linux_machine.blood`, and "KWin 6.3.6 opens the render node of a `vgem` on the bus `faux`" in `docs/agents/linux.md`).

The container gets no `/dev/uinput`: a keyboard from there would type into the console of the virtual machine that runs Docker.

## How the Linux Donor differs from the Mac one

It has the same pages, control names and log lines (`tests/apps/README.md`). GTK and X11 make these differences:

- `x` and `y` of an event count from the corner of the window without its frame. A title bar belongs to the window manager.
- The menu bar is inside the window. Control takes the place of Command in shortcuts, and Alt that of Control on the page `shortcuts`.
- Mouse and key lines have one more member, `device`: the name of the X pointer or keyboard that sent the event. In GTK it tells the agent's hands from the person's. Qt gives every press the first name.
- `unit-7` has no actions of its own, `donation-date` is a text field, and `bags` is a spin button, because GTK 3 has nothing nearer.
- There is no `--follow`: one X screen holds all displays.
- `--own-bar` gives the window a title bar that GTK draws itself. `--state maximized` or `fullscreen` starts it that way.
- `donor_qt` has the pages `buttons`, `text`, `choices`, `scroll`, `canvas` and `drag`. `donor_gtk4` has `buttons`, `text`, `scroll`, `canvas` and `drag`.

`cover` writes one line more than the Mac one: `active_window`, each time the window manager calls another window active. A title bar can change its color while the keyboard stays, and a person sees that.
