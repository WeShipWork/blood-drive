# Proves what check_permissions and health_report say when macOS gives no picture although the permission is on, and when the disk
# is full. Run it after a change to driver/mac/health.blood or to probe_picture: ./drive vm run tests/vm/health_states.sh
# It stops replayd, the program of macOS that takes pictures, and lets it go on at the end.
set -u
case "$(sysctl -n hw.model)" in VirtualMac*) ;; *) echo "refused: this is not a virtual machine"; exit 2 ;; esac
program="/Applications/Blood Drive.app/Contents/MacOS/blood-drive"
folder="$HOME/Library/Application Support/Blood Drive"
disk=/private/tmp/blood-drive-disk
bad=0
check() { if [ "$2" = "$3" ]; then echo "pass  $1"; else echo "FAIL  $1: got $2, wanted $3"; bad=1; fi; }
pick() { ~/drive/drive-tools json-pick "$1"; }
one() { pick "[d['overall']] + [[c['status'], bool(c.get('hint'))] for c in d['checks'] if c['name'] == '$1'][0]"; }
prompt() { "$program" call check_permissions '{"prompt":true}' | pick "[d['direct_capture_status'], d['screen_recording_capturable'], (d['direct_capture_error'] or {}).get('code'), d.get('direct_capture_verification') is not None]"; }
restore() {
  pkill -CONT -x replayd; pkill -x blood-drive; sleep 0.5
  hdiutil detach -quiet -force "$disk" 2>/dev/null
  rm -f "$disk.dmg" "$folder/picture-proof.json"
}
trap restore EXIT

pkill -x blood-drive; sleep 0.5
check "a picture works" "$(prompt)" "['ready', True, None, True]"
check "health_report agrees" "$("$program" call health_report | one screen_capture_capability)" "['ok', 'pass', False]"

pkill -STOP -x replayd
began=$(date +%s)
check "macOS holds the picture back: health_report" "$("$program" call health_report | one screen_capture_capability)" "['degraded', 'fail', True]"
check "macOS holds the picture back: check_permissions" "$(prompt)" "['timed_out', None, 'direct_capture_probe_timed_out', False]"
check "each waits about 10 seconds" "$(($(date +%s) - began < 30))" 1
check "health_report then takes no more pictures" "$("$program" call health_report | one screen_capture_capability)" "['ok', 'skip', True]"
pkill -CONT -x replayd
check "a picture works again" "$(prompt)" "['ready', True, None, True]"

# The folder of Blood Drive on a small disk of its own.
pkill -x blood-drive; sleep 0.5
hdiutil create -quiet -size 40m -fs HFS+ -volname drive "$disk.dmg" && hdiutil attach -quiet -nobrowse -mountpoint "$disk" "$disk.dmg"
export BLOOD_DRIVE_HOME="$disk"
check "a disk that is almost full" "$("$program" call health_report | one disk_space)" "['degraded', 'fail', True]"
check "the free space is a number" "$("$program" call health_report '{"include":["disk_space"]}' | pick "0 < [c['data']['free_bytes'] for c in d['checks'] if c['name'] == 'disk_space'][0] < 45000000")" True
exit $bad
