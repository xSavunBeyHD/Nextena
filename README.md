# Nextena v1.2.0

**Xbox Series (Scarlett) D3D12 uyumluluk katmanı — AMD RDNA 2+ / 8 GB VRAM / 16 GB RAM / HDD+SSD sistemler için optimize edilmiş.**

> **Önemli (İndirme ve Donanım):**
> - **Kaynak kodu ZIP indirip çalıştırmayın** — `victory.exe` kaynak repoda yok. Hazır binary'ler için **[Releases](../../releases)** sayfasına gidin (`core` + her iki `fidelityfx` ZIP'i **aynı klasöre** çıkarın) ya da Cargo ile derleyin.
> - **Donanım Mesh Shader (AMD RDNA 2 / RX 6000 serisi ve üstü) ZORUNLUDUR.** Eski **RDNA 1 (RX 5700 XT / 5600 XT / 5500 XT)**, Vega, ve Polaris (RX 580) GPU'lar `DispatchMesh` desteklemez ve **çalışmaz**.
> - **Hiçbir oyun içeriği, asset veya mülkiyet binary içermez.** Kendi yasal olarak edindiğiniz Xbox Series dosyalarını çalışma anında sağlamalısınız.

---

## Nextena Nedir?

Nextena, birleşik bellekli konsol oyunlarını Windows D3D12'ye çeviren bir uyumluluk katmanıdır. Standart katmanlar 8 GB GPU'larda WDDM PCIe sayfalamasıyla boğulur, HDD/hibrit akış kuyruklarını aç bırakır veya VRAM baskısı altında yollar/araçlar/dünya yüzeylerini siyah bırakır.

**Nextena** kısıtlı PC'lerin oynanabilir, net ve OOM-siz kalmasını sağlayan beş çekirdek alt sistemle odaklanır.

---

## Sistem Gereksinimleri

| Bileşen | Minimum | Önerilen |
| :--- | :--- | :--- |
| **GPU** | **AMD RDNA 2 (RX 6000 serisi) — Mesh Shader zorunlu**, 8 GB VRAM | AMD RDNA 3 (RX 7000) / RDNA 4 (RX 9000), 16 GB+ VRAM |
| **RAM** | 16 GB + SSD pagefile (sanal bellek) | 32 GB |
| **Depolama** | HDD + isteğe bağlı NVMe SSD overlay | NVMe SSD |
| **İşletim Sistemi** | Windows 10 (64-bit) | Windows 11 (64-bit) |
| **Sürücü** | Güncel AMD Adrenalin | Güncel AMD Adrenalin |

> **Not:** Bu fork **AMD Radeon (RDNA 2/3/4)** üzerinde Windows D3D12 için derlenip test edilmiştir. NVIDIA ve Intel GPU'lar resmi olarak desteklenmez.

### ❌ Çalışmayan GPU'lar (Zaman Kaybetmeyin)
- **RX 580 / RX 570 / RX 560 (Polaris)** — Mesh Shader yok
- **RX Vega 64 / 56 / Frontier (Vega)** — Mesh Shader yok
- **RX 5700 XT / 5600 XT / 5500 XT (RDNA 1)** — Mesh Shader yok

---

## 3 Adımda Kurulum (Yeni Başlayanlar İçin)

1. **1-Click Setup (Recommended):** Download `Nextena-v1.2.0-Setup.zip` from [Releases](../../releases), extract anywhere, and double-click `Nextena_Setup.bat`. The animated WPF Launcher will automatically download the latest `core` + FidelityFX FSR 3/4 packs from GitHub into `C:\Nextena` and create a Desktop shortcut.
   *(Manual install: extract `Nextena-v1.2.0-core-windows-x64.zip` + `Nextena-v1.0.0-fidelityfx-fsr3.zip` + `Nextena-v1.0.0-fidelityfx-fsr4.zip` into the same folder.)*
2. **Aç:** `Nextena_Baslat.bat` (veya `Nextena_Launcher.ps1`) dosyasına çift tıklayın. Karanlık temalı pencere açılacak.
3. **Oyna:** "Oyun Klasörü" yanındaki **Seç...** butonuna basın, `game_scarlett_master.exe` ve `MicrosoftGame.config` dosyasının olduğu klasörü seçin. İsterseniz **Shader Isıt** butonuna bir kere basın (ilk açılışta 1–2 dk sürer), sonra **OYUNU BAŞLAT** deyin.

