# Acknowledgments

This file credits upstream and peer `GPL-3.0-or-later` projects whose ideas, extensions, or fixes are used in this fork.

## 1. ProjectLeonida/mandy (`GPL-3.0-or-later`)

Source repository: <https://github.com/ProjectLeonida/mandy>

- **Stream-pool `has_mapping` fallback on root-view probes (`runtime/shims/d3d12_vulkan_device.cpp`)**
  - *Idea origin:* `ProjectLeonida/mandy` (`9d41505a4`), preventing `resolve_pool_memory()` from zeroing out existing shorter stream-pool mappings when probed with `kRootViewBytes` (64 KiB) near the end of a committed block.

## 2. VIctory-Belobug-AMD (`GPL-3.0-or-later`)

Source mirror: <https://github.com/JIFO0/VIctory-Belobug-AMD> (submodule at `third_party/victory-belobug-amd`)

- **Optional `victory_ext.dll` extension (`tools/build_victory_extension.py`, `runtime/src/main.cpp`, `make_game.py --with-extension`)**
  - *What:* Stages `victory-core` and workspace crates into `gen/ext/` and compiles `out/victory_ext.dll` beside `out/gta6rt.exe`.

## 3. BasGame1/gta6mod (`mods/`)

Source repository: <https://github.com/BasGame1/gta6mod.git> (submodule at `mods/`)

- **Host MDK patcher integration (`make_game.py --mod`)**
  - *What:* Builds `patcher` (`patcher.exe` on Windows) for the host OS, creates `<game>/mods/`, and patches `amd_fidelityfx_loader_xbox.dll`.
