# Links the Windows program without Visual Studio: the import libraries of MinGW-w64 name what each DLL of Windows has, and start.c
# adds what the C runtime of Microsoft adds. tests/windows/machine.py builds it.
FROM debian:trixie-slim@sha256:faa19aad47c2bab02ff384beff2e98af8a452d6a089015a639b502e123d48979
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends ca-certificates curl git clang lld mingw-w64-ucrt64-dev && rm -rf /var/lib/apt/lists/*

ARG BLOOD=0.0.30
RUN set -eu; cd /tmp; \
    case $(uname -m) in \
      aarch64) cpu=arm64; blood=db755c912a1de54152ba1cb7bebcc0cf7266356416df4f29e650df3bae96a387;; \
      x86_64) cpu=x86_64; blood=634709a5df3dcea0b6922ad6d48c426cfe92987f1457c4a13e678ab4915cf1ab;; \
    esac; \
    curl -fsSLO "https://github.com/anomalyco/blood/releases/download/v$BLOOD/blood-$BLOOD-linux-$cpu.tar.gz"; \
    echo "$blood  blood-$BLOOD-linux-$cpu.tar.gz" | sha256sum -c -; \
    mkdir /opt/blood; tar -xzf "blood-$BLOOD-linux-$cpu.tar.gz" -C /opt/blood; rm "blood-$BLOOD-linux-$cpu.tar.gz"; chmod -R a+rX /opt/blood

# The linker asks for three more libraries by name, and nothing in them is used.
COPY start.c /opt/winlib/start.c
RUN set -eu; cd /opt/winlib; \
    for one in /usr/x86_64-w64-mingw32ucrt/lib/lib*.a; do name=$(basename "$one" .a); ln -s "$one" "${name#lib}.lib"; done; \
    rm -f msvcrt.lib vcruntime.lib oldnames.lib legacy_stdio_definitions.lib; \
    clang --target=x86_64-pc-windows-msvc -O1 -c start.c -o start.obj; \
    echo 'void nothing(void) {}' > nothing.c; clang --target=x86_64-pc-windows-msvc -c nothing.c -o nothing.obj; \
    lld-link -lib -out:msvcrt.lib start.obj; \
    for name in vcruntime oldnames legacy_stdio_definitions; do lld-link -lib -out:$name.lib nothing.obj; done; \
    rm nothing.c nothing.obj

RUN useradd --create-home --uid 1000 drive
USER drive
ENV PATH=/opt/blood:/usr/local/bin:/usr/bin:/bin LANG=C.UTF-8 BLOOD_TOOLCHAIN_AUTO=0 LIB=/opt/winlib
WORKDIR /home/drive
CMD ["sleep", "infinity"]
