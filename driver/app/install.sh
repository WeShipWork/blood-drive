#!/bin/sh
# Installs Blood Drive @VERSION@ on this Mac, or updates it. It needs no sudo. On Linux it runs install-linux.sh of the same release.
#
#   curl -fsSL @PLACE@/install.sh | sh
#   curl -fsSL @PLACE@/install.sh | sh -s -- --uninstall
#
# It writes only these places:
#   /Applications/Blood Drive.app   or ~/Applications, when you may not write to the first
#   ~/.local/bin/blood-drive        a link to the program in the app
#   ~/.zshrc or ~/.bash_profile     one line, when ~/.local/bin is not on your PATH
# With --bin-dir, it also notes the place of the link in ~/Library/Application Support/Blood Drive/links, for the uninstall.
#
# Options:
#   --uninstall        removes the app and the link, and keeps your settings and the permissions
#   --purge            with --uninstall: removes your settings, your limits and the permissions too
#   --bin-dir FOLDER   puts the link into FOLDER
#   --no-modify-path   never writes to ~/.zshrc or ~/.bash_profile
#   --no-connect       skips the interactive MCP client setup prompt
# BLOOD_DRIVE_DOWNLOADS=ADDRESS loads the archive from a mirror. The hash below must fit all the same.

# The shell runs nothing before it has read the bracket that closes this one, on the last line. So a script that arrived only in
# part does nothing.
{
main() {
  set -eu
  version='@VERSION@'
  sha256='@SHA256@'
  build='@CDHASH@'
  signer='@REQUIREMENT@'
  place='@PLACE@'
  for_linux='@LINUX@'
  id=work.weship.blood-drive
  shared='/Applications/Blood Drive.app'
  own="$HOME$shared"
  settings="$HOME/Library/Application Support/Blood Drive"
  links=$settings/links
  mark=work.weship.blood-drive.new-signer
  bin=$HOME/.local/bin
  modify_path=yes
  no_connect=no
  uninstall=no
  purge=no
  work=

  if [ "$(uname -s)" = Linux ]; then
    [ -n "$for_linux" ] || fail "Blood Drive $version has no program for Linux."
    script=$(curl -fsSL --connect-timeout 20 "${BLOOD_DRIVE_DOWNLOADS:-$place}/install-linux.sh") || fail "The download failed, for the reason above. Nothing changed."
    [ "$(printf '%s\n' "$script" | sha256sum | cut -c 1-64)" = "$for_linux" ] || fail "The installer for Linux is not the one of this release. Nothing changed."
    printf '%s\n' "$script" | sh -s -- "$@"
    return
  fi

  while [ $# -gt 0 ]; do
    case $1 in
      --uninstall) uninstall=yes ;;
      --purge) purge=yes ;;
      --no-modify-path) modify_path=no ;;
      --no-connect) no_connect=yes ;;
      --bin-dir) [ $# -gt 1 ] || fail "--bin-dir needs a folder."; bin=${2%/}; shift ;;
      *) fail "There is no option $1. The first lines of this script list the options." ;;
    esac
    shift
  done
  [ $purge = no ] || [ $uninstall = yes ] || fail "--purge goes with --uninstall."
  case $bin in *[\"\\\$\`]* | [!/]* | '') fail "--bin-dir needs a full path without quotes, \$ or \\." ;; esac

  # Only the programs of macOS run here, whatever the PATH of the person holds.
  your_path=$PATH
  PATH=/usr/bin:/bin:/usr/sbin:/sbin
  link=$bin/blood-drive
  umask 022

  [ "$(uname -s)" = Darwin ] || fail "Blood Drive $version runs on a Mac and on Linux."
  [ "$(id -u)" != 0 ] || fail "Run this without sudo. Blood Drive belongs to your own account."
  if [ $uninstall = yes ]; then remove; return; fi
  [ "$(sysctl -n hw.optional.arm64 2>/dev/null)" = 1 ] || fail "Blood Drive needs a Mac with Apple silicon."
  macos=$(sw_vers -productVersion)
  [ "${macos%%.*}" -ge 15 ] || fail "Blood Drive needs macOS 15 or newer, and this is macOS $macos."

  choose_place
  clean "${app%/*}"
  if is_this_build "$app"; then
    say "Blood Drive $version is already in $app."
  else
    install
  fi
  finish
  make_link
  next_steps
  maybe_connect
}

say() { printf '%s\n' "$*"; }
fail() { printf 'Blood Drive: %s\n' "$*" >&2; exit 1; }
is_ours() { [ "$(plutil -extract CFBundleIdentifier raw "$1/Contents/Info.plist" 2>/dev/null)" = $id ]; }
# Takes an app, or the number of a running process.
is_this_build() { codesign --verify --strict -R "=cdhash H\"$build\"" "$1" 2>/dev/null; }

