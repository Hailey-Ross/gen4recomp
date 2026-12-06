#!/usr/bin/env bash
# Build the Linux x64 app (zig, glibc 2.35, tools/cmake/linux-x64.cmake) and package it as
# build/dist/nativeplat-linux-x64.tar.gz:
#
#   nativeplat-linux-x64/
#     nativeplat  libSDL3.so.0  README.txt  LICENSE.txt  THIRD-PARTY.txt
#
#   tools/package_linux.sh [--test]
#
# Needs zig (tools/fetch_toolchains.sh windows) and SDL3 for Linux (tools/build_sdl3_linux.sh). The cores are chosen
# as in tools/package_windows.sh: NP_GUEST_PREBUILT_<game> (a built library) or NP_GUEST_WASM_<game> (a wasm core).
# NP_LINUX_TARGET=np_guest_<game> stops at that game's library. NP_BUILD_DIR overrides build/linux-app.
#
# --test starts the packaged app from a temporary portable copy as a player would (NP_AUTOTEST boot=app: the launcher,
# no game, since CI has no ROM) with SDL's dummy video and audio drivers,
# and checks it draws its first screen.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD="${NP_BUILD_DIR:-$ROOT/build/linux-app}"
DIST="$ROOT/build/dist"
NAME=nativeplat-linux-x64
TC="${NP_TOOLCHAINS:-$ROOT/.cache/toolchains}"
SDL3="${NP_SDL3_LINUX:-$TC/sdl3-linux}"
TEST=0
for arg in "$@"; do
    case "$arg" in
        --test) TEST=1 ;;
        *) echo "usage: $0 [--test]" >&2; exit 2 ;;
    esac
done

[ -x "$TC/zig/zig" ] || "$ROOT/tools/fetch_toolchains.sh" windows
[ -f "$SDL3/.version" ] || { echo "package_linux: no SDL3 for Linux in $SDL3 (tools/build_sdl3_linux.sh)" >&2; exit 1; }

guest_args=()
: "${NP_GUEST_WASM_platinum:=$ROOT/games/platinum/build/pc-wasm/pokeplatinum.wasm}"
: "${NP_GUEST_WASM_diamond:=$ROOT/games/diamond/build/pc-wasm/pokediamond.wasm}"
: "${NP_GUEST_WASM_pearl:=$ROOT/games/diamond/build/pc-wasm/pokepearl.wasm}"
: "${NP_GUEST_WASM_ruby:=$ROOT/games/ruby/build/pc-wasm/pokeruby.wasm}"
: "${NP_GUEST_WASM_sapphire:=$ROOT/games/ruby/build/pc-wasm/pokesapphire.wasm}"
: "${NP_GUEST_WASM_ruby_rev2:=$ROOT/games/ruby/build/pc-wasm/pokeruby_rev2.wasm}"
: "${NP_GUEST_WASM_sapphire_rev2:=$ROOT/games/ruby/build/pc-wasm/pokesapphire_rev2.wasm}"
: "${NP_GUEST_WASM_emerald:=$ROOT/games/emerald/build/pc-wasm/pokeemerald.wasm}"
: "${NP_GUEST_WASM_black:=$ROOT/games/ndsrec/build/pc-wasm/ndsrec-black.wasm}"
: "${NP_GUEST_WASM_white:=$ROOT/games/ndsrec/build/pc-wasm/ndsrec-white.wasm}"
: "${NP_GUEST_WASM_heartgold:=$ROOT/games/heartgold/build/pc-wasm/pokeheartgold.wasm}"
: "${NP_GUEST_WASM_soulsilver:=$ROOT/games/heartgold/build/pc-wasm/pokesoulsilver.wasm}"
: "${NP_GUEST_WASM_poketransfer:=$ROOT/games/ndsrec/build/pc-wasm/ndsrec-poketransfer.wasm}"
for game in diamond pearl platinum black white heartgold soulsilver ruby sapphire emerald poketransfer ruby_rev2 sapphire_rev2; do
    pre="NP_GUEST_PREBUILT_$game"
    if [ -f "${!pre:-}" ]; then
        guest_args+=("-D$pre=${!pre}")
        echo "package_linux: using the built $game (${!pre})"
        continue
    fi
    var="NP_GUEST_WASM_$game"
    wasm="${!var:-}"
    if [ -n "$wasm" ] && [ -f "$wasm" ]; then
        guest_args+=("-D$var=$wasm" "-DNP_GUEST_POSTPROCESS_$game=$ROOT/tools/wasm2c_postprocess.py")
        echo "package_linux: building in $game ($wasm)"
    fi
