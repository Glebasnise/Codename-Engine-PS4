#!/bin/bash
# Compiles Haxe C++ output + hxcpp runtime for PS4. usage: build.sh TOOLCHAIN HXCPP OUT
T=$1; H=$2; O=$3; C=$(cd "$(dirname "$0")/compat" && pwd); mkdir -p $O/obj; : > $O/err.log; FAILED=0
F="--target=x86_64-pc-freebsd12-elf -fPIC -funwind-tables -fexceptions -fcxx-exceptions -std=c++11 -c -isysroot $T -isystem $T/include/c++/v1 -isystem $T/include -I$H/include -I$O/include -I$C -D_GNU_SOURCE -D_BSD_SOURCE -DHXCPP_VISIT_ALLOCS -DHXCPP_M64 -DHXCPP_API_LEVEL=430 -w"
for s in $O/src/*.cpp $H/src/*.cpp $H/src/hx/*.cpp $H/src/hx/gc/*.cpp $H/src/hx/atomic/*.cpp $H/src/hx/libs/std/*.cpp $H/src/hx/thread/{ThreadImpl,ThreadImpl.noop,Scratch,RecursiveMutex,ConditionVariable,CountingSemaphore.posix,ThreadLocal}.cpp; do
  case $(basename $s) in AndroidCompat.cpp|__lib__.cpp|ExampleMain.cpp|TelemetryTracy.cpp|Telemetry.cpp|NoFiles.cpp|Debugger.cpp|Profiler.cpp) continue;; esac
  [ -f $s ] || continue
  o=$O/obj/$(echo ${s#/} | tr / _).o
  X=; [ $(basename $s) = Sys.cpp ] && X=-DNEKO_BSD
  clang++ $F $X -o $o $s 2>>$O/err.log || { echo "FAIL $s"; FAILED=1; }
done

[ $FAILED = 0 ] || { grep error: $O/err.log | head -40; exit 1; }
clang --target=x86_64-pc-freebsd12-elf -fPIC -c -o $O/obj/stubs.o $C/stubs.c || exit 1
ld.lld $O/obj/*.o -o $O/app.elf -m elf_x86_64 -pie --script $T/link.x --eh-frame-hdr -L$T/lib -lc -lkernel -lc++ -lSceNet -lSceUserService -lSceVideoOut -lSceAudioOut -lScePad -lSceSysmodule -lSceFreeType -lSDL2 $T/lib/crt1.o || exit 1
OO_PS4_TOOLCHAIN=$T $T/bin/linux/create-fself -in=$O/app.elf -out=$O/app.oelf --eboot $O/eboot.bin --paid 0x3800000000000011
