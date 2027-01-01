#!/bin/bash
# Builds Ogg, Vorbis and the OpenAL headers for PS4 into $1.
# Needs OO_PS4_TOOLCHAIN, cmake, clang.
set -e
: "${OO_PS4_TOOLCHAIN:?}"
D=$(cd "$(dirname "$0")" && pwd); mkdir -p "$1"; O=$(cd "$1" && pwd); W=$O/work; mkdir -p $W $O/lib
# big mod stages need more than 1 GiB of textures: give PS4GL 2 GiB of video memory
sed -i "s/ps4glInit (0)/ps4glInit ((size_t)2048 << 20)/" "$D/../compat/patch-lime-ps4.py"
grep -q "2048 << 20" "$D/../compat/patch-lime-ps4.py"
get() { git init -q $W/$1; git -C $W/$1 fetch -q --depth 1 https://github.com/$2 $3; git -C $W/$1 checkout -q FETCH_HEAD; }
get ogg xiph/ogg 06a5e0262cdc28aa4ae6797627a783b5010440f0
get vorbis xiph/vorbis 1b75110b5a2754ba1931d82dd83cb822b266a21d
get openal kcat/openal-soft d3875f333fb6abe2f39d82caca329414871ae53b
C="-DCMAKE_TOOLCHAIN_FILE=$D/ps4.cmake -DCMAKE_BUILD_TYPE=Release -DCMAKE_POLICY_VERSION_MINIMUM=3.5"

cmake -S $W/ogg -B $W/b-ogg $C -DCMAKE_INSTALL_PREFIX=$O -DBUILD_TESTING=OFF
cmake --build $W/b-ogg -j4 --target install
cmake -S $W/vorbis -B $W/b-vorbis $C -DOGG_INCLUDE_DIR=$O/include -DOGG_LIBRARY=$O/lib/libogg.a
cmake --build $W/b-vorbis -j4 --target vorbis vorbisfile
# only the OpenAL headers are used: sound goes to sceAudioOut through OrbisAudio.cpp
cp $W/b-vorbis/lib/libvorbis.a $W/b-vorbis/lib/libvorbisfile.a $O/lib/
cp -r $W/vorbis/include/vorbis $W/openal/include/AL $O/include/
