# Gives the machine back after tests/vm/installer.py. That test copies this file to ~/drive/undo.sh before it changes anything, and
# guest/install.sh runs it when the test had no time to do so. Each step works also when there is nothing to undo.
cd "$HOME/drive"
root() { echo lume | sudo -S -p '' "$@"; }
pkill -KILL -x blood-drive
pkill -x "System Settings"
root chmod 775 /Applications
security list-keychains -d user -s "$HOME/Library/Keychains/login.keychain-db"
security delete-keychain /tmp/bd-installer/sign.keychain-db 2>/dev/null
hdiutil detach -quiet -force /tmp/bd-installer/disk 2>/dev/null
if id bdguest >/dev/null 2>&1; then root dscl . -delete /Users/bdguest; fi
root rm -rf /private/tmp/bd-guest /private/tmp/bd-installer
root rm -rf "/Applications/Blood Drive.app" "$HOME/Applications/Blood Drive.app"
rmdir "$HOME/Applications" 2>/dev/null
rm -f "$HOME/.local/bin/blood-drive" installed
rmdir "$HOME/.local/bin" "$HOME/.local" 2>/dev/null
if [ -d kept-settings ]; then
  rm -rf "$HOME/Library/Application Support/Blood Drive"
  mv kept-settings "$HOME/Library/Application Support/Blood Drive"
fi
if grep -q '^# Blood Drive$' "$HOME/.zshrc" 2>/dev/null; then rm "$HOME/.zshrc"; fi
root find /Applications -maxdepth 1 -name '.blood-drive.*' -exec rm -rf {} +
# The same rows as in guest/setup.sh.
sql="BEGIN IMMEDIATE; DELETE FROM access WHERE client='work.weship.blood-drive';"
for service in kTCCServiceAccessibility kTCCServiceScreenCapture; do
  sql="$sql INSERT INTO access(service,client,client_type,auth_value,auth_reason,auth_version,csreq,flags,indirect_object_identifier_type,indirect_object_identifier,indirect_object_code_identity,last_modified) VALUES('$service','work.weship.blood-drive',0,2,2,1,NULL,0,0,'UNUSED',NULL,strftime('%s','now'));"
done
root sqlite3 -cmd ".timeout 30000" "/Library/Application Support/com.apple.TCC/TCC.db" "$sql COMMIT;"
root killall tccd
rm -f undo.sh