> Tüm ayarlar `victory.ini` dosyasına kaydedilir. Her çalıştırmada `logs\run-<zaman>.log`, `logs\frames-<zaman>.csv`, `logs\settings-<zaman>.txt` oluşturulur.

---

## What's New in v1.2.0 (Performance, Stutter & Fast Texture Streaming Pack)

- **Fast LIFO Texture Streaming (`VICTORY_FAST_TEX_STREAM=1`) + Bit-Exact `bcpack` Speedup + Non-Blocking Texture Refresh (`VICTORY_TEXTURE_NO_WAIT=1`):**
  - While VRAM headroom is available (`room == true`), raises per-frame reduced-mip upgrades 3× (`128 -> 384`), doubles due texture slot pumping (`4096 -> 8192`), and prioritizes nearest-camera reduced upgrades via LIFO (`push_front`).
  - Bit-exact `#[inline(always)]` + model index hoisting on `bcpack.rs` hot decoding loops (`Lane::step`, `bucket_of`).
  - Enables `VICTORY_TEXTURE_NO_WAIT=1` by default in `8 GB Safe` (verified A/B on RX 6600: cuts `title_memory_reading` remap-lock waits from `53.6 ms` avg / `1,070.6 ms` max down to **`0.00 ms`**, lowers total texture refresh time by **70%** (`65.8 ms -> 19.7 ms`), and halves steady-state `>250 ms` hitches from `1.09%` to **`0.50%`** with `p99 = 197.7 ms`).
- **High-Resolution Event-Based Frame Pacer & `VICTORY_EVEN_PACING=1`:**
  - Replaces busy-spin frame pacing waits with a Win32 high-resolution waitable timer (`CREATE_WAITABLE_TIMER_HIGH_RESOLUTION` with a `250 µs` spin tail), reducing background CPU burn while keeping sub-millisecond cadence.
  - Adds optional `VICTORY_EVEN_PACING=1` (toggleable in Launcher **Display & Controls**) that re-anchors the pacing clock phase after late frames to smooth out FSR 3 Frame Generation judder.
- **Hybrid-GPU Laptop Protection:**
  - Uses `IDXGIFactory6::EnumAdapterByGpuPreference(DXGI_GPU_PREFERENCE_HIGH_PERFORMANCE)` and filters for SM 6.6 + `OPTIONS7` Mesh Shaders + `OPTIONS12` Enhanced Barriers so laptops automatically pick the discrete GPU over integrated graphics (while still respecting manual `VICTORY_ADAPTER` overrides).
- **One-Shot PSO Drop Protection, 16 GB RAM Worker Cap & Per-Driver Pipeline Cache:**
  - `VICTORY_PIPELINE_RETRY_WAIT_MS=250`: any graphics PSO already skipped once under `VICTORY_PIPELINE_WAIT_MS=8` receives a one-shot `250 ms` floor on retry so critical BRDF/LUT/sky pipelines never stay missing.
  - Automatically caps shader compiler workers to max `4` on systems with `<= 16 GB` RAM when `VICTORY_PIPELINE_WORKERS` is unset, preventing memory-pressure stalls during compilation.
  - `VICTORY_LIBRARY_PER_DRIVER=1`: keys the host pipeline library cache by adapter PCI vendor/device ID and driver version (`host-pipelines-<vendor>-<device>-<driver>.bin`) to avoid stale-cache stalls after GPU driver updates.
- **1-Click Windows Defender Cache Exclusion (Launcher Tools Tab):**
  - Adds one-click **Add / Remove Windows Defender Cache Exclusion** buttons in the Launcher's Tools tab (elevated via UAC strictly for the `cache\` directory, full TR/EN support).
- **Upgraded `8 GB Safe` Default Profile:**
  - Verified crispness & lighting defaults: `VICTORY_TEXTURE_MAX=1024` (2× sharper textures at the same frame time), `VICTORY_VRS=0`, balanced ambient (`VICTORY_AMBIENT=0.65`, `VICTORY_AMBIENT_FLOOR=0.22`, `VICTORY_AMBIENT_SETTLE=400,0`), `VICTORY_FAST_TEX_STREAM=1`, `VICTORY_TEXTURE_NO_WAIT=1`, and `VICTORY_LIBRARY_PER_DRIVER=1`.

---

