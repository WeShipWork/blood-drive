# Proves what check_permissions and health_report say when a permission is on, missing at the start, given while the app
# runs and taken away while it runs, and that a dialog opens only for the person's own command. Run it after a change to
# driver/mac/permits.blood: ./drive vm run tests/vm/permission_states.sh
# It changes the list of permissions, as System Settings does, and puts it back at the end.
set -u
case "$(sysctl -n hw.model)" in VirtualMac*) ;; *) echo "refused: this is not a virtual machine"; exit 2 ;; esac
program="/Applications/Blood Drive.app/Contents/MacOS/blood-drive"
folder="$HOME/Library/Application Support/Blood Drive"
db="/Library/Application Support/com.apple.TCC/TCC.db"
id=work.weship.blood-drive
bad=0
check() { if [ "$2" = "$3" ]; then echo "pass  $1"; else echo "FAIL  $1: got $2, wanted $3"; bad=1; fi; }
pick() { ~/drive/drive-tools json-pick "$1"; }
front() { lsappinfo info -only bundleid "$(lsappinfo front)"; }
root() { echo lume | sudo -S -p '' "$@"; }
dialogs() { ~/drive/drive-vm-harness dialogs; }
# A dialog can come more than two seconds after the request. The first one waits for as long as it needs, up to 10 seconds,
# and the second one is for a check that none comes.
opens() { for _ in 1 2 3 4 5 6 7 8 9 10; do n=$(dialogs); [ "$n" = 0 ] || break; sleep 1; done; echo "$n"; }
none_comes() { sleep 4; dialogs; }
shut() { pkill -x universalAccessAuthWarn; sleep 0.5; }
row() {
  root sqlite3 -cmd ".timeout 30000" "$db" "BEGIN IMMEDIATE; DELETE FROM access WHERE client='$id' AND service='$1'; INSERT INTO access(service,client,client_type,auth_value,auth_reason,auth_version,csreq,flags,indirect_object_identifier_type,indirect_object_identifier,indirect_object_code_identity,last_modified) VALUES('$1','$id',0,2,2,1,NULL,0,0,'UNUSED',NULL,strftime('%s','now')); COMMIT;"
  root killall tccd; sleep 1
}
both() { row kTCCServiceAccessibility; row kTCCServiceScreenCapture; }
state() { "$program" call check_permissions | pick "[d['accessibility'], d['screen_recording'], [m['permission'] for m in d['missing']], d['reopen_needed']]"; }
restore() { both; pkill -x blood-drive; shut; rm -f "$folder/picture-proof.json"; }
trap restore EXIT
# An agent, in the way that an MCP client connects one.
agent() { { echo '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}'; echo "{\"jsonrpc\":\"2.0\",\"id\":2,\"method\":\"tools/call\",\"params\":{\"name\":\"check_permissions\",\"arguments\":$1}}"; sleep 2; } | "$program" mcp --full | tail -1; }

pkill -x blood-drive; shut; both
rm -f "$folder/picture-proof.json"
open -a Finder /Applications; sleep 2
before=$(front)

check "both are on" "$(state)" "[True, True, [], False]"
check "health_report takes no picture before the person tried it" "$("$program" call health_report | pick "[c['status'] for c in d['checks'] if c['name'] == 'screen_capture_capability'][0]")" skip
check "the person's command proves that a picture works" "$("$program" call check_permissions '{"prompt":true}' | pick "[d['screen_recording_capturable'], d['direct_capture_status'], d['direct_capture_verification']['bundle_id']]")" "[True, 'ready', '$id']"
check "without the test picture it says so" "$("$program" call check_permissions '{"prompt":true,"probe_direct_capture":false}' | pick "d['direct_capture_status']")" not_checked
check "health_report now takes a picture" "$("$program" call health_report | pick "[d['overall']] + [c['status'] for c in d['checks'] if c['name'] == 'screen_capture_capability']")" "['ok', 'pass']"

