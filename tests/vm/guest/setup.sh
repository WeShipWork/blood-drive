#!/bin/sh
# Prepares a test machine: permissions for the two apps only, Cua Driver without telemetry, and a desktop that stays awake.
set -eu
case "$(/usr/sbin/sysctl -n hw.model)" in VirtualMac*) ;; *) echo "refused: this is not a virtual machine"; exit 2 ;; esac
root() { echo lume | sudo -S -p '' "$@"; }

root pmset -a sleep 0 displaysleep 0 disksleep 0
defaults -currentHost write com.apple.screensaver idleTime -int 0
root defaults write /Library/Preferences/com.apple.SoftwareUpdate AutomaticCheckEnabled -bool false

launchctl setenv CUA_DRIVER_RS_TELEMETRY_ENABLED 0
export CUA_DRIVER_RS_TELEMETRY_ENABLED=0
rsync -a --delete cua/ /Applications/CuaDriver.app/
/Applications/CuaDriver.app/Contents/MacOS/cua-driver telemetry disable
# The vision add-on of Cua Driver, so that parse_visual_regions runs beside it as a person can have it. Its installer checks the
# signature of the publisher and the hash of the archive.
cua_vision=0.2.1
/Applications/CuaDriver.app/Contents/MacOS/cua-driver perception status 2>/dev/null | grep -q "^cua-perception $cua_vision " || /Applications/CuaDriver.app/Contents/MacOS/cua-driver perception install "$cua_vision"

# The rows name the two apps and nothing else, so a tool that works proves that its app holds the permission.
# macOS adds the code requirement of the app to its row on the first use; install.sh makes one that later builds meet.
db="/Library/Application Support/com.apple.TCC/TCC.db"
sql="BEGIN IMMEDIATE; DELETE FROM access WHERE service IN ('kTCCServiceAccessibility','kTCCServiceScreenCapture','kTCCServicePostEvent','kTCCServiceListenEvent');"
for app in work.weship.blood-drive com.trycua.driver; do
  for service in kTCCServiceAccessibility kTCCServiceScreenCapture; do
    sql="$sql INSERT INTO access(service,client,client_type,auth_value,auth_reason,auth_version,csreq,flags,indirect_object_identifier_type,indirect_object_identifier,indirect_object_code_identity,last_modified) VALUES('$service','$app',0,2,2,1,NULL,0,0,'UNUSED',NULL,strftime('%s','now'));"
  done
done
root sqlite3 -cmd ".timeout 30000" "$db" "$sql COMMIT;"
root killall tccd || true

# macOS asks again and again whether an app may take pictures without its own picker. A late date stops that.
folder="$HOME/Library/Group Containers/group.com.apple.replayd"
mkdir -p "$folder"
/usr/bin/python3 - "$folder/ScreenCaptureApprovals.plist" work.weship.blood-drive com.trycua.driver <<'P'
import datetime, plistlib, sys
late = datetime.datetime(3024, 1, 1)
row = {"kScreenCaptureAlertableUsageCount": 0, "kScreenCaptureApprovalLastAlerted": late, "kScreenCaptureApprovalLastUsed": late, "kScreenCapturePrivacyHintDate": late, "kScreenCapturePrivacyHintPolicy": 2592000}
with open(sys.argv[1], "wb") as f:
    plistlib.dump({name: row for name in sys.argv[2:]}, f, fmt=plistlib.FMT_BINARY)
P
killall replayd 2>/dev/null || true
sync
root sqlite3 "$db" "SELECT service, client FROM access WHERE service IN ('kTCCServiceAccessibility','kTCCServiceScreenCapture')"
echo "ready"
