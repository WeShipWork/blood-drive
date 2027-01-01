# The Linux test machine for COSMIC, which Debian does not have: the same toolkits and drivers as ../image, on Fedora.
# COSMIC draws into a window of Sway without a screen, so it needs no graphics card, and Sway holds the mouse and the keyboard of the person.
FROM fedora:44@sha256:15da97ed9aa94dd3d92c3925eb89520f6c80e07ea7ee24cba848d1f8b6912b3e

RUN dnf install -y --setopt=install_weak_deps=False --nodocs \
    cosmic-comp xdg-desktop-portal xdg-desktop-portal-cosmic sway wayland-utils wl-clipboard \
    procps-ng psmisc hostname iproute git-core unzip \
    xorg-x11-server-Xvfb xorg-x11-server-Xwayland xwininfo xprop xrdb xinput xdotool wmctrl \
    dbus-daemon dbus-x11 at-spi2-core gsettings-desktop-schemas \
    gtk3 gtk3-devel gtk4 gtk4-devel webkit2gtk4.1 webkit2gtk4.1-devel libX11-devel qt6-qtbase-devel qt6-qtwayland pkgconf-pkg-config gcc-c++ \
    dejavu-sans-fonts google-noto-color-emoji-fonts wqy-microhei-fonts adwaita-icon-theme librsvg2 \
    chromium xterm mesa-dri-drivers mesa-libEGL mesa-libgbm \
    clang lld musl-devel musl-libc-static \
 && dnf clean all \
 && setcap -r /usr/bin/sway

# The same releases as in ../image, for the processor of the computer that runs Docker. A file with another content stops the build.
# The add-on of Cua Driver comes as there: its release has an archive for x86_64 only.
ARG BLOOD=0.0.30
ARG CUA=0.90.0
ARG CUA_ADDON=0.2.1
ARG ELECTRON=45.8.2
RUN set -eu; cd /tmp; \
    case $(uname -m) in \
      aarch64) cpu=arm64; app=arm64; blood=db755c912a1de54152ba1cb7bebcc0cf7266356416df4f29e650df3bae96a387; cua=4bd6947012dba2bb838f978f868078c470ed7e1eb3cd49129dbad2781422432a; electron=95495383472fad0dd0ad369db46ec53b59ec74b47ce44efc3f67011b8b31eecc; addon=;; \
      x86_64) cpu=x86_64; app=x64; blood=634709a5df3dcea0b6922ad6d48c426cfe92987f1457c4a13e678ab4915cf1ab; cua=da9faad6ae6d2feaa9706752774f1c12fdaefb11923d1857a89faed4c2fa83e1; electron=fac4e412c83c71d4fe78c098aba46486db84e76e7511bce28dfe914ee2c737a3; addon=b4d76b626df9ce1a48b8036f7313412525295d0cb818d82ecbe3d9cca5fd1d08;; \
    esac; \
    curl -fsSLO "https://github.com/anomalyco/blood/releases/download/v$BLOOD/blood-$BLOOD-linux-$cpu.tar.gz"; \
    curl -fsSLO "https://github.com/trycua/cua/releases/download/cua-driver-rs-v$CUA/cua-driver-rs-$CUA-linux-$cpu.tar.gz"; \
    curl -fsSLO "https://github.com/electron/electron/releases/download/v$ELECTRON/electron-v$ELECTRON-linux-$app.zip"; \
    printf '%s  %s\n%s  %s\n%s  %s\n' \
      $blood "blood-$BLOOD-linux-$cpu.tar.gz" \
      $cua "cua-driver-rs-$CUA-linux-$cpu.tar.gz" \
      $electron "electron-v$ELECTRON-linux-$app.zip" | sha256sum -c -; \
    mkdir /opt/blood /opt/cua; \
    tar -xzf "blood-$BLOOD-linux-$cpu.tar.gz" -C /opt/blood; \
    tar -xzf "cua-driver-rs-$CUA-linux-$cpu.tar.gz" -C /opt/cua; \
    unzip -q "electron-v$ELECTRON-linux-$app.zip" -d /opt/electron; \
    rm "blood-$BLOOD-linux-$cpu.tar.gz" "cua-driver-rs-$CUA-linux-$cpu.tar.gz" "electron-v$ELECTRON-linux-$app.zip" /opt/electron/resources/default_app.asar; \
    install -d -o 1000 /opt/electron/resources/app; \
    mkdir /opt/cua-addon; \
    if [ -n "$addon" ]; then \
      curl -fsSLO "https://github.com/trycua/cua/releases/download/cua-perception-v$CUA_ADDON/cua-perception-$CUA_ADDON-$(uname -m)-unknown-linux-gnu.tar.gz"; \
      echo "$addon  cua-perception-$CUA_ADDON-$(uname -m)-unknown-linux-gnu.tar.gz" | sha256sum -c -; \
      CUA_DRIVER_RS_HOME=/opt/cua-addon CUA_DRIVER_RS_TELEMETRY_ENABLED=0 CUA_DRIVER_RS_UPDATE_CHECK=false /opt/cua/*/cua-driver perception install --local "cua-perception-$CUA_ADDON-$(uname -m)-unknown-linux-gnu.tar.gz"; \
      rm "cua-perception-$CUA_ADDON-$(uname -m)-unknown-linux-gnu.tar.gz"; \
    fi; \
    chmod -R a+rX /opt/blood /opt/cua /opt/cua-addon /opt/electron; \
    /opt/blood/blood --version; ls /opt/cua/*/cua-driver /opt/cua-addon

# What the tests of recordings, of password prompts and of the lock screen use. swaylock speaks the same protocol as the lock screen of COSMIC.
RUN dnf install -y --setopt=install_weak_deps=False --nodocs ffmpeg-free tesseract swaylock wofi zenity pinentry-qt && dnf clean all
# The test cases know Chromium by the name of its desktop file on Debian.
RUN mv /usr/share/applications/chromium-browser.desktop /usr/share/applications/chromium.desktop

RUN useradd --create-home --uid 1000 drive && mkdir -p /tmp/.X11-unix && chmod 1777 /tmp/.X11-unix
USER drive
ENV PATH=/opt/blood:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin LANG=C.UTF-8 BLOOD_TOOLCHAIN_AUTO=0
WORKDIR /home/drive
CMD ["sleep", "infinity"]
