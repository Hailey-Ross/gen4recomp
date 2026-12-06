# Linux x64 (glibc 2.35) toolchain built on zig, for the Linux app.
#
#   tools/fetch_toolchains.sh windows     (zig; the name is historical)
#   tools/build_sdl3_linux.sh             (SDL3 for Linux, on an Ubuntu 22.04 machine)
#   cmake -S shell -B build/linux-app -G Ninja \
#         -DCMAKE_TOOLCHAIN_FILE=$PWD/tools/cmake/linux-x64.cmake
#
# zig cc targets glibc 2.35 whatever the build machine runs, so the app starts
# on any Linux with that glibc or newer. SDL3 resolves to the build that
# tools/build_sdl3_linux.sh installs in .cache/toolchains/sdl3-linux; its
# libSDL3.so.0 ships beside the app.
set(CMAKE_SYSTEM_NAME Linux)
set(CMAKE_SYSTEM_PROCESSOR x86_64)

get_filename_component(_np_repo "${CMAKE_CURRENT_LIST_DIR}/../.." ABSOLUTE)
set(NP_ZIG_WRAPPERS "${CMAKE_CURRENT_LIST_DIR}/zig" CACHE PATH "zig compiler wrappers")
set(NP_SDL3_LINUX "${_np_repo}/.cache/toolchains/sdl3-linux" CACHE PATH "SDL3 built for Linux")

set(CMAKE_C_COMPILER "${NP_ZIG_WRAPPERS}/x86_64-linux-gnu-cc")
set(CMAKE_ASM_COMPILER "${NP_ZIG_WRAPPERS}/x86_64-linux-gnu-cc")
set(CMAKE_AR "${NP_ZIG_WRAPPERS}/zig-ar" CACHE FILEPATH "archiver")
set(CMAKE_RANLIB "${NP_ZIG_WRAPPERS}/zig-ranlib" CACHE FILEPATH "ranlib")

# Search only the SDL3 build for target libraries and packages; host programs
# (wasm2c, python) come from the build machine.
set(CMAKE_FIND_ROOT_PATH "${NP_SDL3_LINUX}")
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_PACKAGE ONLY)