done
[ ${#guest_args[@]} -gt 0 ] || { echo "package_linux: no wasm core found; build one first (docs/BUILDING.md)" >&2; exit 1; }

cmake -S "$ROOT/shell" -B "$BUILD" -G Ninja \
    -DCMAKE_TOOLCHAIN_FILE="$ROOT/tools/cmake/linux-x64.cmake" -DNP_SDL3_LINUX="$SDL3" \
    -DCMAKE_BUILD_TYPE=Release -DCMAKE_C_FLAGS=-g0 -DNP_CORE=real -DBUILD_TESTING=OFF \
    "${guest_args[@]}"
cmake --build "$BUILD" --target "${NP_LINUX_TARGET:-nativeplat}"
[ -z "${NP_LINUX_TARGET:-}" ] || exit 0

STAGE="$DIST/$NAME"
rm -rf "$STAGE" "$DIST/$NAME.tar.gz"
mkdir -p "$STAGE"
cp "$BUILD/nativeplat" "$STAGE/"
strip --strip-debug "$STAGE/nativeplat"
# Finds libSDL3.so.0 beside itself, wherever the folder is.
patchelf --set-rpath '$ORIGIN' "$STAGE/nativeplat"
cp -L "$SDL3/lib/libSDL3.so.0" "$STAGE/"
cp "$ROOT/tools/dist/README.txt" "$STAGE/README.txt"
cp "$ROOT/games/platinum/LICENSE" "$STAGE/LICENSE.txt"
{
    cat "$ROOT/tools/dist/THIRD-PARTY.txt"
    printf '\n--- SDL3 (zlib license) ---\n\n'
    cat "$SDL3/LICENSE.txt"
} >"$STAGE/THIRD-PARTY.txt"
for f in README.txt LICENSE.txt THIRD-PARTY.txt; do sed -i 's/\r$//' "$STAGE/$f"; done
tar -C "$DIST" -czf "$DIST/$NAME.tar.gz" "$NAME"
rm -rf "$STAGE"
ls -l "$DIST/$NAME.tar.gz"
sha256sum "$DIST/$NAME.tar.gz"

if [ "$TEST" = 1 ]; then
    TMP="$(mktemp -d "${TMPDIR:-/tmp}/np-linuxtest.XXXXXX")"
    trap 'rm -rf "$TMP"' EXIT
    tar -xzf "$DIST/$NAME.tar.gz" -C "$TMP"
    app="$TMP/$NAME"
    : >"$app/portable.txt"
    echo "package_linux: libraries the app needs:"
    ldd "$app/nativeplat"
    if ldd "$app/nativeplat" | grep -q 'not found'; then echo "package_linux: a library is missing" >&2; exit 1; fi
    (cd "$app" && SDL_VIDEO_DRIVER=dummy SDL_AUDIO_DRIVER=dummy NP_AUTOTEST="frames=120,boot=app,png=$TMP/shot.png" \
        timeout 120 ./nativeplat) || { echo "package_linux: the app failed its first screen" >&2; exit 1; }
    [ -s "$TMP/shot.png" ] || { echo "package_linux: no screenshot" >&2; exit 1; }
    echo "package_linux: the app drew its first screen ($(wc -c <"$TMP/shot.png") byte screenshot)"
fi
