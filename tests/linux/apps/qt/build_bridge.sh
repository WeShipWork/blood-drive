#!/bin/sh
# Builds the minimal Qt 6 C++ ABI bridge (`vendor/lib/libqt6bridge.a`) on Linux.
set -eu

here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
out_dir="$here/vendor/lib"
mkdir -p "$out_dir"

CXX="${CXX:-clang++}"
AR="${AR:-ar}"

if command -v pkg-config >/dev/null 2>&1 && pkg-config --exists Qt6Widgets; then
    QT_CFLAGS=$(pkg-config --cflags Qt6Widgets)
else
    arch=$(uname -m)
    case "$arch" in
        x86_64) multi="x86_64-linux-gnu" ;;
        aarch64|arm64) multi="aarch64-linux-gnu" ;;
        *) multi="$arch-linux-gnu" ;;
    esac
    if [ -d "/usr/include/$multi/qt6" ]; then
        qt_inc="/usr/include/$multi/qt6"
    elif [ -d "/usr/include/qt6" ]; then
        qt_inc="/usr/include/qt6"
    else
        echo "cannot locate Qt 6 headers (install qt6-base-dev / qt6-qtbase-devel)" >&2
        exit 1
    fi
    QT_CFLAGS="-I$qt_inc -I$qt_inc/QtWidgets -I$qt_inc/QtGui -I$qt_inc/QtCore"
fi

# shellcheck disable=SC2086
"$CXX" -std=c++17 -fPIC -O2 $QT_CFLAGS -c "$here/qt6_bridge.cpp" -o "$out_dir/qt6_bridge.o"
"$AR" rcs "$out_dir/libqt6bridge.a" "$out_dir/qt6_bridge.o"
rm -f "$out_dir/qt6_bridge.o"
