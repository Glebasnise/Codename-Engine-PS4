#!/bin/bash
# Compiles and links the generated engine for PS4. usage: cne/build.sh TOOLCHAIN HXCPP LIBS
# This only proves that everything links: the result is not a runnable package yet.
set -e
T=$1; H=$2; L=$3; HERE=$(cd "$(dirname "$0")" && pwd); O=$PWD/cne-out; mkdir -p $O/obj
F="--target=x86_64-pc-freebsd12-elf -fPIC -funwind-tables -fexceptions -fcxx-exceptions -std=c++11 -c -isysroot $T -isystem $T/include/c++/v1 -isystem $T/include -I$H/include -D_GNU_SOURCE -D_BSD_SOURCE -DHXCPP_VISIT_ALLOCS -DHXCPP_M64 -DHXCPP_API_LEVEL=430 -DHX_SMART_STRINGS -w"
# log every class as it starts up: the last line of log.txt names the one that crashes
python3 - $O/src/__boot__.cpp <<'PY'
import re, sys
p = sys.argv[1]
s = open(p).read()
if 'bootMark' not in s:
    start = s.index('void __boot_all()')
    head, body = s[:start], s[start:]
    body = re.sub(r'(?m)^(::([\w:]+?)_obj::(__register|__init__|__boot)\(\);)', r'bootMark("\2 \3");\n\1', body)
    body = body.replace('__files__boot();', 'bootMark("start");\n__files__boot();', 1)
    mark = ('#include <stdio.h>\nstatic void bootMark(const char* name) {\n'
            '  FILE* f = fopen("/data/codename/log.txt", "a");\n'
            '  if (f) { fprintf(f, "boot %s\\n", name); fclose(f); }\n}\n\n')
    open(p, 'w').write(head + mark + body)
    print(body.count('bootMark('), 'startup marks')
PY

# extra objects; build.sh links everything it finds in obj/
clang++ $F -o $O/obj/ssl_stubs.o $HERE/ssl_stubs.cpp
for s in $H/src/hx/zip/Zip.cpp $H/src/hx/zip/zlib/*.cpp; do
  clang++ $F -I$L/include -I$H/src/hx/zip -I$H/src/hx/zip/zlib -o $O/obj/zip_$(basename $s .cpp).o $s
done
# first in link order, so "PS4 0" is logged before any of the engine's static initializers
clang++ $F -I$L/work/ps4gl/include -o $O/obj/000_diag.o $HERE/../compat/diag.cpp
# the intro video player
curl -sSfL https://raw.githubusercontent.com/phoboslab/pl_mpeg/c871f2be022ece7ef4f64230b4fb8e1fb9eb6023/pl_mpeg.h -o $O/pl_mpeg.h
clang --target=x86_64-pc-freebsd12-elf -fPIC -funwind-tables -O2 -c -isysroot $T -isystem $T/include -I$O -I$L/work/ps4gl/include -D_GNU_SOURCE -D_BSD_SOURCE -o $O/obj/intro.o $HERE/intro.c
export EXTRA_LIBS="-L$L/lib --whole-archive -llime --no-whole-archive -lvorbisfile -lvorbis -logg -lz -lSceSystemService -lSceSysmodule -lSceGnmDriver -lSceVideoOut -lSceAudioOut"
bash $HERE/../build.sh $T $H $O
