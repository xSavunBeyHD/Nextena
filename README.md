# Nextena (v0.7.2)

An AMD Radeon & mid-range PC focused fork of the **VIctory** Xbox Series (Scarlett) D3D12 compatibility layer (built on `eikkapine/victory-amd`), engineered for **8 GB VRAM GPUs**, **16 GB RAM hosts**, and **HDD + NVMe hybrid storage**.

> **Important (Download & Hardware):**
> - **Do NOT click `Code -> Download ZIP` to run Nextena** — the source repo does not contain `victory.exe`. Download the pre-built binaries from **[Releases](../../releases)** (extract `core` + both `fidelityfx` zips into the **same** folder), or compile from source with Cargo.
> - **Requires Hardware Mesh Shaders (AMD RDNA 2 / RX 6000 series or newer).** Older **RDNA 1 (RX 5700 XT / 5600 XT / 5500 XT)**, Vega, and Polaris (RX 580) GPUs lack hardware Mesh Shaders (`DispatchMesh`) and cannot run.
> - Contains **no game content, assets, or proprietary binaries**. You must supply your own legally obtained Xbox Series files at runtime.

---

## Why Nextena?

Standard Windows D3D12 translation layers for unified-memory console titles tend to overflow 8 GB GPUs (triggering heavy WDDM PCIe paging), starve HDD/hybrid streaming queues, or leave roads, vehicles, and world surfaces black under VRAM pressure.

**Nextena** focuses on keeping constrained PCs playable, sharp, and OOM-free through five core subsystems:

### 1. DirectStorage Read-Coalescing, Smart HDD Elevator & SSD Overlay
- **Read Coalescing (`VICTORY_DSTORAGE_COALESCE=1`):** Merges adjacent DirectStorage file reads into contiguous batches (up to 2 MiB per read; 256 KiB gap threshold on HDD, 64 KiB on SSD), dramatically cutting disk seeks (200,000+ seeks saved in typical open-world driving sessions) with zero extra disk usage.
- **4-Tier Terrain & Map Priority + Smart HDD Elevator (`VICTORY_DSTORAGE_SMART_HDD=1`):** Prioritizes map, terrain, and road streaming requests ahead of background bulk reads and orders HDD seeks sequentially.
- **Selective NVMe SSD Overlay (`VICTORY_SSD_OVERLAY=<dir>`):** Lets you keep the main installation on a large HDD while transparently redirecting hot map/streaming directories onto a small NVMe SSD partition.

### 2. Zero-Black 2-Tier VRAM & Pressure-Guarded Texture Engine
- **Pressure-Budget Guard (`pressure_budget_ok`):** Admits fallback texture uploads only when reusable free pool space exists or live DXGI usage stays below budget — preventing 8 GB GPUs from spiraling into 8.5+ GB WDDM thrashing.
- **Zero-Black Low-Mip Fallback (`VICTORY_PRESSURE_LEVELS`):** When VRAM is temporarily full, textures upload at a reduced mip level instead of staying black, then automatically upgrade back to full sharpness through a 4x faster `REDUCED_UPGRADES` queue once room returns.
- **Guaranteed Road/Asphalt & Vehicle Decal Admission:** Under VRAM pressure, `Texture2DArray` road/asphalt/terrain splat layers (`<= 8 MiB`) and non-2D vehicle decals/probes/LUTs (`<= 512 KiB`) are admitted through dedicated bounded passes so roads and cars do not render as black patches.
- **UI / HUD / Pause Map Full-Res Protection (`is_screen_art`):** Non-power-of-two and uncompressed RGBA/BGRA screen art is kept at full resolution even when `VICTORY_TEXTURE_MAX` is active.
- **Hard VRAM Margin (`VICTORY_VRAM_MARGIN_MB`) & Configurable Pool Blocks (`VICTORY_POOL_BLOCK_MB`):** Enforces dedicated VRAM headroom (`budget - margin`) and supports 16 / 32 / 64 MiB texture pool blocks with sparse-block draining and unlocked free-pool reuse.

