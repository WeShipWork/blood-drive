# Proves that the clipboard tools open no dialog: not when macOS wants to ask before an app reads the clipboard, and not for a
# picture in a folder that macOS protects. Run it after a change to driver/mac/clipboard.blood: ./drive vm run tests/vm/clipboard_guard.sh
set -u
case "$(sysctl -n hw.model)" in VirtualMac*) ;; *) echo "refused: this is not a virtual machine"; exit 2 ;; esac
program="/Applications/Blood Drive.app/Contents/MacOS/blood-drive"
id=work.weship.blood-drive
bad=0
check() { if [ "$2" = "$3" ]; then echo "pass  $1"; else echo "FAIL  $1: got $2, wanted $3"; bad=1; fi; }
pick() { ~/drive/drive-tools json-pick "$1"; }
front() { lsappinfo info -only bundleid "$(lsappinfo front)"; }
dialogs() { ~/drive/drive-vm-harness dialogs; }
holds() { osascript -l JavaScript vm/guest/clipboard.js "$@" | pick "[d['text'], d['file']]"; }
picture="$HOME/Desktop/blood-drive-test.png"
trap 'defaults delete $id EnablePasteboardPrivacyDeveloperPreview 2>/dev/null; pkill -x blood-drive; rm -f "$picture" /tmp/clipboard-text.json' EXIT

open -a Finder /Applications; sleep 1
before=$(front)
echo '{"text":"from another app"}' > /tmp/clipboard-text.json
holds set /tmp/clipboard-text.json > /dev/null

# macOS 15.4 and newer have a setting that makes macOS ask before an app reads what another app copied.
pkill -x blood-drive; sleep 0.5; defaults write $id EnablePasteboardPrivacyDeveloperPreview -bool yes
began=$(date +%s)
check "macOS would ask: the text stays out, with a code" "$("$program" call clipboard_read '{"include_text":true}' | pick "[d['text'], d['code'], 'public.utf8-plain-text' in d['types']]")" "[None, 'clipboard_needs_permission', True]"
check "the kinds need no question" "$("$program" call clipboard_read | pick "[d['types'], d.get('code')]")" "[['NSStringPboardType', 'public.utf8-plain-text'], None]"
check "Blood Drive can still write" "$("$program" call clipboard_write '{"text":"from Blood Drive"}' | pick "d['written_type']")" text
check "and the text arrived" "$(holds)" "['from Blood Drive', None]"
check "it did not wait for a dialog" "$(($(date +%s) - began < 10))" 1
check "no dialog is open" "$(dialogs)" 0
defaults delete $id EnablePasteboardPrivacyDeveloperPreview; pkill -x blood-drive; sleep 0.5
check "without the setting the text comes" "$("$program" call clipboard_read '{"include_text":true}' | pick "d['text']")" "from Blood Drive"

cp "/System/Library/CoreServices/DefaultDesktop.heic" "$picture" 2>/dev/null || touch "$picture"
check "a picture on the Desktop: a refusal with the next step" "$("$program" call clipboard_write "{\"image_path\":\"$picture\"}" | pick "[d['code'], 'Files & Folders' in d['hint'], 'Desktop' in d['hint']]")" "['permission_required', True, True]"
check "the clipboard is as it was" "$(holds)" "['from Blood Drive', None]"
check "the file itself needs no permission" "$("$program" call clipboard_write "{\"file_path\":\"$picture\"}" | pick "d['written_type']")" file_url
check "and it arrived" "$(holds)" "[None, '$picture']"
check "still no dialog" "$(dialogs)" 0
check "the front app stayed" "$(front)" "$before"
exit $bad