tccutil reset Accessibility $id > /dev/null; tccutil reset ScreenCapture $id > /dev/null; sleep 1
check "taken away while the app runs" "$(state)" "[False, False, ['accessibility', 'screen_recording'], False]"
finder=$("$program" call list_windows '{}' | pick "next(json.dumps({'pid': w['pid'], 'window_id': w['window_id']}) for w in d['windows'] if w['app_name'] == 'Finder' and w['bounds']['height'] < 760)")
check "get_window_state refuses then" "$("$program" call get_window_state "$finder" | pick "d['code']")" permission_denied
check "click too" "$("$program" call click "${finder%?}, \"x\": 5, \"y\": 5}" | pick "d['code']")" permission_denied
check "no dialog is open until now" "$(none_comes)" 0
check "the person's command asks, in the same app that had both" "$("$program" call check_permissions '{"prompt":true}' | pick "d['asked_for']")" accessibility
check "macOS shows its dialog" "$(opens)" 1
row kTCCServiceAccessibility; shut
check "then for the pictures" "$("$program" call check_permissions '{"prompt":true}' | pick "d['asked_for']")" screen_recording
check "macOS shows its dialog for them too" "$(opens)" 1
shut
both
check "given back to the same process" "$(state)" "[True, True, [], False]"

pkill -x blood-drive; tccutil reset Accessibility $id > /dev/null; tccutil reset ScreenCapture $id > /dev/null; sleep 1; shut
check "missing at the start" "$(state)" "[False, False, ['accessibility', 'screen_recording'], False]"
check "health_report says so" "$("$program" call health_report | pick "[d['overall']] + [c['name'] for c in d['checks'] if c['status'] == 'fail']")" "['degraded', 'tcc_accessibility', 'tcc_screen_recording', 'ax_capability', 'screen_capture_capability']"
check "an agent gets a refusal for prompt" "$(agent '{"prompt":true}' | pick "[d['result']['isError'], d['result']['structuredContent']['code']]")" "[True, 'os_permission_prompt_requires_trusted_host']"
check "no dialog is open until now" "$(none_comes)" 0
check "the front app stayed" "$(front)" "$before"

check "the person's command asks for Accessibility first" "$("$program" call check_permissions '{"prompt":true}' | pick "[d['asked_for'], d['direct_capture_status']]")" "['accessibility', 'blocked_by_screen_recording']"
check "macOS shows its dialog" "$(opens)" 1
row kTCCServiceAccessibility; shut
check "one is given while the app runs, which started without it" "$(state)" "[True, False, ['screen_recording'], True]"
check "the same command then asks for the pictures" "$("$program" call check_permissions '{"prompt":true}' | pick "d['asked_for']")" screen_recording
check "macOS shows its dialog again" "$(opens)" 1
row kTCCServiceScreenCapture; shut
check "health_report names the next step" "$("$program" call health_report '{"include":["tcc_accessibility"]}' | pick "[c['hint'].startswith('Run pkill -x blood-drive') for c in d['checks'] if c['name'] == 'tcc_accessibility'][0]")" True
pkill -x blood-drive; sleep 0.5
check "the app that opens after that has both" "$(state)" "[True, True, [], False]"
target=$("$program" call list_windows '{}' | pick "next(json.dumps({'pid': w['pid'], 'window_id': w['window_id']}) for w in d['windows'] if w['app_name'] == 'Finder' and w['bounds']['height'] < 760)")
check "and it can read a window" "$("$program" call get_window_state "$target" | pick "d['element_count'] > 20")" True

# The same code with another name, started by this shell, answers about the login of this shell.
pkill -x blood-drive; export BLOOD_DRIVE_HOME=/tmp/blood-drive-shell
cp "$program" /tmp/not-the-app; codesign --force --sign - --identifier not.the.app /tmp/not-the-app 2>/dev/null
/tmp/not-the-app serve & sleep 1
check "a copy that a shell started does not claim to be the app" "$("$program" call check_permissions | pick "[d['source']['attribution'], d['source']['bundle_id'], 'not those of the Blood Drive app' in d['source']['note']]")" "['caller', None, True]"
check "health_report says so too" "$("$program" call health_report '{"include":["bundle_identity"]}' | pick "[c['status'] for c in d['checks'] if c['name'] == 'bundle_identity'][0]")" fail
kill %1; wait 2>/dev/null; unset BLOOD_DRIVE_HOME; rm -f /tmp/not-the-app
root sqlite3 -cmd ".timeout 30000" "$db" "DELETE FROM access WHERE client LIKE '%/tmp/not-the-app'"
exit $bad
