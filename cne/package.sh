#!/bin/bash
# Shaders + game assets -> codename-engine.pkg. Run from the repo root after cne/build.sh.
# usage: cne/package.sh TOOLCHAIN LIBS
set -e
T=$1; L=$2
[ -f cne-out/app.elf ] || { echo "cne-out/app.elf is missing"; exit 1; }
[ -d engine/assets ] || { echo "engine/assets is missing"; exit 1; }

python3 compat/extract-shaders.py cne-out glsl
python3 cne/shaders.py $L/work/ps4gl shaders glsl/* $(find compat/gl-shaders -name '*.vert' -o -name '*.frag' 2>/dev/null) || echo "WARNING: some shaders failed, packaging without them"

ADD=(--add "cne/intro.mpg=assets/intro.mpg")
for f in shaders/*.sb; do ADD+=(--add "$f=assets/$f"); done
while IFS= read -r -d '' f; do
  case $f in *[\&\<\>\"=]*) echo "SKIPPED (bad file name): $f"; continue;; esac
  ADD+=(--add "$f=assets/${f#engine/assets/}")
# while debugging the startup, leave the heavy folders out; FULL=1 packs everything
done < <(if [ "$FULL" = 1 ]; then find engine/assets -type f -print0; else find engine/assets -type f ! -path 'engine/assets/songs/*' ! -path 'engine/assets/music/*' ! -path 'engine/assets/videos/*' ! -path 'engine/assets/images/*' ! -path 'engine/assets/sounds/*' -print0; fi)

OO_PS4_TOOLCHAIN=$T python3 $L/work/ps4gl/tools/mkpkg.py cne-out/app.elf \
  --title "Codename Engine" --title-id BREW00091 --icon branding/icon0.png -o pkgout "${ADD[@]}"
cp pkgout/*.pkg codename-engine.pkg
ls -lh codename-engine.pkg