### 3. Memory & Shared RAM Efficiency (16 GB Host Safe)
- **Shared Command Allocator Pool (`VICTORY_ALLOCATOR_POOL=1`):** Reuses D3D12 command allocators across command lists (`VICTORY_ALLOCATOR_APPENDS`), cutting shared system RAM overhead by **2–3 GB**.
- **2-Tier Card-Buffer Reservation (`VICTORY_CARD_BUFFERS_FIRST=1`):** Reserves the top 35% of card-buffer VRAM for `>= 1 MiB` shader-written buffers so critical GPU buffers are not evicted by small transient allocations.
- **Persistent Texture Store (`VICTORY_TEXTURE_STORE`):** Caches detiled high-mip textures on disk and in a bounded RAM cache (`VICTORY_TEXTURE_STORE_RAM_MB`, safe 16 GB host cap) for faster startup clarity and revisit streaming.
- **Surgical `BufferSweep` & 12 ms Sweep Cap (`VICTORY_SWEEP_BUDGET_MS`):** Prevents long frame-time spikes during memory sweeps and stamps remapped pages in the port journal to eliminate respawn/remap buffer corruption.

### 4. Rendering, Stability & Input Fixes
- **Foxhound & `bymsec` Ports:** Per-pipeline completion tracking, in-place `join_ranges`, ambient floor (`VICTORY_AMBIENT_FLOOR`), and HDR clamp.
- **AMD OOM Hardening:** Fixes AMD `HostList::close` `E_FAIL` out-of-memory crashes and adds retry handling for `upload_buffer` OOM events.
- **XInput Deadzone & Controller Priority (`VICTORY_LT_DEADZONE`, `VICTORY_PAD_PRIORITY`):** Eliminates resting-trigger drift on controllers such as the Logitech F310.

### 5. One-Click GUI Launcher & CLI Manager
- **`scripts/Nextena_Launcher.ps1`:** Dark-themed Windows Forms launcher with hardware auto-detection (CPU threads, RAM, GPU VRAM via DXGI/registry, HDD/SSD media type, F310 detection), console profile selector, resolution/upscaler/Frame Gen controls, texture resolution & mip-pressure controls, Shader Warmer, and built-in Log Diagnostics report.
- **`scripts/Nextena_Manager.ps1`:** Interactive CLI tool for hardware inspection, auto-optimization, shader warming, and session telemetry diagnostics.

---

## Requirements

| Component | Minimum | Recommended |
| :--- | :--- | :--- |
| **GPU** | AMD RDNA2 (RX 6000) with Mesh Shaders, 8 GB VRAM | AMD RDNA3 (RX 7000) / RDNA4 (RX 9000), 16 GB+ VRAM |
| **RAM** | 16 GB + SSD pagefile | 32 GB |
| **Storage** | HDD + optional NVMe SSD overlay | NVMe SSD |
| **OS** | Windows 10 (64-bit) | Windows 11 (64-bit) |
| **Driver** | Current AMD Adrenalin | Current AMD Adrenalin |

> **Note:** Built and tuned specifically for **AMD Radeon (RDNA2/3/4)** on Windows D3D12. NVIDIA and Intel GPUs are not officially supported by this fork.

---

## Building from Source

Requires the Rust toolchain (`rust-toolchain.toml`) and MSVC build tools on Windows:

```powershell
git clone <your-repo-url>
cd Nextena
cargo build --release -p victory
```

The compiled binary will be placed at `target\release\victory.exe`.

For diagnostic builds:
```powershell
cargo build --profile diag -p victory --features diagnostics
```

---

## Quick Start

1. Place `victory.exe` alongside `scripts\Nextena_Launcher.ps1`, the `D3D12` Agility SDK folder, and the `fidelityfx` SDK folder.
2. Launch **`Nextena_Launcher.ps1`** (or run `victory.exe run --console series-s "<path>\game_scarlett_master.exe" --execute`).
3. Click **Sec...** next to **Oyun Klasoru** and select the folder containing your own `game_scarlett_master.exe` and `MicrosoftGame.config`.
4. Click **Shader Isit** (Warm Shaders) once before your first session.
5. Click **OYUNU BASLAT**.

