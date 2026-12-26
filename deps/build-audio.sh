#!/bin/bash
# Builds Ogg, Vorbis and OpenAL (Lime's audio libraries) for PS4 into $1.
# Needs OO_PS4_TOOLCHAIN, cmake, clang.
# OpenAL is 1.23.1: newer versions need C++20, which the PS4 toolchain's libc++ 11 lacks.
set -e
: "${OO_PS4_TOOLCHAIN:?}"
D=$(cd "$(dirname "$0")" && pwd); mkdir -p "$1"; O=$(cd "$1" && pwd); W=$O/work; mkdir -p $W $O/lib
get() { git init -q $W/$1; git -C $W/$1 fetch -q --depth 1 https://github.com/$2 $3; git -C $W/$1 checkout -q FETCH_HEAD; }
get ogg xiph/ogg 06a5e0262cdc28aa4ae6797627a783b5010440f0
get vorbis xiph/vorbis 1b75110b5a2754ba1931d82dd83cb822b266a21d
get openal kcat/openal-soft d3875f333fb6abe2f39d82caca329414871ae53b
C="-DCMAKE_TOOLCHAIN_FILE=$D/ps4.cmake -DCMAKE_BUILD_TYPE=Release -DCMAKE_POLICY_VERSION_MINIMUM=3.5"

cmake -S $W/ogg -B $W/b-ogg $C -DCMAKE_INSTALL_PREFIX=$O -DBUILD_TESTING=OFF
cmake --build $W/b-ogg -j4 --target install
cmake -S $W/vorbis -B $W/b-vorbis $C -DOGG_INCLUDE_DIR=$O/include -DOGG_LIBRARY=$O/lib/libogg.a
cmake --build $W/b-vorbis -j4 --target vorbis vorbisfile
cmake -S $W/openal -B $W/b-openal $C -DLIBTYPE=STATIC -DALSOFT_UTILS=OFF -DALSOFT_EXAMPLES=OFF \
  -DALSOFT_BACKEND_SDL2=ON -DALSOFT_REQUIRE_SDL2=ON -DALSOFT_BACKEND_OSS=OFF -DALSOFT_BACKEND_WAVE=OFF \
  -DALSOFT_RTKIT=OFF -DSDL2_DIR=$D/sdl2cfg
cmake --build $W/b-openal -j4

cp $W/b-vorbis/lib/libvorbis.a $W/b-vorbis/lib/libvorbisfile.a $W/b-openal/libopenal.a $O/lib/
cp -r $W/vorbis/include/vorbis $W/openal/include/AL $O/include/
