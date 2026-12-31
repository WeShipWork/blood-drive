#!/bin/sh
# Prints the licenses of all code in the program. They ask that their text goes with it.
set -eu
cd "$(dirname "$0")/../.."
part() { printf '\n==== %s\n\n' "$1"; shift; cat "$@"; }
part "Blood Drive" LICENSE
part "Blood: the standard library in this program, https://github.com/anomalyco/blood" driver/app/licenses/blood.txt
part "Psychoscript: the engine of run_script, changed, https://github.com/anomalyco/psychoscript" driver/script/psychoscript/LICENSE driver/script/psychoscript/LICENSE-UNICODE
part "The regex package of Blood" driver/script/regex/LICENSE
part "Cua Driver: some sequences of system calls come from it, https://github.com/trycua/cua" driver/app/licenses/cua.txt
