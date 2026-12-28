#!/bin/bash
# Shaders + game assets -> codename-engine.pkg. Run from the repo root after cne/build.sh.
# usage: cne/package.sh TOOLCHAIN LIBS
set -euo pipefail
T=$1
L=$2
[ -f cne-out/app.elf ] || { echo "cne-out/app.elf is missing"; exit 1; }
[ -d engine/assets ] || { echo "engine/assets is missing"; exit 1; }
[ -s engine/assets/library.json ] || { echo "engine/assets/library.json is missing; run cne/make-manifest.py engine/assets"; exit 1; }

rm -rf glsl shaders pkgout
python3 compat/extract-shaders.py cne-out glsl
mapfile -t SHADER_SOURCES < <(find glsl compat/gl-shaders -type f \( -name '*.vert' -o -name '*.frag' \) 2>/dev/null | sort)
[ "${#SHADER_SOURCES[@]}" -gt 0 ] || { echo "No GLSL shader sources found"; exit 1; }
python3 cne/shaders.py "$L/work/ps4gl" shaders "${SHADER_SOURCES[@]}"
mapfile -t SHADER_BINARIES < <(find shaders -maxdepth 1 -type f -name '*.sb' | sort)
[ "${#SHADER_BINARIES[@]}" -gt 0 ] || { echo "No PS4 shader binaries were generated"; exit 1; }

ADD=(--add "cne/intro.mpg=assets/intro.mpg")
for f in "${SHADER_BINARIES[@]}"; do ADD+=(--add "$f=assets/$f"); done
while IFS= read -r -d '' f; do
  case $f in *[\&\<\>\"=]*) echo "SKIPPED (bad file name): $f"; continue;; esac
  ADD+=(--add "$f=assets/${f#engine/assets/}")
done < <(find engine/assets -type f -print0)

OO_PS4_TOOLCHAIN=$T python3 "$L/work/ps4gl/tools/mkpkg.py" cne-out/app.elf \
  --title "Codename Engine" --title-id BREW00091 --icon branding/icon0.png -o pkgout "${ADD[@]}"
cp pkgout/*.pkg codename-engine.pkg
ls -lh codename-engine.pkg