All settings are saved to `victory.ini` next to the launcher. Every run writes `logs\run-<timestamp>.log`, `logs\frames-<timestamp>.csv`, and `logs\settings-<timestamp>.txt`.

---

## Nextena Environment Variables Reference

All switches can be set in the environment or in `victory.ini` under `Extra=KEY=VAL;...`:

### Storage & DirectStorage
| Variable | Default | Description |
| :--- | :--- | :--- |
| `VICTORY_DSTORAGE_COALESCE` | `1` | Coalesce adjacent DirectStorage reads up to 2 MiB (cuts HDD/SSD seeks) |
| `VICTORY_DSTORAGE_SMART_HDD` | `1` | Smart HDD elevator + 4-tier terrain/map streaming priority |
| `VICTORY_DSTORAGE_HDD_CONCURRENCY` | `2` | Concurrent DirectStorage I/O queues on HDD |
| `VICTORY_DSTORAGE_STAGING_MB` | `64` | DirectStorage staging buffer size in MiB |
| `VICTORY_SSD_OVERLAY` | *(unset)* | Optional NVMe SSD overlay directory (e.g. `D:\VIctory_SSD_Map`) |

### Textures, VRAM & Streaming
| Variable | Default | Description |
| :--- | :--- | :--- |
| `VICTORY_TEXTURE_MAX` | `1024` (auto) | Max 2D texture dimension (`0` = uncapped original, `512`/`768`/`1024`/`2048`) |
| `VICTORY_TEX_PARK` | `0` (`1` in launcher) | Park full-res overflow textures in D3D12 `MEMORY_POOL_L0` system RAM instead of downgrading to blurry mips when 8 GB VRAM fills |
| `VICTORY_TEX_PARK_MAX_MB` | `2560` (16GB) / `4096` | Max MiB for L0 parked texture pool (`256`–`16384`, respects shared-GPU headroom & RAM pressure) |
| `VICTORY_PRESSURE_LEVELS` | `2` | Mip levels skipped under VRAM pressure (`0` = off, `1` = sharp fallback, `2` = 8 GB balanced) |
| `VICTORY_VRAM_MARGIN_MB` | `0` | Hard dedicated VRAM headroom below DXGI budget (e.g. `256`–`384` on 8 GB GPUs) |
| `VICTORY_TEXTURE_ROOM_PERCENT` | auto | VRAM budget % ceiling for admitting new textures (`50`–`97`) |
| `VICTORY_TEXTURE_KEEP_PERCENT` | auto | VRAM budget % watermark before idle textures are evicted (`40`–`95`) |
| `VICTORY_TEXTURE_AWAY_MS` | `10000` | Idle time (ms) before unseen textures are eligible for eviction (`3500`–`4000` for fast driving on 8 GB) |
| `VICTORY_EARLY_TEXTURES_MS` | `12` | Per-frame time budget (ms) for early bindless texture pre-uploads (e.g. `45`) |
| `VICTORY_TEXTURE_STAGE_MS` | `250` | Max time (ms) per staging pass before deferring backlog (e.g. `500`) |
| `VICTORY_TEXTURE_LOOK_MS` | `350` | Polling interval (ms) for pending texture descriptor slots (e.g. `120`) |
| `VICTORY_TEXTURE_STORE` | *(unset)* | Folder path for persistent detiled texture cache |
| `VICTORY_TEXTURE_STORE_RAM_MB` | auto | In-memory cap (MiB) for `VICTORY_TEXTURE_STORE` (`64`–`8192`) |
| `VICTORY_POOL_BLOCK_MB` | `64` | Texture pool heap block size in MiB (`16`, `32`, or `64`) |