## What's New in v1.1.0 (Animated WPF Launcher, Hardware VRS & Unified AMD + NVIDIA RTX)

- **1-Click Setup, Auto-Updater & Animated WPF Launcher (`Nextena_Setup.bat` + `Nextena_Launcher.ps1`):**
  - Zero extra runtimes required (built-in Windows 10/11 .NET WPF with 60 FPS GPU-accelerated Storyboard animations, borderless dark glassmorphism, dynamic AMD Crimson / NVIDIA Emerald neon accents, dark themed `ComboBox` & animated pill toggle switches, and live **TR | EN** language toggle).
  - Automatically downloads the latest `core` release + FidelityFX FSR 3/4 packs (with automatic cross-release fallback for FSR assets), preserves `victory.ini` and saves on updates, and creates a Desktop shortcut.
  - Built-in Hardware Health Panel (GPU Mesh Shaders, RAM & Page File helper, HDD/SSD auto-detection, VC++ 2015–2022 check), 3 one-click profiles, Last Run Summary card, and searchable `VICTORY_*` Advanced tab.
- **Hardware Variable Rate Shading Tier 1 (`VICTORY_VRS=0|1|2`):**
  - Queries `D3D12_FEATURE_DATA_D3D12_OPTIONS6` (`VariableShadingRateTier`) on startup and applies `ID3D12GraphicsCommandList5::RSSetShadingRate` (`1` = balanced `2x1`, `2` = aggressive `2x2`, default `0` = off) strictly to 3D color+depth geometry passes while forcing `1x1` on UI, HUD, text, minimap, and post-process/FSR passes.
  - Verified on RX 6600 (`tier=2`, `VICTORY_VRS=1`): zero crashes, zero visual artifacts, `0` emergency reclaims even at 26,140 peak draws.
- **Unified AMD RDNA 2+ & NVIDIA RTX 2000+ (Beta) Build:**
  - Single unified binary supporting AMD RDNA 2/3/4 (with fixed `set_vendor` ordering so `is_rdna=true` is always active) and NVIDIA RTX 2000+ Beta (Wave32 translation, `VICTORY_F16_NEAREST=1`, FSR 3 compatible), plus all `v1.0.1` stability fixes (`VICTORY_PORT_PLACE_RETRY=1`, `VICTORY_PIPELINE_WAIT_MS=8`, `VICTORY_PIPELINE_WARMUP_FRAMES=300`, `VICTORY_BVH_FENCES=0`).

---

## What's New in v1.0.1 (Stability & Frame-Time Update)

- **Startup `in_place` CBV Heap Race Fix (`VICTORY_PORT_PLACE_RETRY=1`):** Retries in-place title buffer and window placement (up to 4 attempts) when an unrelated concurrent `remap_epoch` bump races with `place_for`. Prevents the 182 MB primary 32-bit graphics heap (`0xb10000`) from permanently falling back to a carded copy on startup (recovers on attempt 2 in ~0.18 ms), keeping Port 5 at ~20,000 `in_place` CBVs/frame and dropping `Copyback` from ~35 ms to **6.1 ms**.
- **Per-Frame Graphics PSO Wait Budget (`VICTORY_PIPELINE_WAIT_MS=8`, `VICTORY_PIPELINE_WARMUP_FRAMES=300`):** Preserves a `500 ms` warmup floor for the first 300 frames, then caps per-frame graphics PSO waits at `8 ms` while keeping Compute and Screen passes intact—eliminating most >1 s gameplay hitches after minute 2.
- **AMD RDNA Vendor Ordering Fix:** Moved `set_vendor` ahead of `OPTIONS1` / RDNA capability detection in `host.rs` so `is_rdna=true` is reliably active on AMD RX 6000+ GPUs.
- **BVH Fence Default (`VICTORY_BVH_FENCES=0`) & Balanced Night Lighting:** Restored `VICTORY_BVH_FENCES=0` as default to avoid unnecessary GPU overhead on AMD RDNA, and tuned default `victory.ini` ambient parameters (`VICTORY_AMBIENT=0.55`, `VICTORY_AMBIENT_AIR=0.75`, `VICTORY_AMBIENT_FLOOR=0.14`, `VICTORY_AMBIENT_SETTLE=400,0`) to prevent blown-out night streetlight/bridge glare.
- **Verified (RX 6600 8 GB, 17.2 min continuous drive):** `0` crashes, `0` emergency reclaims, `p50 = 63.0 ms` at avg `5,081` draws (`63.4–63.8 ms` at `6.5k–7.5k` draws), `Preparing = 32.4 ms`, `Copyback = 6.1 ms`.

