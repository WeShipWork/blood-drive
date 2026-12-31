# Proves what check_for_update says for each answer of a release server, and that it sends nothing about the person. It asks
# only a server on the test machine. Run it after a change to driver/mac/fetch.blood: ./drive vm run tests/vm/updates.sh
set -u
case "$(sysctl -n hw.model)" in VirtualMac*) ;; *) echo "refused: this is not a virtual machine"; exit 2 ;; esac
program="/Applications/Blood Drive.app/Contents/MacOS/blood-drive"
version=$("$program" version | cut -d " " -f 2)
work=$(mktemp -d /tmp/blood-drive-updates.XXXXXX)
bad=0
check() { if [ "$2" = "$3" ]; then echo "pass  $1"; else echo "FAIL  $1: got $2, wanted $3"; bad=1; fi; }
pick() { ~/drive/drive-tools json-pick "$1"; }
# Each address needs a fresh app, because only the person who starts the app can set it.
ask() { pkill -x blood-drive; sleep 0.3; BLOOD_DRIVE_RELEASES="$1" "$program" call check_for_update; }
short="[d['status'], d.get('code'), d['update_available'], d['latest_version']]"

openssl req -x509 -newkey rsa:2048 -nodes -days 30 -subj /CN=127.0.0.1 -addext subjectAltName=IP:127.0.0.1 -addext extendedKeyUsage=serverAuth -keyout "$work/key" -out "$work/cert" 2>/dev/null
~/drive/drive-tools releases-serve "$work/log" "$work/cert" "$work/key" "$version" > "$work/ready" & server=$!
root() { echo lume | sudo -S -p '' "$@"; }
# In this order. The trust stays, and works, when only the certificate is deleted, and dump-trust-settings does not show it then.
untrust() { root security remove-trusted-cert -d "$work/cert" 2>/dev/null; root security delete-certificate -c 127.0.0.1 /Library/Keychains/System.keychain 2>/dev/null; }
trusted() { root security trust-settings-export -d "$work/trust" > /dev/null; root plutil -p "$work/trust" | grep -c issuerName; }
gate=$(route -n get default | awk '/gateway/ {print $2}')
trap '[ -n "$(route -n get default 2>/dev/null)" ] || root route add default "$gate"; untrust; kill $server; pkill -x blood-drive; pkill -f "blood-drive serve"; rm -rf "$work"' EXIT
while [ ! -s "$work/ready" ]; do sleep 0.1; done
touch "$work/log"
at=http://127.0.0.1:8767

pkill -x blood-drive; sleep 0.3; BLOOD_DRIVE_RELEASES="$at/newer" "$program" call check_permissions > /dev/null; sleep 4
check "the app asks nobody on its own" "$(wc -l < "$work/log" | tr -d ' ')" 0

check "no release" "$(ask $at/none | pick "$short")" "['no_release', 'no_release', False, None]"
check "a newer release with an installer" "$(ask $at/newer | pick "$short + [d['install_command'], d['release_notes_url']]")" "['update_available', None, True, '99.0.0', 'curl -fsSL https://github.com/WeShipWork/blood-drive/releases/download/v99.0.0/install.sh | sh', 'https://github.com/WeShipWork/blood-drive/releases/tag/v99.0.0']"
check "a newer release without an installer" "$(ask $at/page_only | pick "$short + [d['install_command']]")" "['update_available', None, True, '99.0.0', None]"
check "the same release" "$(ask $at/same | pick "$short")" "['up_to_date', None, False, '$version']"
check "an older release" "$(ask $at/older | pick "$short")" "['up_to_date', None, False, '0.0.9']"
for one in broken login shell; do check "an answer that is no release: $one" "$(ask $at/$one | pick "$short + [d['install_command']]")" "['unknown', 'unreadable_answer', False, None, None]"; done
check "too many questions" "$(ask $at/limit | pick "$short")" "['unknown', 'rate_limited', False, None]"
check "an error of the server" "$(ask $at/error | pick "$short")" "['unknown', 'server_error', False, None]"
check "an answer without an end" "$(ask $at/endless | pick "$short")" "['unknown', 'unreadable_answer', False, None]"
began=$(date +%s)
check "a slow server" "$(ask $at/slow | pick "$short")" "['unknown', 'update_check_timed_out', False, None]"
check "it waits no longer than 9 seconds" "$(($(date +%s) - began < 10))" 1
check "nobody listens there" "$(ask http://127.0.0.1:1/ | pick "$short")" "['unknown', 'network_unavailable', False, None]"
check "an address without encryption" "$(ask http://example.invalid/ | pick "$short")" "['unknown', 'address_refused', False, None]"
lines=$(wc -l < "$work/log")
check "an address that only looks like this computer" "$(ask http://127.0.0.1:x@localhost:8767/newer | pick "$short")" "['unknown', 'address_refused', False, None]"
check "it got no question" "$(($(wc -l < "$work/log") - lines))" 0
check "a server that sends us on to an address without encryption" "$(ask $at/moved | pick "$short")" "['unknown', 'address_refused', False, None]"

lines=$(wc -l < "$work/log")
check "a certificate that nobody trusts" "$(ask https://127.0.0.1:8768/newer | pick "$short")" "['unknown', 'certificate_refused', False, None]"
check "that server did not even get the question" "$(($(wc -l < "$work/log") - lines))" 0
check "the server itself works" "$(curl -sk https://127.0.0.1:8768/same | pick "d['tag_name']")" "v$version"
# The same server, once this machine trusts its certificate.
before=$(trusted)
root security add-trusted-cert -d -r trustRoot -p ssl -k /Library/Keychains/System.keychain "$work/cert"
check "a certificate that this machine trusts" "$(ask https://127.0.0.1:8768/newer | pick "$short")" "['update_available', None, True, '99.0.0']"
untrust
check "that trust is gone again" "$(trusted)" "$before"
check "that certificate is refused again" "$(ask https://127.0.0.1:8768/newer | pick "$short")" "['unknown', 'certificate_refused', False, None]"

# Everything that a request says. The connection header and the encodings are those of macOS.
check "a request says nothing about the person" "$(head -1 "$work/log" | pick "sorted(d['headers'].items())")" "[('Accept', 'application/vnd.github+json'), ('Accept-Encoding', 'gzip, deflate'), ('Accept-Language', 'en'), ('Connection', 'keep-alive'), ('Host', '127.0.0.1:8767'), ('User-Agent', 'blood-drive')]"

# The real address, in a program that macOS keeps off the network: the question cannot leave the machine.
pkill -x blood-drive; export BLOOD_DRIVE_HOME="$work/home"; mkdir "$BLOOD_DRIVE_HOME"
sandbox-exec -p '(version 1)(allow default)(deny network-outbound (remote ip))(deny network-outbound (literal "/private/var/run/mDNSResponder"))' "$program" serve & sleep 1
check "no network" "$("$program" call check_for_update | pick "$short")" "['unknown', 'network_unavailable', False, None]"
pkill -f "blood-drive serve"; unset BLOOD_DRIVE_HOME

# Last, because macOS needs some seconds to find its network again. This address belongs to nobody, and without a way out of
# this network macOS does not even try. The way back is safe: SSH comes from the same network.
pkill -x blood-drive; sleep 0.3
root route delete default > /dev/null
check "a computer that is offline" "$(BLOOD_DRIVE_RELEASES=https://192.0.2.1/ "$program" call check_for_update | pick "$short")" "['unknown', 'network_unavailable', False, None]"
root route add default "$gate" > /dev/null
check "the network is back" "$(route -n get default | awk '/gateway/ {print $2}')" "$gate"
exit $bad
