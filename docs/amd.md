# AMD Support (Experimental, Linux Only)

Experimental Linux-only AMD path using the `third_party/PengVIn` git submodule ([PengVIn](https://radicle.network/nodes/oak.radicle.garden/rad%3Az2K8fticzSEZb5PF9YDFk2GHY3V3b), `rad:z2K8fticzSEZb5PF9YDFk2GHY3V3b`) on Mesa RADV.

> [!CAUTION]
> Experimental. Windows is not supported by PengVIn. On Windows with an AMD GPU, use `init.bat -a` (`LEONIDA_VK_DEVICE=AMD`) instead.

## Requirements

- Linux (x86-64 with AVX2)
- AMD GPU (RDNA 2, 3, or 4) with Mesa RADV
- `git`, `curl`, `rustup` (`rustc`/`cargo`), C compiler (`cc`), `glslangValidator` (`glslang`)

## Usage

The same installer handles both NVIDIA and AMD by auto-detecting the GPU or accepting `-a` (AMD) / `-n` (NVIDIA):

```sh
./init.sh -a -i       # force AMD path: initializes and builds third_party/PengVIn
./init.sh -a -b       # boot with LEONIDA_VK_DEVICE=AMD
```

Or via the one-command installer:

```sh
curl -s https://raw.githubusercontent.com/BasGame1/gta6pc/refs/heads/main/scripts/install-linux.sh | bash -s -- -a
```

## Notes

- Submodule URL (`.gitmodules`): `https://oak.radicle.garden/z2K8fticzSEZb5PF9YDFk2GHY3V3b.git`
- Always clone with `--recursive` (or run `git submodule update --init --recursive third_party/PengVIn`).
- No game data, keys, or binaries are included in this repository.
