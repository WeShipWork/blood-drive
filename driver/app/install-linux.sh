#!/bin/sh
# Installs Blood Drive @VERSION@ on this computer with Linux, or updates it. It needs no sudo.
#
#   curl -fsSL @PLACE@/install.sh | sh
#   curl -fsSL @PLACE@/install.sh | sh -s -- --uninstall
#
# It writes only these places:
#   ~/.local/bin/blood-drive                    the program, one file
#   ~/.local/share/blood-drive/LICENSES.txt     the licenses of what is inside
#   ~/.config/autostart/blood-drive.desktop     starts it when you log in
#   ~/.bashrc or ~/.zshrc                       one line, when ~/.local/bin is not on your PATH
#
# Options:
#   --uninstall        removes the first three, and keeps your settings
#   --purge            with --uninstall: removes your settings and your limits too
#   --bin-dir FOLDER   puts the program into FOLDER
#   --no-autostart     does not start it when you log in
#   --no-modify-path   never writes to ~/.bashrc or ~/.zshrc
#   --no-connect       skips the interactive MCP client setup prompt
# BLOOD_DRIVE_DOWNLOADS=ADDRESS loads the archive from a mirror. The hash below must fit all the same.

# The shell runs nothing before it has read the bracket that closes this one, on the last line. So a script that arrived only in
# part does nothing.
{
main() {
  set -eu
  version='@VERSION@'
  place='@PLACE@'
  bin=$HOME/.local/bin
  data=${XDG_DATA_HOME:-$HOME/.local/share}/blood-drive
  config=${XDG_CONFIG_HOME:-$HOME/.config}
  settings=$config/blood-drive
  entry=$config/autostart/blood-drive.desktop
  modify_path=yes
  autostart=yes
  no_connect=no
  uninstall=no
  purge=no
  work=

  while [ $# -gt 0 ]; do
    case $1 in
      --uninstall) uninstall=yes ;;
      --purge) purge=yes ;;
      --no-autostart) autostart=no ;;
      --no-modify-path) modify_path=no ;;
      --no-connect) no_connect=yes ;;
      --bin-dir) [ $# -gt 1 ] || fail "--bin-dir needs a folder."; bin=${2%/}; shift ;;
      *) fail "There is no option $1. The first lines of this script list the options." ;;
    esac
    shift
  done
  [ $purge = no ] || [ $uninstall = yes ] || fail "--purge goes with --uninstall."
  # The entry for the login holds this path too, and % and quotes have a meaning there.
  case $bin in *[\"\\\$\`%]* | [!/]* | '') fail "--bin-dir needs a full path without quotes, \$, % or \\." ;; esac

  program=$bin/blood-drive
  umask 022

  [ "$(uname -s)" = Linux ] || fail "This installer is for Linux."
  [ "$(id -u)" != 0 ] || fail "Run this without sudo. Blood Drive belongs to your own account."
  if [ $uninstall = yes ]; then remove; return; fi
  case $(uname -m) in
    x86_64 | amd64) chip=x86_64; sha256='@SHA256_X86_64@' ;;
    aarch64 | arm64) chip=arm64; sha256='@SHA256_ARM64@' ;;
    *) fail "Blood Drive runs on x86_64 and arm64, and this computer is $(uname -m)." ;;
  esac
  for need in curl tar sha256sum; do command -v $need >/dev/null || fail "Blood Drive needs the program $need. Install it, then run this again."; done
  if [ -e "$program" ] && ! is_ours "$program"; then fail "$program is another program. Move it away, or name another folder with --bin-dir."; fi

  install
  start_at_login
  restart
  make_path
  next_steps
  maybe_connect
}

say() { printf '%s\n' "$*"; }
fail() { printf 'Blood Drive: %s\n' "$*" >&2; exit 1; }
is_ours() { case $("$1" version </dev/null 2>/dev/null) in "blood-drive "[0-9]*) return 0 ;; *) return 1 ;; esac; }

# Everything happens in a folder beside the program, on the same disk. The last step gives the new file the name of the old one at
# once, so an update that stops early leaves the old program as it was.
install() {
  mkdir -p "$bin"
  work=$(mktemp -d "$bin/.blood-drive.XXXXXX") || fail "$bin takes no new files. Nothing changed."
  trap 'rm -rf "$work"' EXIT
  trap 'exit 130' HUP INT TERM
  was=
  if [ -e "$program" ]; then was=$("$program" version </dev/null | cut -d ' ' -f 2); fi
  name=Blood-Drive-$version-linux-$chip.tar.gz
  say "Loading Blood Drive $version${was:+, in the place of $was} ..."
  curl -fsSL --connect-timeout 20 --speed-time 60 --speed-limit 1 -o "$work/archive" "${BLOOD_DRIVE_DOWNLOADS:-$place}/$name" ||
    fail "The download failed, for the reason above. Check the network and the free space on the disk, then run this again. Nothing changed."
  [ "$(sha256sum <"$work/archive" | cut -c 1-64)" = "$sha256" ] || fail "The archive is not the one of this release: it is cut or changed. Nothing changed."
  tar -xzf "$work/archive" -C "$work" || fail "The archive did not unpack. Check the free space on the disk. Nothing changed."
  [ "$("$work/blood-drive" version </dev/null)" = "blood-drive $version" ] || fail "The new program does not run on this computer. Nothing changed."
  trap '' HUP INT TERM
  mkdir -p "$data"
  mv -f "$work/LICENSES.txt" "$data/LICENSES.txt"
  mv -f "$work/blood-drive" "$program"
  rm -rf "$work" 2>/dev/null || true
  work=
  trap - EXIT
  say "Blood Drive $version is in $program."
}