### Memory, Buffers & Lighting
| Variable | Default | Description |
| :--- | :--- | :--- |
| `VICTORY_ALLOCATOR_POOL` | `0` | Enable shared D3D12 command allocator pool (`1` saves 2–3 GB shared RAM) |
| `VICTORY_ALLOCATOR_APPENDS` | `32` | Max command allocator pool depth |
| `VICTORY_CARD_BUFFERS_FIRST` | `0` | Prioritize shader-written card buffers in VRAM (2-tier 35% reservation) |
| `VICTORY_SWEEP_BUDGET_MS` | `0` | Max ms per frame spent in `BufferSweep` (e.g. `12`) |
| `VICTORY_AMBIENT_FLOOR` | `0.0` | Minimum ambient lighting floor (e.g. `0.32`, ported from `bymsec`) |
| `VICTORY_FIDELITYFX_FRAMEGEN` | `0` | AMD FidelityFX Frame Generation (`0` = Off, `1` = FSR 3 FG, `4` = FSR 4 FG) |
| `VICTORY_FSR_VERSION` | auto | Force FSR version (`3` for FSR 3.1 on RDNA2/3) |

### Input
| Variable | Default | Description |
| :--- | :--- | :--- |
| `VICTORY_LT_DEADZONE` | `0` | Left-trigger deadzone (`0`–`200`, e.g. `115` for Logitech F310 resting drift) |
| `VICTORY_PAD_PRIORITY` | `0` | Preferred XInput controller index |

---

## Controls

| Key | Action | Controller |
| :--- | :--- | :--- |
| `W A S D` | Move | Left stick |
| `Mouse` | Look (`F2` or `~` toggles mouse look; `Esc` frees cursor) | Right stick |
| `Left Click` / `Right Click` | Fire / Aim | `RT` / `LT` |
| `Shift` / `Space` / `Ctrl` | Sprint / Jump / Crouch & Horn | `A` / `X` / `L3` |
| `F` / `Q` / `R` | Enter-Exit Vehicle / Cover-Handbrake / Reload | `Y` / `RB` / `B` |
| `Tab` / `Mouse Wheel` | Weapon wheel | `LB` |
| `E` / `M` / `Z` / `G` | Interact / Phone / Minimap / Context | D-pad |
| `V` / `C` | Camera / Look behind | `View` / `R3` |
| `F3` | Toggle performance HUD overlay | — |
| `F11` / `Alt+Enter` | Toggle borderless fullscreen | — |

---

## Changelog

