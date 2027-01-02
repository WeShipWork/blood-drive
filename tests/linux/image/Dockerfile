# The Linux test machine: a desktop without a screen, the toolkits of the test apps, Blood, and Cua Driver to compare with.
# ./drive linux builds it. The name of the image holds a mark of this folder, so a change makes a new image.
FROM debian:trixie-slim@sha256:faa19aad47c2bab02ff384beff2e98af8a452d6a089015a639b502e123d48979

# Blood Drive is built for both processors here, so the parts for the other one come too.
RUN other=$([ "$(dpkg --print-architecture)" = amd64 ] && echo arm64 || echo amd64); dpkg --add-architecture $other && apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    ca-certificates curl procps \
    xvfb xserver-xorg-core xserver-xorg-video-dummy x11-utils x11-xserver-utils xinput xdotool wmctrl \
    xfwm4 openbox mutter kwin-x11 \
    dbus dbus-x11 at-spi2-core gsettings-desktop-schemas \
    libgtk-3-dev libgtk-4-dev libwebkit2gtk-4.1-dev libx11-dev qt6-base-dev pkg-config g++ \
    fonts-dejavu-core fonts-noto-color-emoji fonts-wqy-microhei adwaita-icon-theme librsvg2-common \
    chromium xterm ffmpeg \
    sway labwc wayland-utils qt6-wayland grim wl-clipboard xdg-desktop-portal xdg-desktop-portal-wlr \
    clang lld musl-dev musl-dev:$other \
 && rm -rf /var/lib/apt/lists/*

# The archives are the public releases for the processor of the computer that runs Docker. A file with another content stops the build.
# Cua Driver reads pictures with an add-on, which a person installs with `cua-driver perception install`. Its release 0.2.1 has an
# archive for Linux on x86_64 only, so on aarch64 Cua Driver stays without it. The command installs the archive into /opt/cua-addon,
# and the Linux harness gives it to Cua Driver in each case that needs the add-on.
ARG BLOOD=0.0.30
ARG CUA=0.90.0
ARG CUA_ADDON=0.2.1
RUN set -eu; cd /tmp; \
    case $(uname -m) in \
      aarch64) cpu=arm64; blood=db755c912a1de54152ba1cb7bebcc0cf7266356416df4f29e650df3bae96a387; cua=4bd6947012dba2bb838f978f868078c470ed7e1eb3cd49129dbad2781422432a; addon=;; \
      x86_64) cpu=x86_64; blood=634709a5df3dcea0b6922ad6d48c426cfe92987f1457c4a13e678ab4915cf1ab; cua=da9faad6ae6d2feaa9706752774f1c12fdaefb11923d1857a89faed4c2fa83e1; addon=b4d76b626df9ce1a48b8036f7313412525295d0cb818d82ecbe3d9cca5fd1d08;; \
    esac; \
    curl -fsSLO "https://github.com/anomalyco/blood/releases/download/v$BLOOD/blood-$BLOOD-linux-$cpu.tar.gz"; \
    curl -fsSLO "https://github.com/trycua/cua/releases/download/cua-driver-rs-v$CUA/cua-driver-rs-$CUA-linux-$cpu.tar.gz"; \
    printf '%s  %s\n%s  %s\n' \
      $blood "blood-$BLOOD-linux-$cpu.tar.gz" \
      $cua "cua-driver-rs-$CUA-linux-$cpu.tar.gz" | sha256sum -c -; \
    mkdir /opt/blood /opt/cua; \
    tar -xzf "blood-$BLOOD-linux-$cpu.tar.gz" -C /opt/blood; \
    tar -xzf "cua-driver-rs-$CUA-linux-$cpu.tar.gz" -C /opt/cua; \
    rm "blood-$BLOOD-linux-$cpu.tar.gz" "cua-driver-rs-$CUA-linux-$cpu.tar.gz"; \
    mkdir /opt/cua-addon; \
    if [ -n "$addon" ]; then \
      curl -fsSLO "https://github.com/trycua/cua/releases/download/cua-perception-v$CUA_ADDON/cua-perception-$CUA_ADDON-$(uname -m)-unknown-linux-gnu.tar.gz"; \
      echo "$addon  cua-perception-$CUA_ADDON-$(uname -m)-unknown-linux-gnu.tar.gz" | sha256sum -c -; \
      CUA_DRIVER_RS_HOME=/opt/cua-addon CUA_DRIVER_RS_TELEMETRY_ENABLED=0 CUA_DRIVER_RS_UPDATE_CHECK=false /opt/cua/*/cua-driver perception install --local "cua-perception-$CUA_ADDON-$(uname -m)-unknown-linux-gnu.tar.gz"; \
      rm "cua-perception-$CUA_ADDON-$(uname -m)-unknown-linux-gnu.tar.gz"; \
    fi; \
    chmod -R a+rX /opt/blood /opt/cua /opt/cua-addon; \
    /opt/blood/blood --version; find /opt/cua /opt/cua-addon -maxdepth 3

