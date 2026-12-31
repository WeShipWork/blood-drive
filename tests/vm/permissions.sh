# Proves that the app, and not the program that starts it, holds the permissions, and that its death is not silent. Run it after a change to
# driver/main.blood or driver/app: ./drive vm run tests/vm/permissions.sh
set -u
case "$(sysctl -n hw.model)" in VirtualMac*) ;; *) echo "refused: this is not a virtual machine"; exit 2 ;; esac
app="/Applications/Blood Drive.app"
program="$app/Contents/MacOS/blood-drive"
bad=0
check() { if [ "$2" = "$3" ]; then echo "pass  $1"; else echo "FAIL  $1: got $2, wanted $3"; bad=1; fi; }
pick() { ~/drive/drive-tools json-pick "$1"; }
front() { lsappinfo info -only bundleid "$(lsappinfo front)"; }

pkill -x blood-drive; sleep 0.5
open -a Finder /Applications; sleep 2
before=$(front)

# The same code with another name, started by this shell, is not the app that the person allowed.
export BLOOD_DRIVE_HOME=/tmp/blood-drive-shell
cp "$program" /tmp/not-the-app; codesign --force --sign - --identifier not.the.app /tmp/not-the-app 2>/dev/null
/tmp/not-the-app serve & sleep 1
target=$("$program" call list_windows '{}' | pick "next(json.dumps({'pid': w['pid'], 'window_id': w['window_id']}) for w in d['windows'] if w['app_name'] == 'Finder' and w['bounds']['height'] < 760)")
check "another program with the same code has no permission" "$("$program" call get_window_state "$target" | grep -c permission_denied)" 1
kill %1; wait 2>/dev/null; unset BLOOD_DRIVE_HOME; rm -f /tmp/not-the-app

{
  echo '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}'
  echo "{\"jsonrpc\":\"2.0\",\"id\":2,\"method\":\"tools/call\",\"params\":{\"name\":\"get_window_state\",\"arguments\":$target}}"
  sleep 6
} | "$program" mcp --full | tail -1 > /tmp/reply.json
check "the app reads controls" "$(pick "d['result']['structuredContent'].get('element_count', 0) > 20" < /tmp/reply.json)" True
check "the app takes pictures" "$(pick "any(c['type'] == 'image' for c in d['result']['content'])" < /tmp/reply.json)" True
server=$(pgrep -xo blood-drive)
check "launchd is its parent" "$(ps -o ppid= -p "$server" | tr -d ' ')" 1
check "it answers for itself" "$(echo lume | sudo -S -p '' launchctl procinfo "$server" 2>/dev/null | grep -c "responsible path = $program")" 1
check "it has no Dock icon" "$(lsappinfo info -only ApplicationType work.weship.blood-drive | grep -c UIElement)" 1
check "the front app stayed" "$(front)" "$before"

# When the app dies, the command that an agent holds must end too. Otherwise the agent waits for an answer that never comes.
sleep 60 | "$program" mcp --full > /dev/null 2>&1 & agent=$!
sleep 1; pkill -9 -xo blood-drive
( sleep 5; kill -9 $agent 2>/dev/null ) &
wait $agent; check "the agent's command ends with the app" $? 1
exit $bad
