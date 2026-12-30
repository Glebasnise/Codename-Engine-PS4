#!/usr/bin/env python3
"""
Diagnostic patch for PS4GL_GNM.

Changes:
- Fragment shader color export: FP16 compressed -> FP32.
- SPI_SHADER_COL_FORMAT: FP16_ABGR (4) -> 32-bit ABGR (9).

This is a diagnostic experiment, not a confirmed final fix.
"""

import pathlib
import sys


def replace_once(source, old, new, description):
    count = source.count(old)

    if count != 1:
        raise SystemExit(
            f"Cannot patch {description}: expected exactly 1 match, found {count}"
        )

    return source.replace(old, new, 1)


def main():
    if len(sys.argv) != 2:
        raise SystemExit(
            "Usage: patch-ps4gl-fp32.py path/to/tools/shadersbC.py"
        )

    path = pathlib.Path(sys.argv[1])

    if not path.is_file():
        raise SystemExit(f"Shader compiler not found: {path}")

    source = path.read_text(encoding="utf-8")

    old_decl = (
        '         "declare <2 x half> @llvm.amdgcn.cvt.pkrtz(float, float)",\n'
        '         "declare void @llvm.amdgcn.exp.compr.v2f16(i32 immarg, i32 immarg, <2 x half>, <2 x half>, i1 immarg, i1 immarg)",'
    )

    new_decl = (
        '         "declare void @llvm.amdgcn.exp.f32(i32 immarg, i32 immarg, float, float, float, float, i1 immarg, i1 immarg)",'
    )

    old_export = (
        '          "  %rg = call <2 x half> @llvm.amdgcn.cvt.pkrtz(float %cr, float %cg)",\n'
        '          "  %ba = call <2 x half> @llvm.amdgcn.cvt.pkrtz(float %cb, float %ca)",\n'
        '          "  call void @llvm.amdgcn.exp.compr.v2f16(i32 0, i32 15, <2 x half> %rg, <2 x half> %ba, i1 true, i1 true)",'
    )

    new_export = (
        '          "  call void @llvm.amdgcn.exp.f32(i32 0, i32 15, float %cr, float %cg, float %cb, float %ca, i1 true, i1 true)",'
    )

    old_format = (
        'regs = [0, 0xFFFFFFFF, rsrc1, rsrc2, 0, 4, 2, 2, nin, 0, db_ctl, 0xF]'
    )

    new_format = (
        'regs = [0, 0xFFFFFFFF, rsrc1, rsrc2, 0, 9, 2, 2, nin, 0, db_ctl, 0xF]'
    )

    if (
        new_decl in source
        and new_export in source
        and new_format in source
    ):
        print("PS4GL FP32 diagnostic patch is already installed.")
        return

    if (
        old_decl not in source
        or old_export not in source
        or old_format not in source
    ):
        raise SystemExit(
            "Unexpected shadersbC.py version. "
            "Nothing was changed."
        )

    source = replace_once(
        source,
        old_decl,
        new_decl,
        "FP32 intrinsic declaration"
    )

    source = replace_once(
        source,
        old_export,
        new_export,
        "FP32 fragment color export"
    )

    source = replace_once(
        source,
        old_format,
        new_format,
        "SPI_SHADER_COL_FORMAT"
    )

    path.write_text(source, encoding="utf-8")

    print("PS4GL diagnostic patch installed:")
    print("- Fragment color export: FP32")
    print("- SPI_SHADER_COL_FORMAT: 9")


if __name__ == "__main__":
    main()