# Blood fetches its own package `image` with git. The test of recordings reads the text in pictures with tesseract.
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends git tesseract-ocr && rm -rf /var/lib/apt/lists/*

# The programs that ask a person for a password, choose a file for an app in a sandbox, and lock the screen. Their windows are the
# real ones, and no input may reach them.
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends polkitd mate-polkit lxpolkit pinentry-gtk2 pinentry-qt pinentry-gnome3 gcr ssh-askpass xdg-desktop-portal-gtk zenity i3lock xfce4-screensaver && rm -rf /var/lib/apt/lists/*

# The same for Wayland, where they are no windows.
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends swaylock wofi && rm -rf /var/lib/apt/lists/*

# Electron from its public release for the test app of tests/apps/electron, which the Linux harness puts into resources/app.
ARG ELECTRON=45.8.2
RUN set -eu; case $(uname -m) in \
      aarch64) app=arm64; electron=95495383472fad0dd0ad369db46ec53b59ec74b47ce44efc3f67011b8b31eecc;; \
      x86_64) app=x64; electron=fac4e412c83c71d4fe78c098aba46486db84e76e7511bce28dfe914ee2c737a3;; \
    esac; \
    apt-get update; DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends unzip; rm -rf /var/lib/apt/lists/*; \
    curl -fsSL -o /tmp/electron.zip "https://github.com/electron/electron/releases/download/v$ELECTRON/electron-v$ELECTRON-linux-$app.zip"; \
    echo "$electron  /tmp/electron.zip" | sha256sum -c -; \
    unzip -q /tmp/electron.zip -d /opt/electron; rm /tmp/electron.zip /opt/electron/resources/default_app.asar; \
    install -d -o 1000 /opt/electron/resources/app; chmod -R a+rX /opt/electron

# KDE and GNOME under Wayland. KWin needs its own effects to film a display, and Breeze draws the title bars of windows of X11 and GTK.
# The lock screen of KDE needs parts of plasma-workspace. A container does not have the right that the file of KWin asks for, and without this it would not start at all.
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends kwin-wayland kwin-common kwin-style-breeze xdg-desktop-portal-kde layer-shell-qt qml6-module-org-kde-layershell plasma-workspace gnome-shell xdg-desktop-portal-gnome pipewire wireplumber libcap2-bin libglib2.0-bin && rm -rf /var/lib/apt/lists/* && setcap -r /usr/bin/kwin_wayland

# KWin looks for its graphics card with libdrm. Kernel 7.2 puts the cards vkms and vgem on the bus `faux`. The libdrm 2.4.124 of
# Debian 13 does not know that bus, and 2.4.126, the first that does, crashes when KWin asks for the cards. Only KDE loads this one
# (linux-harness session), so every other desktop keeps the libdrm of Debian.
ARG LIBDRM=2.4.127
RUN set -eu; apt-get update; DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends meson ninja-build pkg-config xz-utils; rm -rf /var/lib/apt/lists/*; cd /tmp; \
    curl -fsSLO "https://dri.freedesktop.org/libdrm/libdrm-$LIBDRM.tar.xz"; \
    echo "051aeb3e542a57621018ffc443fb088dd69b78eef0ce4808b604ce0feac9f47f  libdrm-$LIBDRM.tar.xz" | sha256sum -c -; \
    tar -xJf "libdrm-$LIBDRM.tar.xz"; cd "libdrm-$LIBDRM"; \
    CC=clang meson setup build --prefix=/opt/libdrm --libdir=lib --buildtype=release -Dintel=disabled -Dradeon=disabled -Damdgpu=disabled -Dnouveau=disabled -Dvmwgfx=disabled -Dfreedreno=disabled -Dvc4=disabled -Detnaviv=disabled -Dman-pages=disabled -Dvalgrind=disabled -Dcairo-tests=disabled -Dtests=false; \
    ninja -C build install; cd /tmp; rm -r "libdrm-$LIBDRM" "libdrm-$LIBDRM.tar.xz"; ls -l /opt/libdrm/lib

RUN useradd --create-home --uid 1000 drive && mkdir -p /tmp/.X11-unix /run/systemd/seats && chmod 1777 /tmp/.X11-unix
USER drive
ENV PATH=/opt/blood:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin LANG=C.UTF-8 BLOOD_TOOLCHAIN_AUTO=0
WORKDIR /home/drive
CMD ["sleep", "infinity"]
