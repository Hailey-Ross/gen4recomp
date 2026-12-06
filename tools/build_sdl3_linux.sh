#!/usr/bin/env bash
# Build SDL3 for the Linux app and install it in .cache/toolchains/sdl3-linux (tools/cmake/linux-x64.cmake).
# Run it on Ubuntu 22.04 (glibc 2.35, the app's floor) with SDL's build dependencies installed
# (.github/workflows/windows-release.yml, job sdl3-linux): X11, Wayland, ALSA, PulseAudio, PipeWire and udev
# support are built in and loaded at run time, so the library starts on whatever the player's desktop has.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
# shellcheck source=toolchains.lock
. "$ROOT/tools/toolchains.lock"
VER=3.4.18
NAME="SDL3-${VER}"
URL="https://github.com/libsdl-org/SDL/releases/download/release-${VER}/${NAME}.tar.gz"
PREFIX="${NP_SDL3_LINUX:-$ROOT/.cache/toolchains/sdl3-linux}"
WORK="$ROOT/.cache/sdl3-linux-build"

if [ -f "$PREFIX/.version" ] && [ "$(cat "$PREFIX/.version")" = "$VER" ]; then echo "have SDL3 $VER"; exit 0; fi
rm -rf "$WORK" "$PREFIX"
mkdir -p "$WORK"
curl -fL --retry 3 -o "$WORK/$NAME.tar.gz" "$URL"
got="$(sha256sum "$WORK/$NAME.tar.gz" | cut -d' ' -f1)"
[ "$got" = "$NP_SHA_SDL3_SRC" ] || { echo "build_sdl3_linux: sha256 mismatch: want $NP_SHA_SDL3_SRC got $got" >&2; exit 1; }
tar -xzf "$WORK/$NAME.tar.gz" -C "$WORK"
cmake -S "$WORK/$NAME" -B "$WORK/build" -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$PREFIX" \
    -DSDL_SHARED=ON -DSDL_STATIC=OFF -DSDL_TESTS=OFF -DSDL_EXAMPLES=OFF -DSDL_INSTALL_DOCS=OFF \
    -DSDL_X11=ON -DSDL_WAYLAND=ON -DSDL_ALSA=ON -DSDL_PULSEAUDIO=ON -DSDL_PIPEWIRE=ON -DSDL_HIDAPI_LIBUSB=OFF
cmake --build "$WORK/build"
cmake --install "$WORK/build"
cp "$WORK/$NAME/LICENSE.txt" "$PREFIX/LICENSE.txt"
echo "$VER" >"$PREFIX/.version"
rm -rf "$WORK"
ls -l "$PREFIX/lib"