# Tells macOS about an app (-f), or that it is gone (-u). tccutil and "open" do not know an app that nobody opened yet.
register() { /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister "$1" "$2" >/dev/null 2>&1 || true; }

# A folder beside the app, on the same disk. Its name holds the number of this process.
make_work() {
  work=$(mktemp -d "$1/.blood-drive.$$.XXXXXX") || fail "$1 takes no new files. Nothing changed."
  trap 'rm -rf "$work"' EXIT
  trap 'exit 130' HUP INT TERM
}

# Takes away the folders of installations that somebody killed: their process is gone.
clean() {
  for left in "$1"/.blood-drive.*; do
    [ -O "$left" ] || continue
    pid=${left#"$1"/.blood-drive.}
    kill -0 "${pid%%.*}" 2>/dev/null || rm -rf "$left"
  done
}

# An update goes where the app is. A new app goes where all accounts of this Mac find it, when this one may write there.
choose_place() {
  app=$shared
  if is_this_build "$shared"; then return; fi
  if [ ! -w /Applications ] || { [ -e "$shared" ] && [ ! -w "$shared" ]; } || { [ ! -e "$shared" ] && [ -e "$own" ]; }; then app=$own; fi
  if [ -e "$app" ] && [ -e "$app/Contents/Info.plist" ] && ! is_ours "$app"; then fail "$app is another app. Move it away, then run this again."; fi
}

# Everything happens in a folder beside the app, on the same disk. The last step changes the old app for the new one at once,
# so an update that stops early leaves the old app as it was.
install() {
  folder=${app%/*}
  mkdir -p "$folder"
  make_work "$folder"

  was=$(plutil -extract CFBundleShortVersionString raw "$app/Contents/Info.plist" 2>/dev/null || true)
  say "Loading Blood Drive $version${was:+, in the place of $was} ..."
  curl -fsSL --connect-timeout 20 --speed-time 60 --speed-limit 1 -o "$work/app.zip" "${BLOOD_DRIVE_DOWNLOADS:-$place}/Blood-Drive-$version.zip" ||
    fail "The download failed, for the reason above. Check the network and the free space on the disk, then run this again. Nothing changed."
  [ "$(shasum -a 256 "$work/app.zip" | cut -c 1-64)" = "$sha256" ] || fail "The archive is not the one of this release: it is cut or changed. Nothing changed."
  new="$work/Blood Drive.app"
  ditto -x -k "$work/app.zip" "$work" || fail "The archive did not unpack. Check the free space on the disk. Nothing changed."
  codesign --verify --strict -R "=$signer" "$new" || fail "The app does not have the signature of Blood Drive. Nothing changed."
  [ "$("$new/Contents/MacOS/blood-drive" version)" = "blood-drive $version" ] || fail "The new program does not run on this Mac. Nothing changed."

  # macOS keeps the permissions for as long as a new app meets the requirement in the signature of the old one. Otherwise the
  # new app carries a mark, so that "finish" knows it also when this run ends before.
  if is_ours "$app"; then
    before=$(codesign -d -r- "$app" 2>/dev/null | sed -n 's/^#* *designated => //p')
    if is_marked || { [ -n "$before" ] && ! codesign --verify -R "=$before" "$new" 2>/dev/null; }; then xattr -w $mark yes "$new"; fi
  fi

  trap '' HUP INT TERM
  "$new/Contents/MacOS/blood-drive" put-in-place "$new" "$app" </dev/null ||
    fail "macOS did not let this program put the app into $folder. If macOS asked about changes to apps, allow them in System Settings, Privacy & Security, App Management, and run this again. Nothing changed."
  say "Blood Drive $version is in $app."
}

is_marked() { xattr -p $mark "$app" >/dev/null 2>&1; }

# What comes after the new app is in its place. Each run looks, because the last one can have ended before this.
finish() {
  register -f "$app"
  old=no
  for pid in $(pgrep -U "$(id -u)" -x blood-drive); do is_this_build "$pid" || ! kill -0 "$pid" 2>/dev/null || old=yes; done
  if [ $old = yes ]; then
    stopped=$("$app/Contents/MacOS/blood-drive" stop </dev/null) || true
    case $stopped in *stopped*) say "The old version ran, and it has stopped. Connect its agents again." ;; esac
  fi
  if is_marked && [ -w "$app" ]; then
    # The entries of the old signature. System Settings would show them as on, and they would do nothing.
    tccutil reset All $id >/dev/null 2>&1 || true
    xattr -d $mark "$app"
    say "The signature of Blood Drive is new, so macOS wants both permissions again."
  fi
}

make_link() {
  program="$app/Contents/MacOS/blood-drive"
  command=blood-drive
  case $(readlink "$link" 2>/dev/null) in
    "$program") ;;
    *"/Blood Drive.app/Contents/MacOS/blood-drive" | '')
      if [ -e "$link" ] && [ ! -L "$link" ]; then
        say "$link is another program, so it stays."
        command="\"$program\""
        return
      fi
      if ! { mkdir -p "$bin" && ln -sfn "$program" "$link"; }; then command="\"$program\""; return; fi ;;
    *) say "$link leads to another program, so it stays."; command="\"$program\""; return ;;
  esac
  if [ "$bin" != "$HOME/.local/bin" ] && ! grep -Fqx "$link" "$links" 2>/dev/null; then
    if ! { (umask 077; mkdir -p "$settings") && printf '%s\n' "$link" >>"$links"; }; then say "Remember this link for the uninstall: $link"; fi
  fi

  case ":$your_path:" in
    *":$bin:"*)
      first=$(PATH=$your_path; command -v blood-drive || true)
      # Another link to the same app is as good.
      if ! [ "$first" -ef "$link" ]; then say "Your PATH finds $first first, which is another program."; command="\"$link\""; fi
      return ;;
  esac
  command="\"$link\""
  line="export PATH=\"$bin:\$PATH\""
  case ${SHELL:-} in
    */zsh) file=${ZDOTDIR:-$HOME}/.zshrc ;;
    */bash) for file in "$HOME/.bash_profile" "$HOME/.bash_login" "$HOME/.profile" ''; do [ ! -e "$file" ] || break; done
      file=${file:-$HOME/.bash_profile} ;;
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
  case $signer in
    cdhash*) keep_note="This build is ad-hoc signed, so an update will ask for them again." ;;
    *) keep_note="An update keeps them." ;;
  esac
  cat <<TEXT

