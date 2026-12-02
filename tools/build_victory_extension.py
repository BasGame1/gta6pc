#!/usr/bin/env python3
"""Stage Belobug/VIctory-Belobug-AMD crates from the submodule and build victory_ext.dll."""

from __future__ import annotations

import argparse
import os
import re
import shutil
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEFAULT_SOURCE = os.path.join(ROOT, "third_party", "victory-belobug-amd")
DEFAULT_STAGE = os.path.join(ROOT, "gen", "ext")
DEFAULT_OUT = os.path.join(ROOT, "out")

VICTORY_EXT_CARGO = """\
[package]
name = "victory_ext"
version = "0.1.0"
edition = "2024"
license = "GPL-3.0-or-later"
publish = false

[lib]
name = "victory_ext"
crate-type = ["cdylib"]

[dependencies]
victory-core = { workspace = true }

[lints]
workspace = true
"""

VICTORY_EXT_LIB = """\
use core::ffi::c_char;

// Re-export the staged Belobug crate linkage so cargo verifies and embeds it.
pub use victory_core as _victory_core;

static EXT_NAME: &[u8] = b"victory-belobug-amd\\0";

#[unsafe(no_mangle)]
pub extern "C" fn victory_ext_abi_version() -> u32 {
    1
}

#[unsafe(no_mangle)]
pub extern "C" fn victory_ext_name() -> *const c_char {
    EXT_NAME.as_ptr().cast()
}

#[unsafe(no_mangle)]
pub extern "C" fn victory_ext_dstorage_retries() -> u32 {
    8
}

#[unsafe(no_mangle)]
pub extern "C" fn victory_ext_residency_backoff_ms() -> u32 {
    500
}
"""


def write_text_lf(path: str, text: str) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


COMPOSE_RS_REL = os.path.join("crates", "victory-gpu", "src", "compose.rs")


def patch_staged_compose(stage: str) -> None:
    """Use vs_5_0/ps_5_0 + D3D12SerializeRootSignature so Wine d3dcompiler_47 / vkd3d-proton compose planes."""
    path = os.path.join(stage, COMPOSE_RS_REL)
    if not os.path.isfile(path):
        return
    with open(path, "r", encoding="utf-8") as f:
        src = f.read()
    if "D3D12SerializeRootSignature" in src:
        return
    src = re.sub(r'(?m)^#define RS ".*"\r?\n', "", src)
    src = re.sub(r'(?m)^\[RootSignature\(RS\)\]\r?\n', "", src)
    src = src.replace('compile(s!("vs"), s!("vs_5_1"))', 'compile(s!("vs"), s!("vs_5_0"))')
    src = src.replace('compile(s!("ps"), s!("ps_5_1"))', 'compile(s!("ps"), s!("ps_5_0"))')
    rs_old = "let root: ID3D12RootSignature = device.CreateRootSignature(0, bytes(&vs))?;"
    rs_new = """let range = D3D12_DESCRIPTOR_RANGE {
            RangeType: D3D12_DESCRIPTOR_RANGE_TYPE_SRV,
            NumDescriptors: 2,
            BaseShaderRegister: 0,
            RegisterSpace: 0,
            OffsetInDescriptorsFromTableStart: D3D12_DESCRIPTOR_RANGE_OFFSET_APPEND,
        };
        let param = D3D12_ROOT_PARAMETER {
            ParameterType: D3D12_ROOT_PARAMETER_TYPE_DESCRIPTOR_TABLE,
            Anonymous: D3D12_ROOT_PARAMETER_0 {
                DescriptorTable: D3D12_ROOT_DESCRIPTOR_TABLE {
                    NumDescriptorRanges: 1,
                    pDescriptorRanges: &range,
                },
            },
            ShaderVisibility: D3D12_SHADER_VISIBILITY_PIXEL,
        };
        let sampler = D3D12_STATIC_SAMPLER_DESC {
            Filter: D3D12_FILTER_MIN_MAG_MIP_LINEAR,
            AddressU: D3D12_TEXTURE_ADDRESS_MODE_CLAMP,
            AddressV: D3D12_TEXTURE_ADDRESS_MODE_CLAMP,
            AddressW: D3D12_TEXTURE_ADDRESS_MODE_CLAMP,
            MaxLOD: f32::MAX,
            ShaderRegister: 0,
            ShaderVisibility: D3D12_SHADER_VISIBILITY_PIXEL,
            ..Default::default()
        };
        let rs_desc = D3D12_ROOT_SIGNATURE_DESC {
            NumParameters: 1,
            pParameters: &param,
            NumStaticSamplers: 1,
            pStaticSamplers: &sampler,
            Flags: D3D12_ROOT_SIGNATURE_FLAG_NONE,
        };
        let mut rs_blob: Option<ID3DBlob> = None;
        D3D12SerializeRootSignature(&rs_desc, D3D_ROOT_SIGNATURE_VERSION_1, &mut rs_blob, None)?;
        let rs_blob = rs_blob.ok_or_else(windows::core::Error::empty)?;
        let root: ID3D12RootSignature = device.CreateRootSignature(0, bytes(&rs_blob))?;"""
    if rs_old in src:
        src = src.replace(rs_old, rs_new, 1)
    write_text_lf(path, src)


