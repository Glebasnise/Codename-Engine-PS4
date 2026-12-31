
#!/bin/bash
# Compiles the native part of official Lime 8.2.2 (SDL2) for PS4 into $1/lib/liblime.a.
# Run deps/build-audio.sh into the same folder first.
set -e

: "${OO_PS4_TOOLCHAIN:?}" "${HXCPP:?}"

T=$OO_PS4_TOOLCHAIN
D=$(cd "$(dirname "$0")" && pwd)
O=$(cd "$1" && pwd)
W=$O/work

mkdir -p "$W/obj"

get() {
    git init -q "$W/$1"
    git -C "$W/$1" fetch -q --depth 1 "https://github.com/$2" "$3"
    git -C "$W/$1" checkout -q FETCH_HEAD
}

# Use the official Lime 8.2.2 release tag instead of the unavailable commit SHA.
get lime openfl/lime 8.2.2
get zlib madler/zlib 3a4e51569cbdf19726935cd308e69d395d051935
get hashlink HaxeFoundation/hashlink cfe0800ed6fc7c94810cc9dea067994f55c1607c
get ps4gl markabrazuk336-maker/PS4GL_GNM 118626eb1097a2adfedc0fd8007e7f709afdba26
get fn KSOFCCS/FunkinNative 375134d63627e61eea92a29532804bf7eff2a8e7

python3 "$D/../compat/patch-lime-ps4.py" "$W/lime"

# Install the test-build text overlay in PS4GL's frame submission path.
python3 - "$W/ps4gl/src/ps4gl.cpp" <<'PATCHPY'
import pathlib
import sys

p = pathlib.Path(sys.argv[1])
s = p.read_text()

if 'extern "C" void diagDraw();' not in s:
    marker = '#include "gen/ps4gl_builtin_shaders.h"'

    if marker not in s:
        raise SystemExit('Could not find PS4GL include anchor')

    s = s.replace(
        marker,
        marker + '\nextern "C" void diagDraw();',
        1
    )

needle = '''void ps4glSwapBuffers( void )
{
	if ( s_video < 0 )
		return;
	FlushCaches();'''

replacement = '''void ps4glSwapBuffers( void )
{
	if ( s_video < 0 )
		return;
	diagDraw();
	FlushCaches();'''

if needle not in s:
    raise SystemExit('Could not find ps4glSwapBuffers insertion point')

s = s.replace(needle, replacement, 1)
p.write_text(s)

print('Installed on-screen diagnostic overlay in ps4glSwapBuffers')
PATCHPY

FN=$W/fn/overlay/third_party/lime/project/src/backend/orbis

mkdir -p "$W/orbis"

cp "$FN/stb_image.h" "$W/orbis/"

cp \
    "$FN/OrbisAudio.cpp" \
    "$FN/OrbisAudioExt.c" \
    "$FN/OrbisGlStubs.cpp" \
    "$D/../compat/OrbisLog.h" \
    "$W/orbis/"

cmake \
    -S "$W/zlib" \
    -B "$W/b-zlib" \
    -DCMAKE_TOOLCHAIN_FILE="$D/ps4.cmake" \
    -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_POLICY_VERSION_MINIMUM=3.5

cmake --build "$W/b-zlib" -j4 --target zlibstatic

cp "$W/b-zlib/libz.a" "$O/lib/"
cp "$W/zlib/zlib.h" "$W/b-zlib/zconf.h" "$O/include/"

F="--target=x86_64-pc-freebsd12-elf -fPIC -funwind-tables -fexceptions -fcxx-exceptions -std=c++11 -c -isysroot $T -isystem $T/include/c++/v1 -isystem $T/include -I$T/include/SDL2 -Iinclude -Isrc -I$HXCPP/include -I$O/include -I$W/ps4gl/include -I$W/hashlink/src -I$W/orbis -I$D/../compat -D_GNU_SOURCE -D_BSD_SOURCE -DHXCPP_M64 -DHXCPP_VISIT_ALLOCS -DHXCPP_API_LEVEL=430 -DHX_LINUX -DSTATIC_LINK -DLIME_SDL -DLIME_OGG -DLIME_VORBIS -DLIME_OPENAL -DLIME_OPENGL -DLIME_ZLIB -DLIME_PNG -DLIME_PS4 -DRASPBERRYPI -DGL_GLEXT_PROTOTYPES -DAL_LIBTYPE_STATIC -DHAVE_STDIO_H -D__NFDBITS=NFDBITS -w"

cd "$W/lime/project"

for s in \
    src/ExternalInterface.cpp \
    src/backend/sdl/*.cpp \
    src/bindings/vorbis/*.cpp \
    src/app/*.cpp \
    src/media/AudioBuffer.cpp \
    src/media/containers/{WAV,OGG}.cpp \
    src/media/openal/OpenALBindings.cpp \
    src/graphics/{Image,ImageBuffer,RenderEvent}.cpp \
    src/graphics/opengl/OpenGLBindings.cpp \
    src/graphics/utils/*.cpp \
    src/math/*.cpp \
    src/math/color/*.cpp \
    src/media/codecs/vorbis/*.cpp \
    src/system/{CFFI,CFFIPointer,ClipboardEvent,DisplayMode,Locale,SensorEvent,System,ValuePointer}.cpp \
    src/ui/*Event.cpp \
    src/utils/*.cpp \
    src/utils/compress/Zlib.cpp \
    "$D/../compat/ps4_png.cpp"
do
    [ -f "$s" ] || continue

    clang++ $F \
        '-DSDL_HINT_MOUSE_TOUCH_EVENTS="SDL_MOUSE_TOUCH_EVENTS"' \
        -o "$W/obj/$(basename "$s" .cpp).o" \
        "$s"
done

for s in \
    "$W/ps4gl/src/ps4gl.cpp" \
    "$W/orbis/OrbisAudio.cpp" \
    "$W/orbis/OrbisGlStubs.cpp"
do
    clang++ $F \
        -std=c++17 \
        -I"$W/ps4gl/include" \
        -I"$W/ps4gl/src" \
        -DLIME_ORBIS_GNM \
        -o "$W/obj/$(basename "$s" .cpp).o" \
        "$s"
done

C="--target=x86_64-pc-freebsd12-elf -fPIC -funwind-tables -c -isysroot $T -isystem $T/include -I$W/ps4gl/include -I$W/ps4gl/src -D_GNU_SOURCE -w"

clang $C \
    -o "$W/obj/OrbisAudioExt.o" \
    "$W/orbis/OrbisAudioExt.c"

clang $C \
    -o "$W/obj/ps4_gl_extra.o" \
    "$D/../compat/ps4_gl_extra.c"

clang $C \
    -o "$W/obj/ps4_shaders.o" \
    "$D/../compat/ps4_shaders.c"

llvm-ar rcs "$O/lib/liblime.a" "$W"/obj/*.o
