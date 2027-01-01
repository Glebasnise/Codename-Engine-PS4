#!/bin/bash
# Run by generate.sh, after the native libraries are built and before the engine is compiled.
# 1) compiles the whole engine with -O2, not only Flixel and OpenFL;
# 2) makes the video driver keep pictures larger than 2048 at half size (a quarter of the memory).
# To go back, remove the call at the end of cne/generate.sh.
set -e
HERE=$(cd "$(dirname "$0")" && pwd); W=$PWD/libs/work; T=$OO_PS4_TOOLCHAIN

sed -i '/^export EXTRA_CFLAGS=/s/"$/ -O2 -fno-strict-aliasing"/' "$HERE/build.sh"
grep -q '^export EXTRA_CFLAGS=.*-O2' "$HERE/build.sh"

python3 "$HERE/../compat/patch-ps4gl-halve.py" "$W/ps4gl/src/ps4gl.cpp"
clang++ --target=x86_64-pc-freebsd12-elf -fPIC -funwind-tables -fexceptions -fcxx-exceptions -std=c++17 -O2 -fno-strict-aliasing \
  -c -isysroot "$T" -isystem "$T/include/c++/v1" -isystem "$T/include" -I"$PWD/hxcpp/include" -I"$PWD/libs/include" \
  -I"$W/ps4gl/include" -I"$W/ps4gl/src" -I"$W/orbis" -I"$HERE/../compat" -D_GNU_SOURCE -D_BSD_SOURCE \
  -DHXCPP_M64 -DHX_LINUX -DSTATIC_LINK -DLIME_PS4 -DLIME_ORBIS_GNM -DGL_GLEXT_PROTOTYPES -w \
  -o "$W/obj/ps4gl.o" "$W/ps4gl/src/ps4gl.cpp"
llvm-ar rcs "$PWD/libs/lib/liblime.a" "$W/obj/ps4gl.o"
echo "optimized: engine -O2, large textures halved"