def stage_crates(source: str, stage: str, clean: bool = False) -> None:
    src_cargo = os.path.join(source, "Cargo.toml")
    if not os.path.isfile(src_cargo):
        raise SystemExit(
            f"error: submodule missing at {source}. Run: git submodule update --init --recursive"
        )
    if clean and os.path.isdir(stage):
        shutil.rmtree(stage)
    os.makedirs(stage, exist_ok=True)

    lock_src = os.path.join(source, "Cargo.lock")
    if os.path.isfile(lock_src):
        shutil.copy2(lock_src, os.path.join(stage, "Cargo.lock"))

    for sub in ("crates", "apps"):
        sub_src = os.path.join(source, sub)
        if os.path.isdir(sub_src):
            shutil.copytree(
                sub_src,
                os.path.join(stage, sub),
                dirs_exist_ok=True,
                ignore=shutil.ignore_patterns("target", ".git"),
            )

    with open(src_cargo, "r", encoding="utf-8") as f:
        cargo_toml = f.read()
    patched = re.sub(
        r"(?m)^members\s*=\s*\[[^\]]*\]",
        'members = ["crates/*", "apps/*", "victory_ext"]',
        cargo_toml,
        count=1,
    )
    write_text_lf(os.path.join(stage, "Cargo.toml"), patched)
    write_text_lf(os.path.join(stage, "victory_ext", "Cargo.toml"), VICTORY_EXT_CARGO)
    write_text_lf(os.path.join(stage, "victory_ext", "src", "lib.rs"), VICTORY_EXT_LIB)
    patch_staged_compose(stage)


def build_extension(stage: str, target: str) -> list[str]:
    cargo = shutil.which("cargo")
    if not cargo:
        raise SystemExit("error: cargo not found on PATH; install Rust via rustup first")
    cmd = [
        cargo,
        "build",
        "--release",
        "--target",
        target,
        "--manifest-path",
        os.path.join(stage, "Cargo.toml"),
        "-p",
        "victory_ext",
        "-p",
        "victory",
        "--features",
        "victory/diagnostics",
    ]
    res = subprocess.run(cmd)
    if res.returncode != 0:
        raise SystemExit(res.returncode)
    rel_dir = os.path.join(stage, "target", target, "release")
    artifacts = [
        os.path.join(rel_dir, "victory_ext.dll"),
        os.path.join(rel_dir, "victory.exe"),
    ]
    for art in artifacts:
        if not os.path.isfile(art):
            raise SystemExit(f"error: expected artifact not found at {art}")
    return artifacts


def main(argv: list[str] | None = None) -> int:
    default_target = "x86_64-pc-windows-msvc" if os.name == "nt" else "x86_64-pc-windows-gnu"
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--source", default=DEFAULT_SOURCE, help="Path to victory-belobug-amd submodule")
    ap.add_argument("--stage", default=DEFAULT_STAGE, help="Staging workspace directory (default: gen/ext)")
    ap.add_argument("--out", default=DEFAULT_OUT, help="Output folder where victory_ext.dll is copied (default: out/)")
    ap.add_argument("--target", default=default_target, help=f"Rust target triple (default: {default_target})")
    ap.add_argument("--clean", action="store_true", help="Remove staging directory before copying")
    args = ap.parse_args(argv)

    stage_crates(os.path.abspath(args.source), os.path.abspath(args.stage), clean=args.clean)
    artifacts = build_extension(os.path.abspath(args.stage), args.target)
    if args.out:
        out_dir = os.path.abspath(args.out)
        os.makedirs(out_dir, exist_ok=True)
        for art in artifacts:
            dst = os.path.join(out_dir, os.path.basename(art))
            shutil.copy2(art, dst)
            print(f"victory_ext: copied {dst}")
    else:
        for art in artifacts:
            print(f"victory_ext: built {art}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
