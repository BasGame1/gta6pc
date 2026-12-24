<p align="center">
  <a href="https://github.com/BasGame1/gta6pc">
    <img src="assets/helpmenu.png" alt="gta6pc" width="820">
  </a>
</p>
  
**Native Windows & Linux compatibility runtime and asset toolchain for *Grand Theft Auto VI* (Xbox Series).**

![microsoft](https://www.readmecodegen.com/api/social-icon?name=microsoft&size=28)
![python](https://www.readmecodegen.com/api/social-icon?name=python&size=28&color=%2310b981)
![linux](https://www.readmecodegen.com/api/social-icon?name=linux&size=28)
![xbox](https://www.readmecodegen.com/api/social-icon?name=xbox&size=28)
![rockstargames](https://www.readmecodegen.com/api/social-icon?name=rockstargames&size=28)

[Translations](docs/i18n/README.md) • [Installation](#installation) • [Architecture & Benchmarks](docs/architecture.md) • [Status Logs](docs/status.md) • [Roadmap](docs/objectives.md) • [Telegram](https://t.me/PixelifyNext)

> **Legal & Local-Only Notice:** This repository contains source code and build scripts only—no game binaries, keys, or copyrighted assets are included. You must supply an unpacked Xbox Series retail copy (`v1.0.2.1`) locally on disk.

---

### How It Works

Instead of emulating the entire Xbox Series console, `gta2pc` translates the game's layers directly to native PC APIs:

- **CPU & OS (`gta6rt`):** Runs the x86-64 game executable natively in user-space while shimming Xbox GDK and kernel calls to Windows or Wine/Proton.
- **Shaders (RDNA2 → SPIR-V):** Extracts and recompiles all **26,503** console GPU shaders into validated Vulkan SPIR-V modules.
- **Graphics & Ray Tracing:** Translates Xbox Direct3D 12 command lists, `PresentX` queues, and BVH4 acceleration structures onto desktop Vulkan.
- **Asset Pipeline:** Unpacks RPF9 archives, BCPack textures (DDS), and AWC audio streams locally during build time.

---

### Current Progress

**Playability:** World generation and playable Prologue verified on Linux (NVIDIA RTX 5060 Laptop GPU, driver `620.85.02`, Wine 11.23) via the `vodka`/`vkd3d-proton` path (`16.6–30.3 fps`, stick camera input working, 0 crashes over 600 s). Native `gta6rt` D3D12→Vulkan runtime includes the `VK_EXT_memory_budget` VRAM-to-sysmem fallback.

- ✅ **Boot & Menu Flow:** Intro videos and story-mode loading screen verified ([Linux/Proton report](docs/linux_proton.md))
- ✅ **World Generation & Prologue:** Exterior motel cutscene, prison yard credits, `PROLOGUE`, and interactive gameplay verified (`16.6` median / `25.7` max fps at `2,417–5,671 draws/frame`; `25.2–30.3 fps` interior; [Linux/Proton report](docs/linux_proton.md#nvidia-620x--wine-vram-budget-fallback-2026-12-24))
- ✅ **Shader Compilation:** **26,503 / 26,503** RDNA2 shaders converted to SPIR-V (`spirv-val` clean)
- ✅ **Asset Extraction:** **382,781** OBJ meshes, BC1–BC7 DDS textures, and **1,589** radio/AWC entries unpacked
- ⚠️ **Native `gta6rt` World Frame:** Core D3D12→Vulkan proxy, GPU BVH4 builder, and VRAM-budget fallback in place; full native `gta6rt` world frame verification ongoing

*(See [docs/architecture.md](docs/architecture.md) for full subsystem breakdowns and GPU compatibility tables.)*

---

### Installation

**Requirements:** Windows 10/11 (x64) or 64-bit Linux (Wine/Proton) • Vulkan 1.3 GPU • ~400 GB free disk space • Unpacked Xbox Series `1.0.2.1` directory (`MicrosoftGame.Config` + `.rpf` files).

> [!TIP]
> for precompiled versions (install and run) check github releases, however it is always recommended to build from source with those commands below to get the latest patches

- **Linux / macOS:**

```bash
curl -s https://raw.githubusercontent.com/BasGame1/gta6pc/refs/heads/main/scripts/install-linux.sh | bash 
```

- **Windows:**
```
curl -fsSL https://raw.githubusercontent.com/BasGame1/gta6pc/refs/heads/main/scripts/install-windows.bat -o "%TEMP%\install.bat" && call "%TEMP%\install.bat"
```

<details>
<summary><b>Build & Fork Notes</b></summary>
<br>

- **Submodules:** Always clone with `--recursive` so `third_party/rpf9-explorer` is fetched; GitHub's "Download ZIP" omits submodules.
- **Upstream Lineage:** `gta2pc` builds upon [NotRexed's Leonida](https://github.com/ItsNotRexed/Leonida) and [ubiquitarianism's Leonida Continued](https://github.com/ubiquitarianism/leonida), focusing on Linux/Proton execution and build reliability.

</details>

---

# AMD SUPPORT

> [!CAUTION]
> AMD support is **experimental** and Linux only

Experimental AMD support uses ([PengVIn](https://radicle.network/nodes/oak.radicle.garden/rad%3Az2K8fticzSEZb5PF9YDFk2GHY3V3b)) and is built automatically by the same installer when AMD is detected or `-a` is passed to the `init.sh`

For more info check [docs/amd.md](docs/amd.md).

---

### Mirrors & Community

- **GitHub:** https://github.com/BasGame1/gta6pc
- **GitLab:** https://gitlab.com/BasGame1/gta2pc
- **Telegram:** https://t.me/PixelifyNext