---

## Gerçek Test Sonuçları (v1.0.0)

**Test Platformu:** `RX 6600 (8 GB VRAM) + i5-14400F + 16 GB DDR4-3000 + HDD (oyun) + NVMe SSD (sistem) + Windows 11 24H2`

| Metrik | v0.7.4 (Önceki) | **v1.0.0 (Bu Sürüm)** | Değişim |
| :--- | :--- | :--- | :--- |
| **OOM / Reclaim olayları (26+ dk)** | 254 | **0–1** | **%99.6 ↓** |
| **Shared GPU Bellek Kullanımı** | %103 (taşma) | **%83** | **Güvenli bölge** |
| **VRAM Kullanımı (DXGI used)** | 7.8 GB | **5.8 GB** | **2 GB ↓** |
| **Native FPS (Yoğun Şehir)** | 10.7 | **17.1** | **+60 %** |
| **FSR 3 Quality + FG (Görüntülen FPS)** | ~16–18 | **~26–29** | **+60 %** |
| **Çökme (GPU Device Removed)** | 3 / 30 dk | **0 / 26+ dk** | **Sıfır** |
| **Shader Derleme Takılmaları** | Sık | **Precompile ile 1. açılışta tek sefer** | — |

> Ölçümler `VICTORY_EMERGENCY_CLEAR_DYNAMIC_SLOTS=1`, `VICTORY_POOL_SMALL=1`, `VICTORY_CARD_METER=0`, `x86-64-v3` release derlemesi ile elde edilmiştir. Frame Generation (FG) kapalıyken **Native FPS**, FG açıkken **Görüntülen FPS** olarak raporlanmıştır.

---

## v1.0.0 Neler Getiriyor? (5 Alt Sistem)

### 1. **Dinamik Slot Bellek Temizliği** (`VICTORY_EMERGENCY_CLEAR_DYNAMIC_SLOTS=1`)
- Boşta kalan dinamik descriptor slot'ları anında serbest bırakır (`release`/`release_batch` → `keep(slot, None)`).
- `clear_free_dynamic_slots()` sadece boş slotları tarar (bit=0), 235k slot/frame → sadece değişenler.
- `emergency_reclaim` sıralaması: settle → göm → boş slotları temizle → TLS flush → `let_go_idle` → final göm.
- **Sonuç:** 254 reclaim/26dk → **0–1**, frame time 121 ms → 81 ms (yoğun şehir).

### 2. **4 KiB Küçük Doku Havuzu** (`VICTORY_POOL_SMALL=1`)
- 4 KiB altındaki buffer'lar için `D3D12_SMALL_RESOURCE_PLACEMENT_ALIGNMENT` ile yerleştirme.
- 64 KiB blok hacminde %96 daha az iç parçalanma.
- **Sonuç:** Sıfır çökme/reclaim, şehir frame time 121→81 ms.

### 3. **Zero-Black 2-Katmanlı VRAM + L0 Doku Parkı** (`VICTORY_TEX_PARK=1`, `VICTORY_TEX_PARK_MAX_MB=1024`)
- VRAM %95'e dayandığında (8 GB'de ~512 MB marj) tam çözünürlüklü dokular `MEMORY_POOL_L0` sistem RAM'ine (GPU-okunabilir) park edilir — **siyah/bulanık düşmezler**.
- VRAM boşaldığında 4x hızlı `REDUCED_UPGRADES` kuyruğu ile otomatik tam çözünürlüğe yükseltme.
- Yol/asfalt (`Texture2DArray ≤ 8 MiB`) ve araç dekal/probe/LUT (`≤ 512 KiB`) baskı altına asla alınır.
- **Sonuç:** Shared GPU %103 → **%83**, VRAM 7.8 → **5.8 GB**.

### 4. **DirectStorage HDD/SSD Overlay** (`VICTORY_DSTORAGE_SMART_HDD=1`, `VICTORY_DSTORAGE_COALESCE=1`)
- Bitişik DirectStorage okumalarını 2 MiB'a kadar birleştirir (HDD'de 256 KiB, SSD'de 64 KiB eşik).
- 4-öncelikli terrain/harita/yol akışı + akıllı HDD asansörü (sıralı seek).
- İsteğe bağlı NVMe SSD overlay (`VICTORY_SSD_OVERLAY`) ile ana oyun HDD'de, sıcak veriler NVMe'de.
- **Sonuç:** Tipik açık dünya sürüşünde **200.000+ seek tasarrufu**.

