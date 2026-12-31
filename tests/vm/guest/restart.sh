# Restarts the machine with an open desktop. macOS notes a locked screen at the shutdown, and the automatic login then
# comes back locked. So this takes the note away and restarts without the shutdown of the session, which would write it again.
echo lume | sudo -S -p '' sh -c '
  defaults delete /Library/Preferences/com.apple.loginwindow autoLoginUserScreenLocked 2>/dev/null
  killall cfprefsd
  sync
  reboot -q'
