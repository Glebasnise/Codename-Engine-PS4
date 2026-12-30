#!/bin/bash
# Shaders + game assets -> codename-engine.pkg.
# Run from the repo root after cne/build.sh.
# usage: cne/package.sh TOOLCHAIN LIBS

set -euo pipefail

T=$1
L=$2

[ -f cne-out/app.elf ] || {
    echo "cne-out/app.elf is missing"
    exit 1
}

[ -d engine/assets ] || {
    echo "engine/assets is missing"
    exit 1
}

[ -s engine/assets/library.json ] || {
    echo "engine/assets/library.json is missing"
    echo "Run cne/make-manifest.py engine/assets"
    exit 1
}

PS4GL="$L/work/ps4gl"
SHADER_COMPILER="$PS4GL/tools/shadersbC.py"

[ -f "$SHADER_COMPILER" ] || {
    echo "PS4GL shader compiler not found: $SHADER_COMPILER"
    exit 1
}

rm -rf glsl shaders pkgout

echo "========================================"
echo "Installing FP32 shader diagnostic patch"
echo "========================================"

python3 compat/patch-ps4gl-fp32.py "$SHADER_COMPILER"

echo
echo "Extracting GLSL shaders..."

python3 compat/extract-shaders.py cne-out glsl

mapfile -t SHADER_SOURCES < <(
    find glsl compat/gl-shaders \
        -type f \
        \( -name '*.vert' -o -name '*.frag' \) \
        2>/dev/null | sort
)

[ "${#SHADER_SOURCES[@]}" -gt 0 ] || {
    echo "No GLSL shader sources found"
    exit 1
}

echo "Found ${#SHADER_SOURCES[@]} shader sources."

echo
echo "Compiling PS4 shaders using FP32 output..."

python3 cne/shaders.py \
    "$PS4GL" \
    shaders \
    "${SHADER_SOURCES[@]}"

mapfile -t SHADER_BINARIES < <(
    find shaders -maxdepth 1 -type f -name '*.sb' | sort
)

[ "${#SHADER_BINARIES[@]}" -gt 0 ] || {
    echo "No PS4 shader binaries were generated"
    exit 1
}

echo "Generated ${#SHADER_BINARIES[@]} shader binaries."

ADD=()

for f in "${SHADER_BINARIES[@]}"; do
    ADD+=(--add "$f=assets/$f")
done

while IFS= read -r -d '' f; do
    case $f in
        *[\&\<\>\"=]*)
            echo "SKIPPED (bad file name): $f"
            continue
            ;;
    esac

    ADD+=(--add "$f=assets/${f#engine/assets/}")
done < <(
    find engine/assets -type f -print0
)

echo
echo "Building diagnostic PKG..."

OO_PS4_TOOLCHAIN=$T python3 \
    "$PS4GL/tools/mkpkg.py" \
    cne-out/app.elf \
    --title "Codename Engine FP32 TEST" \
    --title-id BREW00091 \
    --icon branding/icon0.png \
    -o pkgout \
    "${ADD[@]}"

cp pkgout/*.pkg codename-engine.pkg

echo
echo "========================================"
echo "FP32 diagnostic PKG created successfully"
echo "========================================"

ls -lh codename-engine.pkg