### 5. **FSR 3.1.6 + CPU Hızlandırmaları**
- FSR 3.1.6 Upscale + Frame Generation (HUD-sız `HUDLessColor` 3-yuvalı RGBA8 ring).
- `x86-64-v3` (AVX2/FMA) release derlemesi → CPU tarafında %15-20 daha hızlı descriptor/mirror/copy yolları.
- `VICTORY_CARD_METER=0` ile profilirme atomik/TLS/Instant::now giderleri sıfırlanır.
- **Sonuç:** Native 10.7 → **17.1 FPS**, FG ile **~26–29 FPS**.

---

## Sık Sorulan Sorular (FAQ)

| Sorun | Neden / Çözüm |
| :--- | :--- |
| **İlk açılışta 1–2 dakika "Shader Isıt" / takılma oluyor** | Normaldir. Oyun shader'ları D3D12'ye çevriliyor ve disk önbelleğine yazılıyor (`Precompile=On` iken tek seferlik). Sonraki açılışlarda anında başlar. |
| **"Shared GPU Memory %100+" uyarısı / siyah dokular** | `VICTORY_TEX_PARK=1` ve `VICTORY_TEX_PARK_MAX_MB=1024` (veya 16 GB RAM'de 2048) açın. L0 sistem RAM parkı devreye girer. |
| **Sanal bellek (pagefile) hatası / OOM** | Windows Ayarlar → Gelişmiş sistem ayarları → Performans → Gelişmiş → Sanal bellek → Değiştir → **Tüm sürücüler için otomatik yönet** KAPALI → NVMe SSD'de **Sabit boyut: 16384 MB (16 GB)** min/max. |
| **"Unsupported GPU / Mesh Shader yok" hatası** | RX 580, Vega, RX 5700 XT (RDNA 1) Mesh Shader desteklemez. Nextena bu kartlarda **çalışmaz**. RX 6000+ gerekir. |
| **Araç yakını gidince siyah oluyor, yumruk atınca düzelir** | Uninitialized RT/UAV belleği olabilir. `VICTORY_SANITIZE_NAN=1` (gelişmiş ayarlarda) dener misiniz? |
| **FPS yine düşük** | `VICTORY_TEXTURE_MAX=512` düşürün, `VICTORY_TEXTURE_AWAY_MS=4000` hızlandırın, `VICTORY_EARLY_TEXTURES_MS=45` açın. |
| **Log dosyaları nerede?** | `Nextena-v04_App\logs\` klasöründe `run-<timestamp>.log`, `frames-<timestamp>.csv`, `settings-<timestamp>.txt`. |

---

## Gelişmiş Ayarlar

<details>
<summary><strong>Tüm <code>VICTORY_*</code> ortam değişkenleri (katlanabilir tablo)</strong></summary>

### Depolama ve DirectStorage
| Değişken | Varsayılan | Açıklama |
| :--- | :--- | :--- |
| `VICTORY_DSTORAGE_COALESCE` | `1` | Bitişik DirectStorage okumalarını 2 MiB'a kadar birleştirir (HDD/SSD seek azaltır) |
| `VICTORY_DSTORAGE_SMART_HDD` | `1` | Akıllı HDD asansörü + 4-öncelikli terrain/harita/yol akışı |
| `VICTORY_DSTORAGE_HDD_CONCURRENCY` | `2` | HDD'de eşzamanlı DirectStorage I/O kuyruk sayısı |
| `VICTORY_DSTORAGE_STAGING_MB` | `64` | DirectStorage staging buffer boyutu (MiB) |
| `VICTORY_SSD_OVERLAY` | *(yok)* | İsteğe bağlı NVMe SSD overlay dizini (örn. `D:\Nextena_SSD_Map`) |

### Dokular, VRAM ve Akış
| Değişken | Varsayılan | Açıklama |
| :--- | :--- | :--- |
| `VICTORY_TEXTURE_MAX` | `1024` (oto) | Maks 2D doku boyutu (`0` = orijinal, `512`/`768`/`1024`/`2048`) |
| `VICTORY_TEX_PARK` | `0` (launcher `1`) | VRAM dolduğunda tam çözünürlük dokuları L0 sistem RAM'ine park et (siyah/bulanık engeller) |
| `VICTORY_TEX_PARK_MAX_MB` | `2560` (16GB) / `4096` | L0 park havuzu üst sınırı MiB (`256`–`16384`, paylaşımlı-GPU başlığına saygılı) |
| `VICTORY_PRESSURE_LEVELS` | `2` | VRAM baskısı altındaki mip atlama (`0`=kapalı, `1`=keskin fallback, `2`=8 GB dengeli) |
| `VICTORY_VRAM_MARGIN_MB` | `0` | DXGI bütçesi altına sabit VRAM marjı (8 GB'de `256`–`384` önerilir) |
| `VICTORY_TEXTURE_ROOM_PERCENT` | auto | Yeni doku kabul VRAM bütçe yüzdesi (`50`–`97`) |
| `VICTORY_TEXTURE_KEEP_PERCENT` | auto | Boşta dokuların atılma başlangıç yüzdesi (`40`–`95`) |
| `VICTORY_TEXTURE_AWAY_MS` | `10000` | Görünmeyen dokuların atılmaya uygun olma süresi ms (`3500`–`4000` hızlı sürüşte) |
| `VICTORY_EARLY_TEXTURES_MS` | `12` | Kare başına erken bindless doku ön-yükleme bütçesi ms (örn. `45`) |
| `VICTORY_TEXTURE_STAGE_MS` | `250` | Staging geçişi başına max ms, sonrası backlog'a düşer (örn. `500`) |
| `VICTORY_TEXTURE_LOOK_MS` | `350` | Bekleyen doku descriptor yuvaları anket aralığı ms (örn. `120`) |
| `VICTORY_TEXTURE_STORE` | *(yok)* | Kalıcı detile önbellek klasör yolu |
| `VICTORY_TEXTURE_STORE_RAM_MB` | auto | `VICTORY_TEXTURE_STORE` RAM üst sınırı MiB (`64`–`8192`) |
| `VICTORY_POOL_BLOCK_MB` | `64` | Doku havuzu blok boyutu MiB (`16`, `32`, `64`) |

### Bellek, Buffer ve Işık
| Değişken | Varsayılan | Açıklama |
| :--- | :--- | :--- |
| `VICTORY_ALLOCATOR_POOL` | `0` | Paylaşımlı D3D12 command allocator havuzu (`1` = 2–3 GB paylaşımlı RAM tasarrufu) |
| `VICTORY_ALLOCATOR_APPENDS` | `32` | Command allocator havuz derinliği |
| `VICTORY_CARD_BUFFERS_FIRST` | `0` | Shader-yazılı buffer'ları VRAM'de öncelikli tut (2-katmanlı %35 rezervasyon) |
| `VICTORY_SWEEP_BUDGET_MS` | `0` | Kare başına `BufferSweep` max ms (örn. `12`) |
| `VICTORY_AMBIENT_FLOOR` | `0.0` | Minimum ambient ışık tabanı (örn. `0.32`, `bymsec` portu) |
| `VICTORY_FIDELITYFX_FRAMEGEN` | `0` | AMD FidelityFX Frame Gen (`0`=Kapalı, `1`=FSR 3 FG, `4`=FSR 4 FG) |
| `VICTORY_FSR_VERSION` | auto | Zorunlu FSR sürümü (`3` = FSR 3.1 RDNA2/3'te) |

### Girdi
| Değişken | Varsayılan | Açıklama |
| :--- | :--- | :--- |
| `VICTORY_LT_DEADZONE` | `0` | Sol tetik ölü bölge (`0`–`200`, Logitech F310 için `115`) |
| `VICTORY_PAD_PRIORITY` | `0` | Tercih edilen XInput denetleyici indeksi |

### Geliştirici / Tanılama
| Değişken | Varsayılan | Açıklama |
| :--- | :--- | :--- |
| `VICTORY_SANITIZE_NAN` | `0` | Pixel shader SV_Target0..7 çıkışlarında Inf/NaN → 0.0 (IEEE-754 üs=0xFF yakalar, mantissa kontrolü **yok**, sonlu değerler dokunmaz) |
| `VICTORY_HDR_CLAMP` | `0` | Pixel renk çıkışlarını konsol HDR aralığına `[-65024, 65024]` sıkıştır (shader cache anahtarını değiştirir) |
| `VICTORY_CARD_METER` | `1` | Profilirme zamanlayıcı/atomik/TLS giderleri (`0` = tamamen kapat, prod için önerilir) |
| `VICTORY_RELAY` | `1` | Submit relay thread'i (GPU zamanlaması için 2. thread) |
| `VICTORY_THIN_THREADS` | `8` | Liste çevirme thread sayısı |
| `VICTORY_LAND_THREADS` | `4` | Copy-back (landing) thread sayısı |

> **Nasıl kullanılır:** `victory.ini` dosyasındaki `Extra=` satırına `KEY=VAL;` ekleyin veya Windows "Ortam Değişkenleri"nden sistem/usuario seviyesinde tanımlayın. Launcher "Gelişmiş" sekmesinden de değiştirebilirsiniz.

</details>

---

## Kontroller

| Tuş | Eylem | Denetleyici |
| :--- | :--- | :--- |
| `W A S D` | Hareket | Sol çubuk |
| `Mouse` | Bakış (`F2` veya `~` fare bakış aç/kapa; `Esc` serbest) | Sağ çubuk |
| `Left Click` / `Right Click` | Ateş / Nişan | `RT` / `LT` |
| `Shift` / `Space` / `Ctrl` | Koş / Zıpla / Eğil ve Korna | `A` / `X` / `L3` |
| `F` / `Q` / `R` | Araç Bin-İn / Kapak-El Freni / Yeniden Doldur | `Y` / `RB` / `B` |
| `Tab` / `Mouse Wheel` | Silah tekerleği | `LB` |
| `E` / `M` / `Z` / `G` | Etkileşim / Telefon / Minimap / Bağlam | D-pad |
| `V` / `C` | Kamera / Arkaya bak | `View` / `R3` |
| `F3` | Performans HUD aç/kapa | — |
| `F11` / `Alt+Enter` | Kenarlıksız tam ekran aç/kapa | — |

---

## Sürüm Geçmişi (Özet)

- **v1.0.0:** Dinamik slot temizliği, 4 KiB küçük doku havuzu, Zero-Black L0 park, DirectStorage coalesce, FSR 3.1.6 FG, `x86-64-v3` release. **OOM 254→0, Native 10.7→17.1 FPS, 26+ dk sıfır çökme.**
- **v0.7.4:** L0 `PARKED` 768 MB RAM tavanında siyah yollar/binalar düzeltildi (`TEXTURES` havuz yerleştirmesine izin verildi).
- **v0.7.3:** `VICTORY_TEX_PARK=1` L0 paylaşımlı-RAM tavanında `0x80070057` prelude çökmesi düzeltildi (`PoolTexture::ParkDeferred`).
- **v0.7.2:** L0 Parked Textures (`VICTORY_TEX_PARK=1`, `VICTORY_TEX_PARK_MAX_MB`) — VRAM marjına dayanırsa dokular L0 sistem RAM'ine tam çözünürlükte park edilir.
- **v0.6.x:** Async Texture Vault (`texstore` v2), `resource::room_now()` fragmentasyon düzeltmesi, Mesh Shader/DLL ön-kontroller.
- **v0.5.x:** Pressure-budget guard, 2-Katmanlı card-buffer rezervasyonu, 4x `REDUCED_UPGRADES`, siyah asfalt/araç yamaları düzeltildi.
- **v0.4.x:** DirectStorage coalesce, Foxhound/bymsec portları, AMD `HostList::close` OOM düzeltmesi, Logitech F310 deadzone.

---

## Krediler

**[Marvisak/VIctory](https://github.com/Marvisak/VIctory)** ve **[eikkapine/victory-amd](https://github.com/eikkapine/victory-amd)** üzerine inşa edilmiştir. Topluluk katkıları ve fikirler: **Foxhound**, **bymsec**, **RAZDA4A-XEN**, **VIctory-NVIDIA**, **VIctory-vitesse**, **hazza**, **LibsMQG/hle-d3d12-amd**, **VIctory-RX7600**, **OP-lite**. Detaylar için [THIRD-PARTY.md](THIRD-PARTY.md).

---

## Lisans

**GNU GPL-3.0** — [LICENSE](LICENSE) bakınız. Microsoft veya AMD ile bağlantılı, onaylı veya desteklenmez.