Next:
1. Run this first so macOS adds Blood Drive to System Settings and prompts for Accessibility and Screen & System Audio Recording ($keep_note):
     $command permissions
2. Connect your agent (Antigravity, Claude Code, Codex, Cursor, VS Code, Claude Desktop, OpenCode):
     $command connect
   Or print the exact command or JSON for each client:
     $command connect --print
   For clients using mcpServers JSON (Cursor, Claude Desktop):
     {"mcpServers": {"blood-drive": {"command": "$program", "args": ["mcp"]}}}

To remove Blood Drive:
     curl -fsSL $place/install.sh | sh -s -- --uninstall
TEXT
}

maybe_connect() {
  if [ -n "$work" ]; then
    rm -rf "$work" 2>/dev/null || true
    work=
    trap - EXIT
  fi
  if [ $no_connect = no ] && [ -z "${CI:-}" ] && [ -z "${BLOOD_DRIVE_NO_PROMPT:-}" ] && [ -t 1 ] && [ -r /dev/tty ] && [ -w /dev/tty ]; then
    trap - HUP INT TERM
    say ""
    PATH=$your_path "$program" connect </dev/tty || true
  fi
}

remove() {
  gone=no
  for app in "$shared" "$own"; do
    folder=${app%/*}
    clean "$folder"
    is_ours "$app" || continue
    if [ ! -w "$app" ] || [ ! -w "$folder" ]; then say "$app belongs to another account, so it stays."; continue; fi
    # First away with the app, then the end of its process. In the other order, an agent that calls again starts it once more.
    make_work "$folder"
    trap '' HUP INT TERM
    mv "$app" "$work/" || fail "macOS did not let this program remove $app. Move it to the Trash."
    moved="$work/Blood Drive.app"
    "$moved/Contents/MacOS/blood-drive" stop </dev/null >/dev/null || true
    if [ $purge = yes ]; then
      # macOS forgets the permissions only while it knows the app.
      register -f "$moved"
      tccutil reset All $id >/dev/null || say "The permissions stay in System Settings."
    fi
    register -u "$moved"
    register -u "$app"
    rm -rf "$work"
    work=
    trap - EXIT
    say "Removed $app."
    gone=yes
  done
  while IFS= read -r link; do
    case $(readlink "$link" 2>/dev/null) in
      *"/Blood Drive.app/Contents/MacOS/blood-drive") rm "$link"; say "Removed $link."; gone=yes ;;
    esac
  done <<LIST
$HOME/.local/bin/blood-drive
$link
$(cat "$links" 2>/dev/null)
LIST
  rm -f "$links"
  if [ $purge = yes ] && [ -d "$settings" ]; then rm -rf "$settings"; say "Removed $settings."; gone=yes; fi
  [ $gone = yes ] || say "Blood Drive is not here. Nothing changed."
  say "These stay: the block in the settings of your agent, and a line in ~/.zshrc or ~/.bash_profile, under \"# Blood Drive\", that puts the folder of the command on your PATH."
  if [ $purge = no ]; then
    say "Your settings and limits stay too, in $settings, with the vision add-on if you have it, and so do the two permissions in System Settings, Privacy & Security."
    say "A new installation uses them again. With --uninstall --purge in the place of --uninstall, they go too."
  fi
}

main "$@"; }