# Chromium and the apps of Qt ask only at their own start whether somebody uses accessibility. So the app runs before them.
start_at_login() {
  if [ $autostart = no ]; then rm -f "$entry"; return; fi
  mkdir -p "$config/autostart"
  # Four signs take a backslash between the quotes of Exec, the file itself takes each backslash twice, and "%" begins a field.
  word=$(printf '%s' "$program" | sed -e 's/[\\"`$]/\\&/g' -e 's/\\/\\\\/g' -e 's/%/%%/g')
  cat >"$entry" <<ENTRY
[Desktop Entry]
Type=Application
Name=Blood Drive
Comment=Lets an agent see and use the apps on this computer
Exec="$word" serve
Terminal=false
NoDisplay=true
ENTRY
}

# The old program still runs after its file is gone. The first command starts the new one, when this is a terminal of the desktop.
restart() {
  if [ -n "$was" ]; then
    case $("$program" stop </dev/null 2>/dev/null || true) in *stopped*) say "The old version ran, and it has stopped. Connect its agents again." ;; esac
  fi
  if [ -n "${DISPLAY:-}" ]; then "$program" permissions </dev/null || true; fi
}

make_path() {
  command=blood-drive
  case ":$PATH:" in
    *":$bin:"*)
      first=$(command -v blood-drive || true)
      if ! [ "$first" -ef "$program" ]; then say "Your PATH finds $first first, which is another program."; command="\"$program\""; fi
      return ;;
  esac
  command="\"$program\""
  line="export PATH=\"$bin:\$PATH\""
  case ${SHELL:-} in
    */zsh) file=${ZDOTDIR:-$HOME}/.zshrc ;;
    */bash) file=$HOME/.bashrc ;;
    *) file= ;;
  esac
  if [ -n "$file" ] && grep -Fqx "$line" "$file" 2>/dev/null; then return; fi
  if [ $modify_path = yes ] && [ -n "$file" ] && printf '\n# Blood Drive\n%s\n' "$line" >>"$file"; then
    say "One new line in $file puts $bin on your PATH. New terminals then know the command blood-drive."
  else
    say "$bin is not on your PATH. Add it, and the command blood-drive works in each folder."
  fi
}

next_steps() {
  cat <<TEXT

Next:
1. Open the apps again that ran before this. Some of them show their controls only when they start after Blood Drive.
2. Connect your agent (Antigravity, Claude Code, Codex, Cursor, VS Code, Claude Desktop, OpenCode):
     $command connect
   Or print the exact command or JSON for each client:
     $command connect --print
   For clients using mcpServers JSON (Cursor, Claude Desktop):
     {"mcpServers": {"blood-drive": {"command": "$program", "args": ["mcp"]}}}
TEXT
  if [ -z "${DISPLAY:-}" ]; then say "3. Run this once in a terminal on your desktop: $command permissions"; fi
  cat <<TEXT

To remove Blood Drive:
     curl -fsSL $place/install.sh | sh -s -- --uninstall
TEXT
}

maybe_connect() {
  if [ $no_connect = no ] && [ -z "${CI:-}" ] && [ -z "${BLOOD_DRIVE_NO_PROMPT:-}" ] && [ -t 1 ] && [ -r /dev/tty ] && [ -w /dev/tty ]; then
    trap - HUP INT TERM
    say ""
    "$program" connect </dev/tty || true
  fi
}

remove() {
  gone=no
  # First away with the file, then the end of its process. In the other order, an agent that calls again starts it once more.
  if [ -e "$program" ] && is_ours "$program"; then
    old=$bin/.blood-drive.old
    mv -f "$program" "$old"
    "$old" stop </dev/null >/dev/null 2>&1 || true
    rm -f "$old"
    say "Removed $program."
    gone=yes
  fi
  if [ -e "$entry" ]; then rm -f "$entry"; say "Removed $entry."; gone=yes; fi
  if [ -e "$data/LICENSES.txt" ]; then rm -f "$data/LICENSES.txt"; rmdir "$data" 2>/dev/null || true; say "Removed $data/LICENSES.txt."; gone=yes; fi
  if [ $purge = yes ] && [ -d "$settings" ]; then rm -rf "$settings"; say "Removed $settings."; gone=yes; fi
  [ $gone = yes ] || say "Blood Drive is not here. Nothing changed."
  say "These stay: the block in the settings of your agent, and a line in ~/.bashrc or ~/.zshrc, under \"# Blood Drive\", that puts the folder of the program on your PATH."
  if [ $purge = no ]; then say "Your settings and limits stay too, in $settings. With --uninstall --purge in the place of --uninstall, they go too."; fi
}

main "$@"; }