- **v0.7.2:** Fixed black roads/buildings after L0 `PARKED` reached its `768 MB` 16 GB RAM cap by allowing `TEXTURES` pool placement while DXGI `used < budget` (only deferring via `ParkDeferred` when `used >= budget`).
- **v0.7.1:** Fixed `0x80070057` prelude crash when `VICTORY_TEX_PARK=1` reached its L0 shared-RAM ceiling by introducing `PoolTexture::ParkDeferred` (prevents `CreateCommittedResource` storm fallback in `resource.rs`) and widened L0 shared-RAM headroom (`shared_budget / 6`, `1024 MiB` min keep-free).
- **v0.7.0:** Added **L0 Parked Textures (`VICTORY_TEX_PARK=1`, `VICTORY_TEX_PARK_MAX_MB`)** adapted from Darner's `DARNER_TEX_PARK` architecture — when 8 GB VRAM reaches its `512 MB` safety margin, new textures are placed whole at 100% original resolution in D3D12 `MEMORY_POOL_L0` system RAM (`D3D12_HEAP_TYPE_CUSTOM`, GPU-sampleable) instead of turning blurry or black, with `park_tex_mb` telemetry in heartbeats and automatic shared-memory headroom guards.
- **v0.6.1:** Fixed `resource::room_now()` subtracting fragmented `pool::texture_room()` from DXGI `used` (eliminates the `9+ GB` VRAM overflow and `0 given them back` mip-upgrade lockup on 8 GB GPUs); added pre-flight GPU Mesh Shader / missing-DLL checks and early-exit crash log popup in `Nextena_Launcher.ps1`.
- **v0.6.0:** Added **Async Texture Vault (`texstore` v2)** — background startup thread pre-loads cached `.lv` texture blobs into RAM up to `VICTORY_TEXTURE_STORE_RAM_MB` (newest first, memory-pressure aware) for 0 ms disk/detile hits, plus a bounded FIFO `KeptCache` so newly visited districts stay hot in RAM.
- **v0.5.6:** Fixed texture-pool fragmentation bypass in `pressure_budget_ok` via `pool::texture_contiguous_room` (prevents silent 16 MiB `CreateHeap` allocations past 100% VRAM budget), added 64 KiB placement alignment + `screen_art` VRAM headroom guard, doubled `let_go_idle` pressured sweep throughput (`32,768` window / `750 ms` cooldown), and tuned 8 GB defaults (`384 MB` margin, `82%` room / `58%` keep) to eliminate WDDM PCIe `copying back` stalls.
- **v0.5.5:** Guarded pressure uploads with `pressure_budget_ok` to prevent 8.5 GB VRAM overflow on 8 GB GPUs; added `Nextena_Launcher.ps1` & `Nextena_Manager.ps1` with uncapped (`0`) texture mode, fast eviction/pre-upload tuning, and fixed `UpscaleQuality`/`FrameGen`/`RayTracing` forwarding.
- **v0.5.4:** Admitted `Texture2DArray <= 8 MiB` under VRAM pressure to prevent black asphalt/road surfaces.
- **v0.5.3:** Widened reduced & non-2D vehicle/decal pressure budgets to eliminate black car patches.
- **v0.5.2:** 4x faster `REDUCED_UPGRADES` mip restoration + safe 16 GB RAM cap for `VICTORY_TEXTURE_STORE`.
- **v0.5.1:** 2-Tier card-buffer VRAM reservation (top 35% reserved for `>= 1 MiB` shader-written buffers).
- **v0.5.0:** DirectStorage read coalescing (`VICTORY_DSTORAGE_COALESCE`) + zero-black low-mip texture policy (`VICTORY_PRESSURE_LEVELS`).
- **v0.4.6:** Unlocked reusable free texture pool room, surgical `BufferSweep` remap watch, and journal-stamped remapped pages.
- **v0.4.5:** Fixed Logitech F310 resting-trigger drift and respawn remap/descriptor/WC buffer corruption.
- **v0.4.4:** Added `VICTORY_LT_DEADZONE`, `VICTORY_PAD_PRIORITY`, 12 ms sweep cap, `VICTORY_VRAM_MARGIN_MB`, `is_screen_art` UI/map full-res protection, and 4-tier terrain/map DirectStorage priority.
- **v0.4.3:** Added configurable `VICTORY_POOL_BLOCK_MB` (16/32/64 MiB) and `VICTORY_CARD_BUFFERS_FIRST`.
- **v0.4.2:** Ported `bymsec` ambient floor + HDR clamp + shared command allocator pool (`-2..3 GB` shared RAM).
- **v0.4.1:** Ported Foxhound per-pipeline completion (`effe3e3`) and in-place `join_ranges` (`c4a74c1`).
- **v0.4.0:** Ported `VICTORY_SSD_OVERLAY` + `VICTORY_DSTORAGE_SMART_HDD` elevator; fixed AMD `HostList::close` `E_FAIL` OOM crash and added `upload_buffer` OOM retry.

---

## Credits

Built on **[Marvisak/VIctory](https://github.com/Marvisak/VIctory)** and **[eikkapine/victory-amd](https://github.com/eikkapine/victory-amd)**, incorporating community improvements and ideas from **Foxhound**, **bymsec**, **RAZDA4A-XEN**, **VIctory-NVIDIA**, **VIctory-vitesse**, **hazza**, **LibsMQG/hle-d3d12-amd**, **VIctory-RX7600**, and **OP-lite**. See [THIRD-PARTY.md](THIRD-PARTY.md) where bundled.

## License

Licensed under **GNU GPL-3.0** — see [LICENSE](LICENSE). Not affiliated with or endorsed by Microsoft or AMD.
