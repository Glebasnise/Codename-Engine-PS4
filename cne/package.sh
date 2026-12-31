#!/bin/bash

# Builds PS4 shaders and packages the full Codename Engine.
# Run from the repository root after cne/build.sh.
# Usage: cne/package.sh TOOLCHAIN LIBS

set -euo pipefail

T=$1
L=$2

if [ ! -f cne-out/app.elf ]; then
    echo "ERROR: cne-out/app.elf is missing"
    exit 1
fi

if [ ! -d engine/assets ]; then
    echo "ERROR: engine/assets is missing"
    exit 1
fi

if [ ! -s engine/assets/library.json ]; then
    echo "ERROR: engine/assets/library.json is missing"
    echo "Run cne/make-manifest.py engine/assets"
    exit 1
fi

PS4GL="$L/work/ps4gl"
SHADER_COMPILER="$PS4GL/tools/shadersbC.py"

if [ ! -f "$SHADER_COMPILER" ]; then
    echo "ERROR: PS4GL shader compiler not found:"
    echo "$SHADER_COMPILER"
    exit 1
fi

rm -rf glsl shaders pkgout

echo "========================================"
echo "Extracting Codename Engine shaders"
echo "========================================"

python3 compat/extract-shaders.py cne-out glsl

mapfile -t SHADER_SOURCES < <(
    find glsl compat/gl-shaders \
        -type f \
        \( -name '*.vert' -o -name '*.frag' \) \
        2>/dev/null | sort
)

if [ "${#SHADER_SOURCES[@]}" -eq 0 ]; then
    echo "ERROR: No GLSL shader sources found"
    exit 1
fi

echo "Found ${#SHADER_SOURCES[@]} shader sources."

echo
echo "Compiling PS4 shaders..."

python3 cne/shaders.py \
    "$PS4GL" \
    shaders \
    "${SHADER_SOURCES[@]}"

mapfile -t SHADER_BINARIES < <(
    find shaders -maxdepth 1 -type f -name '*.sb' | sort
)

if [ "${#SHADER_BINARIES[@]}" -eq 0 ]; then
    echo "ERROR: No PS4 shader binaries were generated"
    exit 1
fi

echo "Generated ${#SHADER_BINARIES[@]} shader binaries."

ADD=(
    --add "cne/intro.mpg=assets/intro.mpg"
)

for f in "${SHADER_BINARIES[@]}"; do
    ADD+=(--add "$f=assets/$f")
done

while IFS= read -r -d '' f; do
    case "$f" in
        *[\&\<\>\"=]*)
            echo "SKIPPED (unsupported file name): $f"
            continue
            ;;
    esac

    ADD+=(--add "$f=assets/${f#engine/assets/}")
done < <(
    find engine/assets -type f -print0
)

echo
echo "========================================"
echo "Building full Codename Engine PKG"
echo "========================================"

OO_PS4_TOOLCHAIN=$T python3 \
    "$PS4GL/tools/mkpkg.py" \
    cne-out/app.elf \
    --title "Codename Engine" \
    --title-id BREW00091 \
    --icon branding/icon0.png \
    -o pkgout \
    "${ADD[@]}"

if ! compgen -G "pkgout/*.pkg" > /dev/null; then
    echo "ERROR: PKG was not created"
    exit 1
fi

cp pkgout/*.pkg codename-engine.pkg

if [ ! -s codename-engine.pkg ]; then
    echo "ERROR: codename-engine.pkg is empty"
    exit 1
fi

echo
echo "========================================"
echo "Full Codename Engine PKG created"
echo "========================================"

ls -lh codename-engine.pkg
