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

    crates_src = os.path.join(source, "crates")
    crates_dst = os.path.join(stage, "crates")
    shutil.copytree(
        crates_src,
        crates_dst,
        dirs_exist_ok=True,
        ignore=shutil.ignore_patterns("target", ".git"),
    )

    with open(src_cargo, "r", encoding="utf-8") as f:
        cargo_toml = f.read()
    patched = re.sub(
        r"(?m)^members\s*=\s*\[[^\]]*\]",
        'members = ["crates/*", "victory_ext"]',
        cargo_toml,
        count=1,
    )
    write_text_lf(os.path.join(stage, "Cargo.toml"), patched)
    write_text_lf(os.path.join(stage, "victory_ext", "Cargo.toml"), VICTORY_EXT_CARGO)
    write_text_lf(os.path.join(stage, "victory_ext", "src", "lib.rs"), VICTORY_EXT_LIB)


def build_extension(stage: str, target: str) -> str:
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
    ]
    res = subprocess.run(cmd)
    if res.returncode != 0:
        raise SystemExit(res.returncode)
    dll = os.path.join(stage, "target", target, "release", "victory_ext.dll")
    if not os.path.isfile(dll):
        raise SystemExit(f"error: expected DLL not found at {dll}")
    return dll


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
    dll = build_extension(os.path.abspath(args.stage), args.target)
    if args.out:
        out_dir = os.path.abspath(args.out)
        os.makedirs(out_dir, exist_ok=True)
        dst = os.path.join(out_dir, "victory_ext.dll")
        shutil.copy2(dll, dst)
        print(f"victory_ext: copied {dst}")
    else:
        print(f"victory_ext: built {dll}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
