param(
    [switch]$SelfTest,
    [string]$AppDir = $PSScriptRoot
)

$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

if ([System.Threading.Thread]::CurrentThread.ApartmentState -ne [System.Threading.ApartmentState]::STA) {
    $argList = @("-NoProfile", "-ExecutionPolicy", "Bypass", "-WindowStyle", "Hidden", "-STA", "-File", "`"$PSCommandPath`"", "-AppDir", "`"$AppDir`"")
    if ($SelfTest) { $argList += "-SelfTest" }
    Start-Process -FilePath "powershell.exe" -ArgumentList $argList
    exit 0
}

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.IO.Compression.FileSystem

$script:LauncherVersion = "v1.2.0"
$script:RepoSlug        = "xSavunBeyHD/Nextena"
$script:AppDir          = $AppDir.TrimEnd('\')
$script:InstallDir      = if (Test-Path (Join-Path $script:AppDir "victory.exe")) { $script:AppDir } else { "C:\Nextena" }
$script:IniPath         = Join-Path $script:InstallDir "victory.ini"
$script:LogsDir         = Join-Path $script:InstallDir "logs"
$script:LatestRelease   = $null
$script:Fsr3Asset       = $null
$script:Fsr4Asset       = $null
$script:ActiveProfile   = "safe8gb"
$script:ActiveTab       = "Home"
$script:IsDownloading   = $false
$script:Lang            = if ([System.Globalization.CultureInfo]::CurrentUICulture.TwoLetterISOLanguageName -eq "tr") { "tr" } else { "en" }

# ------------------------------------------------------------------ Localization (TR / EN)
$script:Strings = @{
    tr = @{
        Subtitle        = "Xbox Series D3D12 Uyumluluk Katmanı"
        NavHome         = "Ana Sayfa"
        NavDisplay      = "Görüntü & Kontrol"
        NavTools        = "Araçlar & Özet"
        NavAdvanced     = "Gelişmiş"
        UpdateBanner    = "Yeni Sürüm Mevcut ({0}) — Tek Tıkla Güncelle"
        BtnUpdateNow    = "GÜNCELLE"
        BtnInstallNow   = "KUR"
        HealthGpu       = "GPU & MESH SHADERS"
        HealthRam       = "RAM & SANAL BELLEK"
        HealthDisk      = "OYUN DİSKİ"
        HealthVc        = "VC++ 2015-2022 x64"
        GpuOkAmd        = "Tam Destek (RDNA {0})"
        GpuBetaNv       = "NVIDIA Beta (FSR 3)"
        GpuUnsupported  = "Mesh Shaders Yok!"
        RamOk           = "{0} GB RAM / {1} GB Pagefile"
        RamWarn         = "{0} GB RAM — Pagefile <16 GB!"
        DiskHdd         = "{0} HDD (Akıllı Akış Aktif)"
        DiskSsd         = "{0} SSD / NVMe"
        VcOk            = "Kurulu (Hazır)"
        VcMissing       = "Eksik — İndir"
        SetupCardTitle  = "Kurulum & Güncelleme Merkezi"
        SetupInstalled  = "Kurulu Klasör: {0}  •  Sürüm: {1}"
        SetupMissing    = "Nextena henüz kurulu değil. Tek tıkla GitHub'dan indirip kurun."
        BtnChangeDir    = "Klasör"
        BtnShortcut     = "Masaüstü Kısayolu"
        GameDirTitle    = "Oyun Klasörü"
        BtnBrowse       = "Seç..."
        GameDirValid    = "Doğrulandı: Çalıştırılabilir dosya ve MicrosoftGame.config bulundu."
        GameDirInvalid  = "Klasör seçilmedi veya oyun dosyaları doğrulanamadı."
        ProfilesTitle   = "Performans Profili (v1.2.0 Doğrulanmış)"
        ProfSafeTitle   = "8 GB Güvenli"
        ProfSafeDesc    = "RX 6600 / 8 GB VRAM için önerilen. Sıfır OOM, L0 doku parkı, tüm v1.0.1 düzeltmeleri."
        ProfBalTitle    = "Dengeli / Kalite"
        ProfBalDesc     = "12 GB+ VRAM için daha keskin dokular (1024), dengeli FSR ve yüksek kararlılık."
        ProfPerfTitle   = "Performans"
        ProfPerfDesc    = "Maksimum FPS: FSR Performance, hızlı doku tahliyesi ve tüm v1.0.1 hızlandırmaları."
        BtnPlay         = "OYNA"
        BtnWarm         = "Shader Isıt"
        DisplayTitle    = "Görüntü & Yükseltme Ayarları"
        ControlsTitle   = "Kontroller & Giriş"
        LblRes          = "Çözünürlük"
        LblUpscaler     = "Upscaler"
        LblUpQual       = "Upscale Kalitesi"
        LblFrameGen     = "Frame Generation"
        LblWindow       = "Pencere Modu"
        LblNightLight   = "Gece / Köprü Işık Dengesi"
        NightNatural    = "Doğal (Önerilen — Parlama Yok)"
        NightBright     = "Parlak (Klasik 0.85)"
        LblVrs          = "VRS (Değişken Gölgelendirme)"
        VrsOff          = "Kapalı (1x1)"
        VrsBalanced     = "Dengeli (2x1 — Önerilen)"
        VrsAggressive   = "Agresif (2x2 — Max GPU Kazancı)"
        LblMouse        = "Klavye & Fare Desteği"
        LblSkipIntro    = "Açılış Videolarını Atla"
        LblOverlay      = "Performans Göstergesi"
        LblPadPrio      = "Kontrolcü Önceliği (F310/XInput)"
        LblEvenPacing   = "Eşit Kare Zamanlaması (FG Judder Azalt)"
        LblDeadzone     = "Sol Tetik (LT) Ölü Bölgesi"
        BtnSaveSettings = "Ayarları Kaydet"
        SavedToast      = "Ayarlar victory.ini dosyasına yedeklenerek kaydedildi."
        LastRunTitle    = "Son Koşu Özeti"
        LastRunNone     = "Henüz kayıtlı koşu logu bulunamadı."
        StatDuration    = "SÜRE"
        StatAvgFps      = "ORT. FPS"
        StatP50         = "P50 KARE"
        StatReclaims    = "ACİL RECLAIM"
        ToolsTitle      = "Hızlı Araçlar & Bakım"
        ToolOpenLogs    = "Log Klasörünü Aç"
        ToolClearCache  = "Shader Önbelleğini Temizle"
        ToolZipLogs     = "Logları ZIP'le (Hata Bildirimi)"
        ToolRestoreIni  = "victory.ini Yedeğinden Geri Dön"
        ToolPagefile    = "Sanal Bellek (Pagefile) Yardımcısı"
        ToolVcDownload  = "VC++ 2015-2022 x64 İndir"
        ToolDefAdd      = "Defender Cache İstisnası Ekle (Yönetici)"
        ToolDefRemove   = "Defender Cache İstisnasını Kaldır"
        DefAddedToast   = "Windows Defender cache istisnası uygulandı: {0}"
        DefRemovedToast = "Windows Defender cache istisnası kaldırıldı: {0}"
        AdvTitle        = "Gelişmiş Ortam Değişkenleri (VICTORY_*)"
        AdvSearchHint   = "Değişken ara (örn. PIPELINE, AMBIENT, PORT)..."
        AdvApply        = "Değişiklikleri Uygula"
        StatusReady     = "Hazır"
        StatusChecking  = "GitHub güncellemeleri kontrol ediliyor..."
        StatusUpToDate  = "Güncel ({0})"
        StatusDownloading = "İndiriliyor: {0}  ({1:N1} / {2:N1} MB  •  {3:N2} MB/sn)"
        StatusExtracting  = "Çıkarılıyor: {0}..."
        StatusDoneInstall = "Kurulum tamamlandı! ({0})"
        PagefileGuide   = "16 GB RAM sistemlerde kararlı oyun için en az 16 GB (16384 MB) sabit NVMe/SSD sanal bellek önerilir.`n`nAçılan pencerede: Performans > Ayarlar > Gelişmiş > Sanal Bellek > Değiştir adımlarını izleyin."
        ShortcutCreated = "Masaüstü kısayolu oluşturuldu: {0}"
        ZipCreated      = "Hata bildirimi paketi oluşturuldu: {0}"
        CacheCleared    = "Shader önbelleği temizlendi ({0} dosya)."
        IniRestored     = "Son yedekten victory.ini geri yüklendi."
        NoBackupFound   = "Geri yüklenecek victory.ini yedeği bulunamadı."
    }
    en = @{
        Subtitle        = "Xbox Series D3D12 Compatibility Layer"
        NavHome         = "Home"
        NavDisplay      = "Display & Input"
        NavTools        = "Tools & Summary"
        NavAdvanced     = "Advanced"
        UpdateBanner    = "New Version Available ({0}) — One-Click Update"
        BtnUpdateNow    = "UPDATE"
        BtnInstallNow   = "INSTALL"
        HealthGpu       = "GPU & MESH SHADERS"
        HealthRam       = "RAM & PAGE FILE"
        HealthDisk      = "GAME DRIVE"
        HealthVc        = "VC++ 2015-2022 x64"
        GpuOkAmd        = "Full Support (RDNA {0})"
        GpuBetaNv       = "NVIDIA Beta (FSR 3)"
        GpuUnsupported  = "No Mesh Shaders!"
        RamOk           = "{0} GB RAM / {1} GB Pagefile"
        RamWarn         = "{0} GB RAM — Pagefile <16 GB!"
        DiskHdd         = "{0} HDD (Smart Stream On)"
        DiskSsd         = "{0} SSD / NVMe"
        VcOk            = "Installed (Ready)"
        VcMissing       = "Missing — Download"
        SetupCardTitle  = "Installer & Auto-Updater"
        SetupInstalled  = "Install Folder: {0}  •  Version: {1}"
        SetupMissing    = "Nextena is not installed yet. Download & install from GitHub in one click."
        BtnChangeDir    = "Folder"
        BtnShortcut     = "Desktop Shortcut"
        GameDirTitle    = "Game Directory"
        BtnBrowse       = "Browse..."
        GameDirValid    = "Verified: Executable and MicrosoftGame.config detected."
        GameDirInvalid  = "No folder selected or game files not verified."
        ProfilesTitle   = "Performance Profile (v1.2.0 Verified)"
        ProfSafeTitle   = "8 GB Safe"
        ProfSafeDesc    = "Recommended for RX 6600 / 8 GB VRAM. Zero OOM, L0 texture park, all v1.0.1 fixes."
        ProfBalTitle    = "Balanced / Quality"
        ProfBalDesc     = "Sharper textures (1024) for 12 GB+ VRAM, balanced FSR, and full stability."
        ProfPerfTitle   = "Performance"
        ProfPerfDesc    = "Max FPS: FSR Performance, faster texture eviction, and all v1.0.1 speedups."
        BtnPlay         = "PLAY"
        BtnWarm         = "Pre-Warm Shaders"
        DisplayTitle    = "Display & Upscaling"
        ControlsTitle   = "Controls & Input"
        LblRes          = "Resolution"
        LblUpscaler     = "Upscaler"
        LblUpQual       = "Upscale Quality"
        LblFrameGen     = "Frame Generation"
        LblWindow       = "Window Mode"
        LblNightLight   = "Night / Bridge Lighting"
        NightNatural    = "Natural (Recommended — No Glare)"
        NightBright     = "Bright (Classic 0.85)"
        LblVrs          = "VRS (Variable Rate Shading)"
        VrsOff          = "Off (1x1)"
        VrsBalanced     = "Balanced (2x1 — Recommended)"
        VrsAggressive   = "Aggressive (2x2 — Max GPU Gain)"
        LblMouse        = "Keyboard & Mouse"
        LblSkipIntro    = "Skip Intro Videos"
        LblOverlay      = "Performance Overlay"
        LblPadPrio      = "Controller Priority (F310/XInput)"
        LblEvenPacing   = "Even Frame Pacing (Smooth FG Cadence)"
        LblDeadzone     = "Left Trigger (LT) Deadzone"
        BtnSaveSettings = "Save Settings"
        SavedToast      = "Settings saved to victory.ini (with timestamped backup)."
        LastRunTitle    = "Last Run Summary"
        LastRunNone     = "No run logs found yet."
        StatDuration    = "DURATION"
        StatAvgFps      = "AVG FPS"
        StatP50         = "P50 FRAME"
        StatReclaims    = "RECLAIMS"
        ToolsTitle      = "Quick Tools & Maintenance"
        ToolOpenLogs    = "Open Logs Folder"
        ToolClearCache  = "Clear Shader Cache"
        ToolZipLogs     = "ZIP Logs (Bug Report)"
        ToolRestoreIni  = "Restore victory.ini Backup"
        ToolPagefile    = "Page File Helper"
        ToolVcDownload  = "Download VC++ 2015-2022 x64"
        ToolDefAdd      = "Add Defender Cache Exclusion (Admin)"
        ToolDefRemove   = "Remove Defender Cache Exclusion"
        DefAddedToast   = "Windows Defender cache exclusion added: {0}"
        DefRemovedToast = "Windows Defender cache exclusion removed: {0}"
        AdvTitle        = "Advanced Environment Variables (VICTORY_*)"
        AdvSearchHint   = "Search variables (e.g. PIPELINE, AMBIENT, PORT)..."
        AdvApply        = "Apply Changes"
        StatusReady     = "Ready"
        StatusChecking  = "Checking GitHub for updates..."
        StatusUpToDate  = "Up to date ({0})"
        StatusDownloading = "Downloading: {0}  ({1:N1} / {2:N1} MB  •  {3:N2} MB/s)"
        StatusExtracting  = "Extracting: {0}..."
        StatusDoneInstall = "Installation complete! ({0})"
        PagefileGuide   = "For 16 GB RAM systems, a fixed 16 GB (16384 MB) NVMe/SSD page file is recommended.`n`nIn the window that opens: Performance > Settings > Advanced > Virtual Memory > Change."
        ShortcutCreated = "Desktop shortcut created: {0}"
        ZipCreated      = "Bug report archive created: {0}"
        CacheCleared    = "Shader cache cleared ({0} files)."
        IniRestored     = "Restored victory.ini from latest backup."
        NoBackupFound   = "No victory.ini backup found to restore."
    }
}

function T([string]$Key) {
    $tbl = $script:Strings[$script:Lang]
    if ($tbl.ContainsKey($Key)) { return $tbl[$Key] }
    return $Key
}

# ------------------------------------------------------------------ Base Runtime Environment
$script:BaseEnv = [ordered]@{
    VICTORY_FSR_PC = "1"; VICTORY_AMBIENT = "0.65"; VICTORY_AMBIENT_AIR = "0.75"; VICTORY_AMBIENT_FLOOR = "0.22"; VICTORY_AMBIENT_SETTLE = "400,0"; VICTORY_AMBIENT_REFLECT = "1"
    VICTORY_SCALAR_SPLITS = "0"; VICTORY_FRAMEGEN_AHEAD = "1"; VICTORY_FRAMEGEN_HUDLESS = "1"
    VICTORY_COMPUTE_WAIT_MS = "5000"; VICTORY_COMPUTE_LATE_WAIT_MS = "400"
    VICTORY_HELPER_PRIORITY = "1"; VICTORY_SUBMIT_FRAMES = "2"; VICTORY_CARD_STEPS = "2"; VICTORY_PLACED_ORDER = "1"; VICTORY_FETCH_CHECK = "1"
    VICTORY_TEXTURE_NO_WAIT = "1"; VICTORY_TEXTURE_LOOK_MS = "120"; VICTORY_EARLY_TEXTURES_MS = "45"; VICTORY_TEXTURE_STAGE_MS = "500"; VICTORY_RELAY = "2"; VICTORY_WIDE_BACK = "1"; VICTORY_WIDE_SPIN = "100"
    VICTORY_CARD_REHASH_RUNS = "1"; VICTORY_JOIN_COPIES = "1"; VICTORY_JOIN_BARRIERS = "1"; VICTORY_UP_QUEUE = "1"; VICTORY_INDIRECT_WINDOW = "0"
    VICTORY_RELAY_COPY = "1"; VICTORY_INDIRECT_BATCH = "1"; VICTORY_MAP_THREADS = "1"; VICTORY_CARD_AWAKE = "1"; VICTORY_SHOW_AFTER = "1"
    VICTORY_KEEP_SHOWN = "2"; VICTORY_TEXTURE_AWAY_MS = "8000"; VICTORY_THIN = "1"; VICTORY_THIN_THREADS = "8"; VICTORY_LAND_THREADS = "4"
    VICTORY_LAND_SKIP = "1"; VICTORY_JOIN_PARTS = "16"; VICTORY_UPLOAD_AHEAD = "1"; VICTORY_HOLES_ONCE = "30"; VICTORY_FILE_CACHE = "0"
    VICTORY_WC_NO_BACK = "1"; VICTORY_WC_KEEP_STORES = "1"
    VICTORY_CLOSED_PLAN = "1"; VICTORY_PORT_JOURNAL = "1"; VICTORY_PORT_GUARD = "1"; VICTORY_PORT_DESCRIPTORS = "1"
    VICTORY_SWEEP_ASYNC = "1"; VICTORY_LIBRARY = "1"; VICTORY_LIBRARY_STORE_LATER = "1"; VICTORY_LIBRARY_SAVE_S = "60"; VICTORY_PIPELINE_BOOK = "1"
    VICTORY_PIPELINE_WORKERS = "4"; VICTORY_RESIDENCY = "1"; VICTORY_SEGMENT_TIGHT = "85"; VICTORY_STAGING_IDLE_MS = "1000"
    VICTORY_WINDOW_IDLE_MS = "2000"; VICTORY_SCRATCH_SPARE_MB = "128"; VICTORY_SEND_SPARE_MB = "128"; VICTORY_READ_KEEP_MB = "8"; VICTORY_WAIT_RESIDENT = "textures"
    VICTORY_KEEP_FREED = "0"; VICTORY_LIST_IDLE_MOST = "128"; VICTORY_LIST_IDLE_TRIM_S = "30"; VICTORY_LATE_WAIT_LISTS = "128"
    VICTORY_BURY_LAG = "4"; VICTORY_SNAPSHOT_POOL = "24"; VICTORY_MEMORY_MAP = "0"; VICTORY_FILE_PHYSICAL = "0"
    VICTORY_STAGING_BAR = "0"; VICTORY_SEND_BAR = "0"; VICTORY_STAGING_MAX_MB = "96"
    VICTORY_VIEW_HEAP_BITS = "22"; VICTORY_SKIP_PIPELINES = "240cb516c1af0bc3"
    VICTORY_KBM_PC = "1"; VICTORY_PANEL = "1"
    VICTORY_PORT_CONSTANTS = "1"; VICTORY_PORT_ALL = "1"; VICTORY_PORT_CBV = "1"; VICTORY_WINDOW_KB = "512"
    VICTORY_FSR_4K = "0"; VICTORY_FILL_TITLE = "2"; VICTORY_WINDOWS_BAR_MB = "0"
    VICTORY_EMERGENCY_CLEAR_DYNAMIC_SLOTS = "1"; VICTORY_POOL_SMALL = "1"; VICTORY_CARD_METER = "0"
    VICTORY_PIPELINE_WAIT_MS = "8"; VICTORY_PIPELINE_WARMUP_FRAMES = "300"; VICTORY_PORT_PLACE_RETRY = "1"
    MIMALLOC_PURGE_DELAY = "0"; MIMALLOC_ARENA_EAGER_COMMIT = "0"
}

$script:AdvancedCatalog = @(
    @{ Key="VICTORY_PORT_PLACE_RETRY"; Type="bool"; Default="1"; Desc="Retry in-place CBV heap placement on concurrent remap_epoch (v1.0.1)" }
    @{ Key="VICTORY_VRS"; Type="text"; Default="0"; Desc="Tier 1 Variable Rate Shading on 3D geometry (0=off, 1=2x1, 2=2x2)" }
    @{ Key="VICTORY_PIPELINE_WAIT_MS"; Type="text"; Default="8"; Desc="Per-frame graphics PSO wait budget in ms (v1.0.1)" }
    @{ Key="VICTORY_PIPELINE_WARMUP_FRAMES"; Type="text"; Default="300"; Desc="Initial frames keeping 500 ms PSO warmup floor (v1.0.1)" }
    @{ Key="VICTORY_PIPELINE_RETRY_WAIT_MS"; Type="text"; Default="250"; Desc="Extra wait ms for a graphics PSO already skipped once (BRDF/LUT protection)" }
    @{ Key="VICTORY_LIBRARY_PER_DRIVER"; Type="bool"; Default="1"; Desc="Key host pipeline library by GPU PCI ID and driver version" }
    @{ Key="VICTORY_EVEN_PACING"; Type="bool"; Default="0"; Desc="Re-anchor pacing clock after late frames to reduce FSR 3 FG judder" }
    @{ Key="VICTORY_FAST_TEX_STREAM"; Type="bool"; Default="1"; Desc="3x reduced-mip upgrades, 2x due texture pump, and LIFO nearest-mip priority" }
    @{ Key="VICTORY_EMERGENCY_CLEAR_DYNAMIC_SLOTS"; Type="bool"; Default="1"; Desc="Immediately release unused dynamic descriptor slot COM refs" }
    @{ Key="VICTORY_POOL_SMALL"; Type="bool"; Default="1"; Desc="Use 4 KiB small resource placement pool alignment" }
    @{ Key="VICTORY_CARD_METER"; Type="bool"; Default="0"; Desc="Disable profiling span/atomic overhead when 0" }
    @{ Key="VICTORY_BVH_FENCES"; Type="bool"; Default="0"; Desc="RT BVH builder fences (0 recommended on AMD RDNA)" }
    @{ Key="VICTORY_TEX_PARK"; Type="bool"; Default="1"; Desc="Park overflow textures in L0 system RAM instead of dropping" }
    @{ Key="VICTORY_TEX_PARK_MAX_MB"; Type="text"; Default="1024"; Desc="Max L0 parked texture pool in MiB" }
    @{ Key="VICTORY_TEXTURE_MAX"; Type="text"; Default="512"; Desc="Max texture dimension under VRAM pressure (512 / 1024)" }
    @{ Key="VICTORY_DSTORAGE_SMART_HDD"; Type="bool"; Default="1"; Desc="HDD elevator scheduling for DirectStorage streaming" }
    @{ Key="VICTORY_DSTORAGE_COALESCE"; Type="bool"; Default="1"; Desc="Coalesce adjacent DirectStorage reads up to 2 MiB" }
    @{ Key="VICTORY_AMBIENT"; Type="text"; Default="0.55"; Desc="Ambient diffuse stand-in strength (0.55 natural / 0.85 bright)" }
    @{ Key="VICTORY_AMBIENT_AIR"; Type="text"; Default="0.75"; Desc="Volumetric air scatter cap multiplier" }
    @{ Key="VICTORY_AMBIENT_FLOOR"; Type="text"; Default="0.14"; Desc="Minimum night ambient floor" }
    @{ Key="VICTORY_AMBIENT_SETTLE"; Type="text"; Default="400,0"; Desc="Ambient settle time ms and jump factor (0 disables jump)" }
    @{ Key="VICTORY_PAD_PRIORITY"; Type="bool"; Default="0"; Desc="Controller priority mode (0 for F310/XInput stability)" }
    @{ Key="VICTORY_LT_DEADZONE"; Type="text"; Default="115"; Desc="Left trigger drift deadzone (0-200)" }
    @{ Key="VICTORY_FSR_VERSION"; Type="text"; Default="3"; Desc="FidelityFX Super Resolution version (3 or 4)" }
    @{ Key="VICTORY_F16_NEAREST"; Type="bool"; Default="0"; Desc="Force F16 nearest sampling (auto-on for NVIDIA)" }
    @{ Key="VICTORY_WINDOWS_BAR_MB"; Type="text"; Default="0"; Desc="Resizable BAR GPU_UPLOAD window budget in MiB (0 = off)" }
    @{ Key="VICTORY_THIN_THREADS"; Type="text"; Default="8"; Desc="Parallel command list translation worker threads" }
    @{ Key="VICTORY_LAND_THREADS"; Type="text"; Default="4"; Desc="Parallel readback landing worker threads" }
)

# ------------------------------------------------------------------ Hardware & Health Detection
function Get-HardwareHealth([string]$GameDir) {
    $cpu = Get-CimInstance Win32_Processor -ErrorAction SilentlyContinue | Select-Object -First 1
    $cs  = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue | Select-Object -First 1
    $os  = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue | Select-Object -First 1
    $gpus = @(Get-CimInstance Win32_VideoController -ErrorAction SilentlyContinue | Where-Object { $_.Name -notmatch 'Microsoft Basic|Parsec|Virtual|RDP' })
    $gpu = $gpus | Sort-Object AdapterRAM -Descending | Select-Object -First 1

    $gpuName = if ($gpu) { $gpu.Name.Trim() } else { "Unknown GPU" }
    $vramGB = if ($gpu -and $gpu.AdapterRAM -gt 0) { [math]::Round(($gpu.AdapterRAM / 1GB), 1) } else { 8.0 }
    try {
        $regGpus = Get-ItemProperty -Path 'HKLM:\SYSTEM\ControlSet001\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\0*' -ErrorAction SilentlyContinue
        foreach ($rg in $regGpus) {
            if ($gpu -and $rg.DriverDesc -eq $gpu.Name -and $rg.'HardwareInformation.qwMemorySize') {
                $qw = [uint64]$rg.'HardwareInformation.qwMemorySize'
                if ($qw -gt 0) { $vramGB = [math]::Round(($qw / 1GB), 1) }
            }
        }
    } catch {}

    # Classify GPU vendor, RDNA generation, and Mesh Shader support
    $vendor = "unknown"; $gpuStatus = "red"; $rdnaGen = 0; $supportsFsr4 = $false
    if ($gpuName -match 'Radeon|AMD') {
        $vendor = "amd"
        if ($gpuName -match 'RX\s*9\d{3}') { $gpuStatus = "green"; $rdnaGen = 4; $supportsFsr4 = $true }
        elseif ($gpuName -match 'RX\s*7\d{3}|780M|760M|890M|880M') { $gpuStatus = "green"; $rdnaGen = 3; $supportsFsr4 = $true }
        elseif ($gpuName -match 'RX\s*6\d{3}|680M|660M') { $gpuStatus = "green"; $rdnaGen = 2 }
        elseif ($gpuName -match 'RX\s*5\d{3}|RX\s*5[0-9]{2}|Vega|Polaris|RX\s*4[0-9]{2}') { $gpuStatus = "red"; $rdnaGen = 1 }
        else { $gpuStatus = "yellow"; $rdnaGen = 2 }
    } elseif ($gpuName -match 'NVIDIA|GeForce|RTX|GTX') {
        $vendor = "nvidia"
        if ($gpuName -match 'RTX\s*[2-9]\d{3}') { $gpuStatus = "yellow" }
        else { $gpuStatus = "red" }
    } else {
        $vendor = "other"; $gpuStatus = "red"
    }

    $ramGB = if ($cs) { [math]::Round(($cs.TotalPhysicalMemory / 1GB), 1) } else { 16.0 }
    $pagefileGB = 0.0
    try {
        $pf = @(Get-CimInstance Win32_PageFileUsage -ErrorAction SilentlyContinue)
        if ($pf.Count -gt 0) {
            $mb = ($pf | Measure-Object -Property AllocatedBaseSize -Sum).Sum
            $pagefileGB = [math]::Round($mb / 1024.0, 1)
        } elseif ($os) {
            $diffKB = [math]::Max(0, [int64]$os.TotalVirtualMemorySize - [int64]$os.TotalVisibleMemorySize)
            $pagefileGB = [math]::Round($diffKB / 1048576.0, 1)
        }
    } catch {}
    $ramStatus = if ($ramGB -ge 24 -or $pagefileGB -ge 15.5) { "green" } elseif ($ramGB -ge 15) { "yellow" } else { "red" }

    $driveLetter = if ($GameDir -match '^([A-Za-z]):') { $matches[1].ToUpper() } else { "C" }
    $media = "SSD"
    try {
        $part = Get-Partition -DriveLetter $driveLetter -ErrorAction Stop
        $disk = Get-PhysicalDisk | Where-Object { $_.DeviceId -eq "$($part.DiskNumber)" } | Select-Object -First 1
        if ($disk -and $disk.MediaType) { $media = "$($disk.MediaType)" }
    } catch {}
    $isHdd = ($media -match 'HDD')

    $vcOk = $false
    try {
        $vcReg = Get-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64' -ErrorAction SilentlyContinue
        if ($vcReg -and $vcReg.Installed -eq 1) { $vcOk = $true }
    } catch {}

    return [pscustomobject]@{
        CpuName      = if ($cpu) { $cpu.Name.Trim() } else { "CPU" }
        Threads      = if ($cpu) { [int]$cpu.NumberOfLogicalProcessors } else { 8 }
        GpuName      = $gpuName
        VramGB       = $vramGB
        Vendor       = $vendor
        RdnaGen      = $rdnaGen
        SupportsFsr4 = $supportsFsr4
        GpuStatus    = $gpuStatus
        RamGB        = $ramGB
        PagefileGB   = $pagefileGB
        RamStatus    = $ramStatus
        Drive        = "${driveLetter}:"
        Media        = $media
        IsHdd        = $isHdd
        VcInstalled  = $vcOk
    }
}

# ------------------------------------------------------------------ INI Helpers & Profiles
function Read-IniMap([string]$Path) {
    $map = [ordered]@{}
    if (Test-Path $Path) {
        foreach ($line in (Get-Content -Path $Path -Encoding UTF8 -ErrorAction SilentlyContinue)) {
            if ($line -match '^\s*([^=]+?)=(.*)$') { $map[$matches[1].Trim()] = $matches[2].Trim() }
        }
    }
    return $map
}

function Parse-Extra([string]$Raw) {
    $map = [ordered]@{}
    if ([string]::IsNullOrWhiteSpace($Raw)) { return $map }
    foreach ($part in ($Raw -split ';')) {
        if ($part -match '^\s*([^=]+?)=(.*)$') { $map[$matches[1].Trim()] = $matches[2].Trim() }
    }
    return $map
}

function Save-IniMap([string]$Path, $IniMap, $ExtraMap) {
    $dir = Split-Path -Parent $Path
    if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
    if (Test-Path $Path) {
        $ts = Get-Date -Format "yyyyMMdd-HHmmss"
        Copy-Item -Path $Path -Destination "$Path.bak-$ts" -Force
    }
    $extraPairs = @()
    foreach ($k in $ExtraMap.Keys) {
        if (-not [string]::IsNullOrWhiteSpace([string]$ExtraMap[$k])) {
            $extraPairs += "$k=$($ExtraMap[$k])"
        }
    }
    $IniMap["Extra"] = ($extraPairs -join ';')
    $lines = @()
    foreach ($k in $IniMap.Keys) { $lines += "$k=$($IniMap[$k])" }
    [System.IO.File]::WriteAllLines($Path, $lines, (New-Object System.Text.UTF8Encoding($false)))
}

function Apply-ProfileToMaps([string]$ProfileName, $IniMap, $ExtraMap, $Hw) {
    # Proven v1.0.1 core flags always written
    $ExtraMap["VICTORY_EMERGENCY_CLEAR_DYNAMIC_SLOTS"] = "1"
    $ExtraMap["VICTORY_POOL_SMALL"] = "1"
    $ExtraMap["VICTORY_CARD_METER"] = "0"
    $ExtraMap["VICTORY_PIPELINE_WAIT_MS"] = "8"
    $ExtraMap["VICTORY_PIPELINE_WARMUP_FRAMES"] = "300"
    $ExtraMap["VICTORY_PIPELINE_RETRY_WAIT_MS"] = "250"
    $ExtraMap["VICTORY_LIBRARY_PER_DRIVER"] = "1"
    $ExtraMap["VICTORY_PORT_PLACE_RETRY"] = "1"
    $ExtraMap["VICTORY_ALLOCATOR_POOL"] = "1"
    $ExtraMap["VICTORY_ALLOCATOR_APPENDS"] = "32"
    $ExtraMap["VICTORY_POOL_BLOCK_MB"] = "16"
    $ExtraMap["VICTORY_CARD_BUFFERS_FIRST"] = "1"
    $ExtraMap["VICTORY_VRAM_MARGIN_MB"] = "640"
    $ExtraMap["VICTORY_SWEEP_BUDGET_MS"] = "12"
    $ExtraMap["VICTORY_PRESSURE_LEVELS"] = "2"
    $ExtraMap["VICTORY_TEX_PARK"] = "1"
    $ExtraMap["VICTORY_WINDOWS_BAR_MB"] = "0"
    $ExtraMap["VICTORY_FILE_CACHE"] = "0"
    $ExtraMap["VICTORY_FILE_PHYSICAL"] = "0"
    $ExtraMap["VICTORY_CARD_BUFFERS_MIN_KB"] = "512"
    $ExtraMap["VICTORY_CARD_BUFFERS_MB"] = "448"
    $ExtraMap["VICTORY_CARD_WINDOWS_MB"] = "128"
    $ExtraMap["VICTORY_CARD_ROOM_FOR_TARGETS_MB"] = "1024"
    $ExtraMap["VICTORY_CARD_WINDOW_IDLE_MS"] = "25000"
    $ExtraMap["VICTORY_AMBIENT"] = "0.65"
    $ExtraMap["VICTORY_AMBIENT_AIR"] = "0.75"
    $ExtraMap["VICTORY_AMBIENT_FLOOR"] = "0.22"
    $ExtraMap["VICTORY_AMBIENT_SETTLE"] = "400,0"
    $ExtraMap["VICTORY_VRS"] = "0"
    $ExtraMap["VICTORY_PAD_PRIORITY"] = "0"
    if (-not $ExtraMap.Contains("VICTORY_LT_DEADZONE")) { $ExtraMap["VICTORY_LT_DEADZONE"] = "115" }

    if ($Hw.IsHdd) {
        $ExtraMap["VICTORY_DSTORAGE_SMART_HDD"] = "1"
        $ExtraMap["VICTORY_DSTORAGE_COALESCE"] = "1"
        $ExtraMap["VICTORY_DSTORAGE_HDD_CONCURRENCY"] = "2"
        $ExtraMap["VICTORY_DSTORAGE_STAGING_MB"] = "64"
    } else {
        $ExtraMap["VICTORY_DSTORAGE_SMART_HDD"] = "0"
        $ExtraMap["VICTORY_DSTORAGE_COALESCE"] = "1"
    }

    if ($Hw.Vendor -eq "nvidia") {
        $ExtraMap["VICTORY_F16_NEAREST"] = "1"
        $ExtraMap["VICTORY_FSR_VERSION"] = "3"
    } elseif ($Hw.SupportsFsr4) {
        $ExtraMap["VICTORY_FSR_VERSION"] = "4"
    } else {
        $ExtraMap["VICTORY_FSR_VERSION"] = "3"
    }

    if ($Hw.Threads -ge 12) {
        $ExtraMap["VICTORY_THIN_THREADS"] = "8"
        $ExtraMap["VICTORY_LAND_THREADS"] = "4"
    } else {
        $ExtraMap["VICTORY_THIN_THREADS"] = "4"
        $ExtraMap["VICTORY_LAND_THREADS"] = "3"
    }

    if (-not $IniMap.Contains("Quality")) { $IniMap["Quality"] = "Auto" }
    if (-not $IniMap.Contains("Resolution")) { $IniMap["Resolution"] = "Auto" }
    if (-not $IniMap.Contains("Console")) { $IniMap["Console"] = "Series S" }
    if (-not $IniMap.Contains("FrameRate")) { $IniMap["FrameRate"] = "Locked 30" }
    $IniMap["RayTracing"] = "Off"
    if (-not $IniMap.Contains("Window")) { $IniMap["Window"] = "Borderless" }
    if (-not $IniMap.Contains("Overlay")) { $IniMap["Overlay"] = "On" }
    if (-not $IniMap.Contains("Mouse")) { $IniMap["Mouse"] = "On" }
    $IniMap["Performance"] = "On"
    $IniMap["Upscaler"] = "Auto"
    $IniMap["FrameGen"] = "Auto"
    $IniMap["Precompile"] = "On"
    $IniMap["SkipIntro"] = "On"

    switch ($ProfileName) {
        "safe8gb" {
            $IniMap["UpscaleQuality"] = "Performance"
            $ExtraMap["VICTORY_TEXTURE_MAX"] = "1024"
            $ExtraMap["VICTORY_FAST_TEX_STREAM"] = "1"
            $ExtraMap["VICTORY_TEX_PARK_MAX_MB"] = "1024"
            $ExtraMap["VICTORY_TEXTURE_AWAY_MS"] = "8000"
            $ExtraMap["VICTORY_TEXTURE_NO_WAIT"] = "1"
        }
        "balanced" {
            $IniMap["UpscaleQuality"] = "Balanced"
            $ExtraMap["VICTORY_TEXTURE_MAX"] = "1024"
            $ExtraMap["VICTORY_TEX_PARK_MAX_MB"] = "1536"
            $ExtraMap["VICTORY_TEXTURE_AWAY_MS"] = "10000"
            $ExtraMap["VICTORY_TEXTURE_NO_WAIT"] = "0"
        }
        "performance" {
            $IniMap["UpscaleQuality"] = "Performance"
            $ExtraMap["VICTORY_TEXTURE_MAX"] = "512"
            $ExtraMap["VICTORY_TEX_PARK_MAX_MB"] = "1024"
            $ExtraMap["VICTORY_TEXTURE_AWAY_MS"] = "4000"
            $ExtraMap["VICTORY_EARLY_TEXTURES_MS"] = "45"
            $ExtraMap["VICTORY_TEXTURE_NO_WAIT"] = "1"
        }
    }
}

# ------------------------------------------------------------------ GitHub Release + FSR Fallback Resolver
function Resolve-GitHubReleases($Hw) {
    $headers = @{ "User-Agent" = "Nextena-Launcher-v2" }
    $latest = $null
    $coreAsset = $null
    $fsr3Asset = $null
    $fsr4Asset = $null

    try {
        $latest = Invoke-RestMethod -Uri "https://api.github.com/repos/$($script:RepoSlug)/releases/latest" -Headers $headers -TimeoutSec 10
        if ($latest -and $latest.assets) {
            $coreAsset = $latest.assets | Where-Object { $_.name -match 'core-windows-x64\.zip$' } | Select-Object -First 1
            $fsr3Asset = $latest.assets | Where-Object { $_.name -match 'fidelityfx-fsr3\.zip$' } | Select-Object -First 1
            $fsr4Asset = $latest.assets | Where-Object { $_.name -match 'fidelityfx-fsr4\.zip$' } | Select-Object -First 1
        }
    } catch {}

    # Fallback: search all releases (e.g. v1.0.0) if FSR3/FSR4 assets are not attached to latest
    if (-not $fsr3Asset -or ($Hw.SupportsFsr4 -and -not $fsr4Asset)) {
        try {
            $all = @(Invoke-RestMethod -Uri "https://api.github.com/repos/$($script:RepoSlug)/releases?per_page=15" -Headers $headers -TimeoutSec 10)
            foreach ($rel in $all) {
                if (-not $rel.assets) { continue }
                if (-not $coreAsset) {
                    $coreAsset = $rel.assets | Where-Object { $_.name -match 'core-windows-x64\.zip$' } | Select-Object -First 1
                }
                if (-not $fsr3Asset) {
                    $fsr3Asset = $rel.assets | Where-Object { $_.name -match 'fidelityfx-fsr3\.zip$' } | Select-Object -First 1
                }
                if (-not $fsr4Asset) {
                    $fsr4Asset = $rel.assets | Where-Object { $_.name -match 'fidelityfx-fsr4\.zip$' } | Select-Object -First 1
                }
                if ($fsr3Asset -and (-not $Hw.SupportsFsr4 -or $fsr4Asset)) { break }
            }
        } catch {}
    }

    return [pscustomobject]@{
        TagName   = if ($latest) { [string]$latest.tag_name } else { "" }
        CoreAsset = $coreAsset
        Fsr3Asset = $fsr3Asset
        Fsr4Asset = $fsr4Asset
    }
}

# ------------------------------------------------------------------ Last Run Summary Reader
function Get-LastRunSummary([string]$LogsPath) {
    if (-not (Test-Path $LogsPath)) { return $null }
    $csv = Get-ChildItem -Path $LogsPath -Filter "frames-*.csv" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    $log = Get-ChildItem -Path $LogsPath -Filter "run-*.log" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $csv -and -not $log) { return $null }

    $durMin = 0.0; $avgFps = 0.0; $p50 = 0.0; $reclaims = 0
    $fileLabel = if ($log) { $log.Name } else { $csv.Name }

    if ($csv) {
        try {
            $rows = @(Import-Csv -Path $csv.FullName)
            if ($rows.Count -gt 0) {
                $durSec = [double]$rows[-1].elapsed_s
                $durMin = [math]::Round($durSec / 60.0, 1)
                if ($durSec -gt 0) { $avgFps = [math]::Round($rows.Count / $durSec, 1) }
                $dts = @($rows | ForEach-Object { [double]$_.dt_ms } | Sort-Object)
                $p50 = [math]::Round($dts[[int]($dts.Count * 0.5)], 1)
            }
        } catch {}
    }
    if ($log) {
        try {
            $reclaims = @(Select-String -Path $log.FullName -Pattern 'emergency_reclaim|emergency reclaim' -CaseSensitive:$false).Count
        } catch {}
    }

    return [pscustomobject]@{
        File     = $fileLabel
        DurMin   = $durMin
        AvgFps   = $avgFps
        P50Ms    = $p50
        Reclaims = $reclaims
    }
}

function Verify-GameDirectory([string]$Dir) {
    if ([string]::IsNullOrWhiteSpace($Dir) -or -not (Test-Path $Dir)) { return $false }
    $hasCfg = Test-Path (Join-Path $Dir "MicrosoftGame.config")
    $hasExe = @(Get-ChildItem -Path $Dir -Filter "*.exe" -File -ErrorAction SilentlyContinue | Where-Object { $_.Length -gt 5MB }).Count -gt 0
    return ($hasCfg -and $hasExe)
}

function Find-GameExecutable([string]$Dir) {
    if ([string]::IsNullOrWhiteSpace($Dir) -or -not (Test-Path $Dir)) { return $null }
    $cands = @(Get-ChildItem -Path $Dir -Filter "*_master.exe" -File -ErrorAction SilentlyContinue)
    if ($cands.Count -gt 0) { return $cands[0].FullName }
    $big = @(Get-ChildItem -Path $Dir -Filter "*.exe" -File -ErrorAction SilentlyContinue | Sort-Object Length -Descending)
    if ($big.Count -gt 0) { return $big[0].FullName }
    return $null
}

# ------------------------------------------------------------------ Load Initial State
$script:Ini = Read-IniMap $script:IniPath
$script:Extra = Parse-Extra $(if ($script:Ini.Contains("Extra")) { $script:Ini["Extra"] } else { "" })
$initialGameDir = if ($script:Ini.Contains("GameDir")) { $script:Ini["GameDir"] } else { "" }
$script:Hw = Get-HardwareHealth $initialGameDir

# Dynamic Accent Palette (AMD Crimson-Amber vs NVIDIA Emerald)
if ($script:Hw.Vendor -eq "nvidia") {
    $AccentHex       = "#10B981"
    $AccentLightHex  = "#34D399"
    $AccentGlowHex   = "#00E676"
    $AccentBgHex     = "#2410B981"
    $OrbPrimaryHex   = "#4810B981"
    $OrbSecondaryHex = "#3A2563EB"
} else {
    $AccentHex       = "#FF4D2E"
    $AccentLightHex  = "#FF8A3D"
    $AccentGlowHex   = "#FF5722"
    $AccentBgHex     = "#24FF4D2E"
    $OrbPrimaryHex   = "#48FF4D2E"
    $OrbSecondaryHex = "#3A7C3AED"
}

# ------------------------------------------------------------------ WPF XAML (Dark Glassmorphism + Storyboards)
$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Nextena Launcher"
        Width="1060" Height="710"
        WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        ResizeMode="CanMinimize" WindowStartupLocation="CenterScreen"
        FontFamily="Segoe UI">
    <Window.Resources>
        <SolidColorBrush x:Key="AccentBrush" Color="$AccentHex"/>
        <SolidColorBrush x:Key="AccentLightBrush" Color="$AccentLightHex"/>
        <SolidColorBrush x:Key="AccentBgBrush" Color="$AccentBgHex"/>
        <LinearGradientBrush x:Key="AccentGrad" StartPoint="0,0" EndPoint="1,0">
            <GradientStop Color="$AccentHex" Offset="0"/>
            <GradientStop Color="$AccentLightHex" Offset="1"/>
        </LinearGradientBrush>
        <SolidColorBrush x:Key="GlassCard" Color="#CC141821"/>
        <SolidColorBrush x:Key="GlassBorder" Color="#26FFFFFF"/>
        <SolidColorBrush x:Key="TextPrimary" Color="#F3F5F8"/>
        <SolidColorBrush x:Key="TextMuted" Color="#94A3B8"/>

        <Style x:Key="NavButton" TargetType="Button">
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="Foreground" Value="#94A3B8"/>
            <Setter Property="FontSize" Value="13.5"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Height" Value="42"/>
            <Setter Property="Padding" Value="16,0"/>
            <Setter Property="HorizontalContentAlignment" Value="Left"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bd" Background="{TemplateBinding Background}" CornerRadius="10" Margin="0,2">
                            <Grid>
                                <Border x:Name="pill" Width="3.5" Height="20" CornerRadius="2" HorizontalAlignment="Left" VerticalAlignment="Center" Margin="3,0,0,0" Background="{StaticResource AccentGrad}" Visibility="Collapsed">
                                    <Border.Effect>
                                        <DropShadowEffect Color="$AccentGlowHex" BlurRadius="10" ShadowDepth="0" Opacity="0.95"/>
                                    </Border.Effect>
                                </Border>
                                <ContentPresenter VerticalAlignment="Center" Margin="{TemplateBinding Padding}"/>
                            </Grid>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="Tag" Value="Active">
                                <Setter TargetName="pill" Property="Visibility" Value="Visible"/>
                            </Trigger>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#1CFFFFFF"/>
                                <Setter Property="Foreground" Value="#FFFFFF"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="HealthCardBorder" TargetType="Border">
            <Setter Property="Background" Value="{StaticResource GlassCard}"/>
            <Setter Property="BorderBrush" Value="{StaticResource GlassBorder}"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="CornerRadius" Value="12"/>
            <Setter Property="Padding" Value="11,9"/>
            <Setter Property="RenderTransform">
                <Setter.Value>
                    <TranslateTransform Y="0"/>
                </Setter.Value>
            </Setter>
            <Style.Triggers>
                <Trigger Property="IsMouseOver" Value="True">
                    <Setter Property="BorderBrush" Value="$AccentLightHex"/>
                    <Setter Property="Background" Value="#DC1A202E"/>
                    <Trigger.EnterActions>
                        <BeginStoryboard>
                            <Storyboard>
                                <DoubleAnimation Storyboard.TargetProperty="(UIElement.RenderTransform).(TranslateTransform.Y)" To="-3" Duration="0:0:0.15"/>
                            </Storyboard>
                        </BeginStoryboard>
                    </Trigger.EnterActions>
                    <Trigger.ExitActions>
                        <BeginStoryboard>
                            <Storyboard>
                                <DoubleAnimation Storyboard.TargetProperty="(UIElement.RenderTransform).(TranslateTransform.Y)" To="0" Duration="0:0:0.18"/>
                            </Storyboard>
                        </BeginStoryboard>
                    </Trigger.ExitActions>
                </Trigger>
            </Style.Triggers>
        </Style>

        <Style x:Key="GlassBtn" TargetType="Button">
            <Setter Property="Background" Value="#1CFFFFFF"/>
            <Setter Property="Foreground" Value="#F3F5F8"/>
            <Setter Property="FontSize" Value="12.5"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Padding" Value="14,8"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bd" Background="{TemplateBinding Background}" BorderBrush="#28FFFFFF" BorderThickness="1" CornerRadius="9" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#30FFFFFF"/>
                                <Setter TargetName="bd" Property="BorderBrush" Value="$AccentLightHex"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter Property="Opacity" Value="0.45"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="HeroBtn" TargetType="Button">
            <Setter Property="Background" Value="{StaticResource AccentGrad}"/>
            <Setter Property="Foreground" Value="#FFFFFF"/>
            <Setter Property="FontSize" Value="16"/>
            <Setter Property="FontWeight" Value="Bold"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Grid>
                            <Border x:Name="bd" Background="{TemplateBinding Background}" CornerRadius="12" Padding="{TemplateBinding Padding}">
                                <Border.Effect>
                                    <DropShadowEffect x:Name="glow" Color="$AccentGlowHex" BlurRadius="22" ShadowDepth="0" Opacity="0.58"/>
                                </Border.Effect>
                                <Grid ClipToBounds="True">
                                    <Rectangle x:Name="shimmer" Width="64" IsHitTestVisible="False" HorizontalAlignment="Left" Opacity="0.28">
                                        <Rectangle.Fill>
                                            <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
                                                <GradientStop Color="#00FFFFFF" Offset="0"/>
                                                <GradientStop Color="#DDFFFFFF" Offset="0.5"/>
                                                <GradientStop Color="#00FFFFFF" Offset="1"/>
                                            </LinearGradientBrush>
                                        </Rectangle.Fill>
                                        <Rectangle.RenderTransform>
                                            <TransformGroup>
                                                <SkewTransform AngleX="-24"/>
                                                <TranslateTransform x:Name="shimmerX" X="-120"/>
                                            </TransformGroup>
                                        </Rectangle.RenderTransform>
                                    </Rectangle>
                                    <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                </Grid>
                            </Border>
                        </Grid>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="bd" Property="Opacity" Value="0.95"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter Property="Opacity" Value="0.45"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="ProfileCard" TargetType="Button">
            <Setter Property="Background" Value="#B8161B26"/>
            <Setter Property="BorderBrush" Value="#24FFFFFF"/>
            <Setter Property="BorderThickness" Value="1.5"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="RenderTransform">
                <Setter.Value>
                    <TranslateTransform Y="0"/>
                </Setter.Value>
            </Setter>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="12" Padding="14,12">
                            <ContentPresenter/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#DE1E2638"/>
                                <Setter TargetName="bd" Property="BorderBrush" Value="$AccentLightHex"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
            <Style.Triggers>
                <Trigger Property="IsMouseOver" Value="True">
                    <Trigger.EnterActions>
                        <BeginStoryboard>
                            <Storyboard>
                                <DoubleAnimation Storyboard.TargetProperty="(UIElement.RenderTransform).(TranslateTransform.Y)" To="-3" Duration="0:0:0.15"/>
                            </Storyboard>
                        </BeginStoryboard>
                    </Trigger.EnterActions>
                    <Trigger.ExitActions>
                        <BeginStoryboard>
                            <Storyboard>
                                <DoubleAnimation Storyboard.TargetProperty="(UIElement.RenderTransform).(TranslateTransform.Y)" To="0" Duration="0:0:0.18"/>
                            </Storyboard>
                        </BeginStoryboard>
                    </Trigger.ExitActions>
                </Trigger>
            </Style.Triggers>
        </Style>

        <!-- Full Dark Custom ComboBoxItem (zero white/blue Windows chrome) -->
        <Style TargetType="ComboBoxItem">
            <Setter Property="Foreground" Value="#E2E8F0"/>
            <Setter Property="Background" Value="Transparent"/>
            <Setter Property="FontSize" Value="12.5"/>
            <Setter Property="Padding" Value="10,7"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ComboBoxItem">
                        <Border x:Name="bd" Background="{TemplateBinding Background}" CornerRadius="7" Padding="{TemplateBinding Padding}" Margin="2,1">
                            <ContentPresenter VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsHighlighted" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#24FFFFFF"/>
                                <Setter Property="Foreground" Value="#FFFFFF"/>
                            </Trigger>
                            <Trigger Property="IsSelected" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="{StaticResource AccentBgBrush}"/>
                                <Setter Property="Foreground" Value="{StaticResource AccentLightBrush}"/>
                                <Setter Property="FontWeight" Value="SemiBold"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Full Dark Custom ComboBox -->
        <Style TargetType="ComboBox">
            <Setter Property="Background" Value="#141722"/>
            <Setter Property="Foreground" Value="#F4F6FB"/>
            <Setter Property="BorderBrush" Value="#2A3042"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="Height" Value="36"/>
            <Setter Property="FontSize" Value="12.5"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ComboBox">
                        <Grid>
                            <ToggleButton x:Name="toggle" Focusable="False" ClickMode="Press"
                                          IsChecked="{Binding IsDropDownOpen, Mode=TwoWay, RelativeSource={RelativeSource TemplatedParent}}">
                                <ToggleButton.Template>
                                    <ControlTemplate TargetType="ToggleButton">
                                        <Border x:Name="box" Background="#141722" BorderBrush="#2A3042" BorderThickness="1" CornerRadius="9">
                                            <Grid>
                                                <Grid.ColumnDefinitions>
                                                    <ColumnDefinition Width="*"/>
                                                    <ColumnDefinition Width="32"/>
                                                </Grid.ColumnDefinitions>
                                                <Path x:Name="arrow" Grid.Column="1" Data="M 0 0 L 4.5 4.5 L 9 0" Stroke="#94A3B8" StrokeThickness="1.8"
                                                      StrokeStartLineCap="Round" StrokeEndLineCap="Round" HorizontalAlignment="Center" VerticalAlignment="Center"/>
                                            </Grid>
                                        </Border>
                                        <ControlTemplate.Triggers>
                                            <Trigger Property="IsMouseOver" Value="True">
                                                <Setter TargetName="box" Property="BorderBrush" Value="$AccentLightHex"/>
                                                <Setter TargetName="box" Property="Background" Value="#1A1F2E"/>
                                                <Setter TargetName="arrow" Property="Stroke" Value="#FFFFFF"/>
                                            </Trigger>
                                            <Trigger Property="IsChecked" Value="True">
                                                <Setter TargetName="box" Property="BorderBrush" Value="$AccentHex"/>
                                                <Setter TargetName="arrow" Property="Stroke" Value="$AccentLightHex"/>
                                            </Trigger>
                                        </ControlTemplate.Triggers>
                                    </ControlTemplate>
                                </ToggleButton.Template>
                            </ToggleButton>
                            <ContentPresenter x:Name="content" IsHitTestVisible="False" Margin="12,0,32,0" VerticalAlignment="Center" HorizontalAlignment="Left"
                                              Content="{TemplateBinding SelectionBoxItem}" ContentTemplate="{TemplateBinding SelectionBoxItemTemplate}"/>
                            <Popup x:Name="PART_Popup" Placement="Bottom" IsOpen="{TemplateBinding IsDropDownOpen}" AllowsTransparency="True" Focusable="False" PopupAnimation="Fade">
                                <Border MinWidth="{TemplateBinding ActualWidth}" MaxHeight="240" Margin="0,4,0,0"
                                        Background="#FA10131C" BorderBrush="$AccentHex" BorderThickness="1" CornerRadius="10" Padding="4">
                                    <Border.Effect>
                                        <DropShadowEffect Color="#000000" BlurRadius="18" ShadowDepth="4" Opacity="0.78"/>
                                    </Border.Effect>
                                    <ScrollViewer VerticalScrollBarVisibility="Auto">
                                        <StackPanel IsItemsHost="True"/>
                                    </ScrollViewer>
                                </Border>
                            </Popup>
                        </Grid>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Modern Animated Pill Toggle Switch (for all CheckBoxes) -->
        <Style TargetType="CheckBox">
            <Setter Property="Foreground" Value="#E2E8F0"/>
            <Setter Property="FontSize" Value="13"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="VerticalContentAlignment" Value="Center"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="CheckBox">
                        <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                            <Grid Width="42" Height="22" Margin="0,0,10,0">
                                <Border x:Name="track" CornerRadius="11" Background="#252C3D" BorderBrush="#33FFFFFF" BorderThickness="1"/>
                                <Ellipse x:Name="thumb" Width="16" Height="16" Fill="#F8FAFC" HorizontalAlignment="Left" VerticalAlignment="Center">
                                    <Ellipse.RenderTransform>
                                        <TranslateTransform x:Name="thumbX" X="3"/>
                                    </Ellipse.RenderTransform>
                                </Ellipse>
                            </Grid>
                            <ContentPresenter VerticalAlignment="Center"/>
                        </StackPanel>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsChecked" Value="True">
                                <Setter TargetName="track" Property="Background" Value="{StaticResource AccentGrad}"/>
                                <Setter TargetName="track" Property="BorderBrush" Value="$AccentLightHex"/>
                                <Trigger.EnterActions>
                                    <BeginStoryboard>
                                        <Storyboard>
                                            <DoubleAnimation Storyboard.TargetName="thumbX" Storyboard.TargetProperty="X" To="23" Duration="0:0:0.16"/>
                                        </Storyboard>
                                    </BeginStoryboard>
                                </Trigger.EnterActions>
                                <Trigger.ExitActions>
                                    <BeginStoryboard>
                                        <Storyboard>
                                            <DoubleAnimation Storyboard.TargetName="thumbX" Storyboard.TargetProperty="X" To="3" Duration="0:0:0.16"/>
                                        </Storyboard>
                                    </BeginStoryboard>
                                </Trigger.ExitActions>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Glowing Custom Slider -->
        <Style TargetType="Slider">
            <Setter Property="Height" Value="26"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Slider">
                        <Grid VerticalAlignment="Center">
                            <Border Height="6" CornerRadius="3" Background="#24FFFFFF" VerticalAlignment="Center"/>
                            <Track x:Name="PART_Track">
                                <Track.DecreaseRepeatButton>
                                    <RepeatButton Command="Slider.DecreaseLarge">
                                        <RepeatButton.Template>
                                            <ControlTemplate TargetType="RepeatButton">
                                                <Border Height="6" CornerRadius="3" Background="{StaticResource AccentGrad}" VerticalAlignment="Center"/>
                                            </ControlTemplate>
                                        </RepeatButton.Template>
                                    </RepeatButton>
                                </Track.DecreaseRepeatButton>
                                <Track.IncreaseRepeatButton>
                                    <RepeatButton Command="Slider.IncreaseLarge">
                                        <RepeatButton.Template>
                                            <ControlTemplate TargetType="RepeatButton">
                                                <Border Height="6" Background="Transparent"/>
                                            </ControlTemplate>
                                        </RepeatButton.Template>
                                    </RepeatButton>
                                </Track.IncreaseRepeatButton>
                                <Track.Thumb>
                                    <Thumb Width="18" Height="18">
                                        <Thumb.Template>
                                            <ControlTemplate TargetType="Thumb">
                                                <Ellipse Fill="#FFFFFF" Stroke="$AccentHex" StrokeThickness="3">
                                                    <Ellipse.Effect>
                                                        <DropShadowEffect Color="$AccentGlowHex" BlurRadius="12" ShadowDepth="0" Opacity="0.9"/>
                                                    </Ellipse.Effect>
                                                </Ellipse>
                                            </ControlTemplate>
                                        </Thumb.Template>
                                    </Thumb>
                                </Track.Thumb>
                            </Track>
                        </Grid>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="TextBox">
            <Setter Property="Background" Value="#141722"/>
            <Setter Property="Foreground" Value="#F4F6FB"/>
            <Setter Property="BorderBrush" Value="#2A3042"/>
            <Setter Property="CaretBrush" Value="$AccentLightHex"/>
            <Setter Property="Padding" Value="10,6"/>
            <Setter Property="FontSize" Value="12.5"/>
        </Style>
    </Window.Resources>

    <Grid Margin="14">
        <Border x:Name="RootBorder" CornerRadius="18" Background="#F20B0E14" BorderBrush="#2EFFFFFF" BorderThickness="1" Opacity="0">
            <Border.Effect>
                <DropShadowEffect Color="#000000" BlurRadius="28" ShadowDepth="6" Opacity="0.72"/>
            </Border.Effect>
            <Grid ClipToBounds="True">
                <Grid.RowDefinitions>
                    <RowDefinition Height="3"/>
                    <RowDefinition Height="56"/>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="*"/>
                    <RowDefinition Height="32"/>
                </Grid.RowDefinitions>

                <!-- Cinematic Ambient Breathing Orbs & Glass Sheen -->
                <Canvas Grid.RowSpan="5" IsHitTestVisible="False">
                    <Ellipse x:Name="AuraOrb1" Width="540" Height="540" Canvas.Left="-140" Canvas.Top="-180" Opacity="0.55">
                        <Ellipse.Fill>
                            <RadialGradientBrush>
                                <GradientStop Color="$OrbPrimaryHex" Offset="0"/>
                                <GradientStop Color="#00000000" Offset="1"/>
                            </RadialGradientBrush>
                        </Ellipse.Fill>
                    </Ellipse>
                    <Ellipse x:Name="AuraOrb2" Width="500" Height="500" Canvas.Left="680" Canvas.Top="340" Opacity="0.45">
                        <Ellipse.Fill>
                            <RadialGradientBrush>
                                <GradientStop Color="$OrbSecondaryHex" Offset="0"/>
                                <GradientStop Color="#00000000" Offset="1"/>
                            </RadialGradientBrush>
                        </Ellipse.Fill>
                    </Ellipse>
                </Canvas>
                <Border Grid.RowSpan="2" IsHitTestVisible="False" CornerRadius="18,18,0,0">
                    <Border.Background>
                        <LinearGradientBrush StartPoint="0,0" EndPoint="0.4,1">
                            <GradientStop Color="#16FFFFFF" Offset="0"/>
                            <GradientStop Color="#04FFFFFF" Offset="0.55"/>
                            <GradientStop Color="#00FFFFFF" Offset="1"/>
                        </LinearGradientBrush>
                    </Border.Background>
                </Border>

                <!-- Top Neon Accent Bar -->
                <Border Grid.Row="0" CornerRadius="18,18,0,0" Background="{StaticResource AccentGrad}"/>

                <!-- Custom Title Bar -->
                <Grid x:Name="TitleBar" Grid.Row="1" Background="#01000000" Margin="20,0,14,0">
                    <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="Auto"/>
                        <ColumnDefinition Width="*"/>
                        <ColumnDefinition Width="Auto"/>
                    </Grid.ColumnDefinitions>
                    <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                        <Border Width="10" Height="10" CornerRadius="5" Background="{StaticResource AccentGrad}" Margin="0,0,10,0">
                            <Border.Effect>
                                <DropShadowEffect Color="$AccentGlowHex" BlurRadius="10" ShadowDepth="0" Opacity="0.9"/>
                            </Border.Effect>
                        </Border>
                        <TextBlock Text="NEXTENA" Foreground="#FFFFFF" FontSize="17" FontWeight="Bold"/>
                        <Border Background="{StaticResource AccentBgBrush}" BorderBrush="{StaticResource AccentBrush}" BorderThickness="1" CornerRadius="6" Padding="7,2" Margin="10,0,0,0" VerticalAlignment="Center">
                            <TextBlock x:Name="TxtVersionBadge" Text="$($script:LauncherVersion)" Foreground="{StaticResource AccentLightBrush}" FontSize="11" FontWeight="Bold"/>
                        </Border>
                        <TextBlock x:Name="TxtSubtitle" Text="" Foreground="{StaticResource TextMuted}" FontSize="12" Margin="12,1,0,0" VerticalAlignment="Center"/>
                    </StackPanel>

                    <StackPanel Grid.Column="2" Orientation="Horizontal" VerticalAlignment="Center">
                        <Button x:Name="BtnLang" Content="TR | EN" Style="{StaticResource GlassBtn}" Padding="10,5" Margin="0,0,10,0" FontSize="11.5"/>
                        <Button x:Name="BtnMin" Content="—" Style="{StaticResource GlassBtn}" Width="34" Height="30" Padding="0" Margin="0,0,6,0"/>
                        <Button x:Name="BtnClose" Content="✕" Style="{StaticResource GlassBtn}" Width="34" Height="30" Padding="0"/>
                    </StackPanel>
                </Grid>

                <!-- Update Notification Banner (Collapsed by default) -->
                <Border x:Name="UpdateBanner" Grid.Row="2" Visibility="Collapsed" Margin="20,0,20,10" CornerRadius="10" Background="{StaticResource AccentBgBrush}" BorderBrush="{StaticResource AccentBrush}" BorderThickness="1" Padding="14,8">
                    <Grid>
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*"/>
                            <ColumnDefinition Width="Auto"/>
                        </Grid.ColumnDefinitions>
                        <TextBlock x:Name="TxtUpdateBanner" Foreground="#FFFFFF" FontSize="13" FontWeight="SemiBold" VerticalAlignment="Center"/>
                        <Button x:Name="BtnBannerUpdate" Grid.Column="1" Content="UPDATE" Style="{StaticResource HeroBtn}" FontSize="12" Padding="16,6"/>
                    </Grid>
                </Border>

                <!-- Body: Sidebar + Content -->
                <Grid Grid.Row="3" Margin="20,4,20,10">
                    <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="196"/>
                        <ColumnDefinition Width="16"/>
                        <ColumnDefinition Width="*"/>
                    </Grid.ColumnDefinitions>

                    <!-- Left Navigation Sidebar -->
                    <Border Grid.Column="0" Background="#9911151E" BorderBrush="{StaticResource GlassBorder}" BorderThickness="1" CornerRadius="14" Padding="10">
                        <DockPanel>
                            <StackPanel DockPanel.Dock="Top">
                                <Button x:Name="NavHome" Style="{StaticResource NavButton}" Content="Ana Sayfa"/>
                                <Button x:Name="NavDisplay" Style="{StaticResource NavButton}" Content="Görüntü &amp; Kontrol"/>
                                <Button x:Name="NavTools" Style="{StaticResource NavButton}" Content="Araçlar &amp; Özet"/>
                                <Button x:Name="NavAdvanced" Style="{StaticResource NavButton}" Content="Gelişmiş"/>
                            </StackPanel>
                            <Border DockPanel.Dock="Bottom" VerticalAlignment="Bottom" Background="#661A202E" CornerRadius="10" Padding="10,8" BorderBrush="#1CFFFFFF" BorderThickness="1">
                                <StackPanel>
                                    <TextBlock x:Name="TxtSidebarGpu" Text="" Foreground="#E2E8F0" FontSize="11" FontWeight="SemiBold" TextTrimming="CharacterEllipsis"/>
                                    <TextBlock x:Name="TxtSidebarSpec" Text="" Foreground="{StaticResource TextMuted}" FontSize="10.5" Margin="0,2,0,0" TextTrimming="CharacterEllipsis"/>
                                </StackPanel>
                            </Border>
                        </DockPanel>
                    </Border>

                    <!-- Right Content Host -->
                    <Grid x:Name="TabHost" Grid.Column="2">
                        <Grid.RenderTransform>
                            <TranslateTransform x:Name="TabSlide" X="0"/>
                        </Grid.RenderTransform>

                        <!-- ==================== TAB 1: HOME ==================== -->
                        <ScrollViewer x:Name="PanelHome" VerticalScrollBarVisibility="Auto" Visibility="Visible">
                            <StackPanel>
                                <!-- Cinematic Hero Status Strip -->
                                <Border x:Name="CardHeroStrip" CornerRadius="13" Padding="16,10" Margin="0,0,0,12" BorderBrush="#2CFFFFFF" BorderThickness="1">
                                    <Border.Background>
                                        <LinearGradientBrush StartPoint="0,0" EndPoint="1,0">
                                            <GradientStop Color="#30FF4D2E" Offset="0"/>
                                            <GradientStop Color="#CC141821" Offset="0.45"/>
                                            <GradientStop Color="#CC11151E" Offset="1"/>
                                        </LinearGradientBrush>
                                    </Border.Background>
                                    <Grid>
                                        <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                                            <TextBlock Text="NEXTENA" Foreground="#FFFFFF" FontSize="15" FontWeight="Bold"/>
                                            <TextBlock Text=" $($script:LauncherVersion)" Foreground="{StaticResource AccentLightBrush}" FontSize="15" FontWeight="Bold"/>
                                            <TextBlock Text="  •  RDNA 2/3/4 &amp; RTX Ready" Foreground="{StaticResource TextMuted}" FontSize="12" VerticalAlignment="Center" Margin="6,1,0,0"/>
                                        </StackPanel>
                                        <Border HorizontalAlignment="Right" Background="#2222C55E" BorderBrush="#5522C55E" BorderThickness="1" CornerRadius="8" Padding="9,3">
                                            <TextBlock Text="OOM-FREE  •  ZERO GAME ASSETS" Foreground="#4ADE80" FontSize="10" FontWeight="Bold"/>
                                        </Border>
                                    </Grid>
                                </Border>

                                <!-- Hardware Health Strip -->
                                <UniformGrid x:Name="CardHealth" Columns="4" Margin="0,0,0,12">
                                    <Border Style="{StaticResource HealthCardBorder}" Margin="0,0,8,0">
                                        <StackPanel>
                                            <StackPanel Orientation="Horizontal">
                                                <Ellipse x:Name="DotGpu" Width="8" Height="8" Fill="#22C55E" Margin="0,0,6,0"/>
                                                <TextBlock x:Name="LblHealthGpu" Text="GPU" Foreground="{StaticResource TextMuted}" FontSize="10" FontWeight="Bold"/>
                                            </StackPanel>
                                            <TextBlock x:Name="TxtHealthGpu" Text="" Foreground="{StaticResource TextPrimary}" FontSize="11.5" FontWeight="SemiBold" Margin="0,4,0,0" TextTrimming="CharacterEllipsis"/>
                                        </StackPanel>
                                    </Border>
                                    <Border Style="{StaticResource HealthCardBorder}" Margin="0,0,8,0">
                                        <StackPanel>
                                            <StackPanel Orientation="Horizontal">
                                                <Ellipse x:Name="DotRam" Width="8" Height="8" Fill="#22C55E" Margin="0,0,6,0"/>
                                                <TextBlock x:Name="LblHealthRam" Text="RAM" Foreground="{StaticResource TextMuted}" FontSize="10" FontWeight="Bold"/>
                                            </StackPanel>
                                            <TextBlock x:Name="TxtHealthRam" Text="" Foreground="{StaticResource TextPrimary}" FontSize="11.5" FontWeight="SemiBold" Margin="0,4,0,0" TextTrimming="CharacterEllipsis"/>
                                        </StackPanel>
                                    </Border>
                                    <Border Style="{StaticResource HealthCardBorder}" Margin="0,0,8,0">
                                        <StackPanel>
                                            <StackPanel Orientation="Horizontal">
                                                <Ellipse x:Name="DotDisk" Width="8" Height="8" Fill="#22C55E" Margin="0,0,6,0"/>
                                                <TextBlock x:Name="LblHealthDisk" Text="DISK" Foreground="{StaticResource TextMuted}" FontSize="10" FontWeight="Bold"/>
                                            </StackPanel>
                                            <TextBlock x:Name="TxtHealthDisk" Text="" Foreground="{StaticResource TextPrimary}" FontSize="11.5" FontWeight="SemiBold" Margin="0,4,0,0" TextTrimming="CharacterEllipsis"/>
                                        </StackPanel>
                                    </Border>
                                    <Border Style="{StaticResource HealthCardBorder}">
                                        <StackPanel>
                                            <StackPanel Orientation="Horizontal">
                                                <Ellipse x:Name="DotVc" Width="8" Height="8" Fill="#22C55E" Margin="0,0,6,0"/>
                                                <TextBlock x:Name="LblHealthVc" Text="VC++" Foreground="{StaticResource TextMuted}" FontSize="10" FontWeight="Bold"/>
                                            </StackPanel>
                                            <TextBlock x:Name="TxtHealthVc" Text="" Foreground="{StaticResource TextPrimary}" FontSize="11.5" FontWeight="SemiBold" Margin="0,4,0,0" TextTrimming="CharacterEllipsis"/>
                                        </StackPanel>
                                    </Border>
                                </UniformGrid>

                                <!-- One-Click Installer / Updater Card -->
                                <Border x:Name="CardSetup" Background="{StaticResource GlassCard}" BorderBrush="{StaticResource GlassBorder}" BorderThickness="1" CornerRadius="14" Padding="16,12" Margin="0,0,0,12">
                                    <StackPanel>
                                        <Grid>
                                            <Grid.ColumnDefinitions>
                                                <ColumnDefinition Width="*"/>
                                                <ColumnDefinition Width="Auto"/>
                                            </Grid.ColumnDefinitions>
                                            <StackPanel>
                                                <TextBlock x:Name="LblSetupTitle" Text="Installer" Foreground="{StaticResource TextPrimary}" FontSize="13.5" FontWeight="Bold"/>
                                                <TextBlock x:Name="TxtSetupStatus" Text="" Foreground="{StaticResource TextMuted}" FontSize="12" Margin="0,3,0,0"/>
                                            </StackPanel>
                                            <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
                                                <Button x:Name="BtnChangeInstallDir" Style="{StaticResource GlassBtn}" Content="Folder" Margin="0,0,8,0"/>
                                                <Button x:Name="BtnCreateShortcut" Style="{StaticResource GlassBtn}" Content="Shortcut" Margin="0,0,8,0"/>
                                                <Button x:Name="BtnInstallOrUpdate" Style="{StaticResource HeroBtn}" Content="INSTALL" FontSize="12.5" Padding="18,8"/>
                                            </StackPanel>
                                        </Grid>
                                        <Grid x:Name="ProgressArea" Visibility="Collapsed" Margin="0,10,0,0">
                                            <Grid.RowDefinitions>
                                                <RowDefinition Height="Auto"/>
                                                <RowDefinition Height="8"/>
                                            </Grid.RowDefinitions>
                                            <TextBlock x:Name="TxtProgressInfo" Foreground="{StaticResource AccentLightBrush}" FontSize="11.5" Margin="0,0,0,5"/>
                                            <ProgressBar x:Name="InstallProgress" Grid.Row="1" Minimum="0" Maximum="100" Value="0" Foreground="{StaticResource AccentBrush}" Background="#22FFFFFF" BorderThickness="0"/>
                                        </Grid>
                                    </StackPanel>
                                </Border>

                                <!-- Game Directory Card -->
                                <Border x:Name="CardGameDir" Background="{StaticResource GlassCard}" BorderBrush="{StaticResource GlassBorder}" BorderThickness="1" CornerRadius="14" Padding="16,12" Margin="0,0,0,12">
                                    <StackPanel>
                                        <TextBlock x:Name="LblGameDirTitle" Text="Game Directory" Foreground="{StaticResource TextPrimary}" FontSize="13.5" FontWeight="Bold"/>
                                        <Grid Margin="0,8,0,0">
                                            <Grid.ColumnDefinitions>
                                                <ColumnDefinition Width="*"/>
                                                <ColumnDefinition Width="Auto"/>
                                            </Grid.ColumnDefinitions>
                                            <TextBox x:Name="TxtGameDir" IsReadOnly="False" VerticalContentAlignment="Center"/>
                                            <Button x:Name="BtnBrowseGame" Grid.Column="1" Style="{StaticResource GlassBtn}" Content="Browse..." Margin="10,0,0,0"/>
                                        </Grid>
                                        <TextBlock x:Name="TxtGameDirHint" Text="" Foreground="{StaticResource TextMuted}" FontSize="11.5" Margin="0,6,0,0"/>
                                    </StackPanel>
                                </Border>

                                <!-- 3 Profile Cards -->
                                <TextBlock x:Name="LblProfilesTitle" Text="Profiles" Foreground="{StaticResource TextPrimary}" FontSize="13.5" FontWeight="Bold" Margin="2,0,0,8"/>
                                <UniformGrid x:Name="CardProfiles" Columns="3" Margin="0,0,0,16">
                                    <Button x:Name="BtnProfSafe" Style="{StaticResource ProfileCard}" Margin="0,0,10,0">
                                        <StackPanel>
                                            <TextBlock x:Name="LblProfSafeTitle" Text="8 GB Safe" Foreground="#FFFFFF" FontSize="14" FontWeight="Bold"/>
                                            <TextBlock x:Name="LblProfSafeDesc" Text="" Foreground="{StaticResource TextMuted}" FontSize="11.5" TextWrapping="Wrap" Margin="0,5,0,0"/>
                                        </StackPanel>
                                    </Button>
                                    <Button x:Name="BtnProfBal" Style="{StaticResource ProfileCard}" Margin="0,0,10,0">
                                        <StackPanel>
                                            <TextBlock x:Name="LblProfBalTitle" Text="Balanced" Foreground="#FFFFFF" FontSize="14" FontWeight="Bold"/>
                                            <TextBlock x:Name="LblProfBalDesc" Text="" Foreground="{StaticResource TextMuted}" FontSize="11.5" TextWrapping="Wrap" Margin="0,5,0,0"/>
                                        </StackPanel>
                                    </Button>
                                    <Button x:Name="BtnProfPerf" Style="{StaticResource ProfileCard}">
                                        <StackPanel>
                                            <TextBlock x:Name="LblProfPerfTitle" Text="Performance" Foreground="#FFFFFF" FontSize="14" FontWeight="Bold"/>
                                            <TextBlock x:Name="LblProfPerfDesc" Text="" Foreground="{StaticResource TextMuted}" FontSize="11.5" TextWrapping="Wrap" Margin="0,5,0,0"/>
                                        </StackPanel>
                                    </Button>
                                </UniformGrid>

                                <!-- Hero PLAY + Pre-Warm Action Row -->
                                <Grid Margin="0,2,0,4">
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="Auto"/>
                                    </Grid.ColumnDefinitions>
                                    <Button x:Name="BtnPlay" Style="{StaticResource HeroBtn}" Content="PLAY" Height="54" FontSize="18" Padding="24,0"/>
                                    <Button x:Name="BtnWarm" Grid.Column="1" Style="{StaticResource GlassBtn}" Content="Pre-Warm Shaders" Height="54" Padding="20,0" Margin="12,0,0,0" FontSize="13"/>
                                </Grid>
                            </StackPanel>
                        </ScrollViewer>

                        <!-- ==================== TAB 2: DISPLAY & CONTROLS ==================== -->
                        <ScrollViewer x:Name="PanelDisplay" VerticalScrollBarVisibility="Auto" Visibility="Collapsed">
                            <StackPanel>
                                <Border Background="{StaticResource GlassCard}" BorderBrush="{StaticResource GlassBorder}" BorderThickness="1" CornerRadius="14" Padding="18,14" Margin="0,0,0,14">
                                    <StackPanel>
                                        <TextBlock x:Name="LblDisplayTitle" Text="Display" Foreground="{StaticResource TextPrimary}" FontSize="15" FontWeight="Bold" Margin="0,0,0,12"/>
                                        <UniformGrid Columns="2">
                                            <StackPanel Margin="0,0,14,12">
                                                <TextBlock x:Name="LblRes" Text="Resolution" Foreground="{StaticResource TextMuted}" FontSize="12" Margin="0,0,0,4"/>
                                                <ComboBox x:Name="CmbRes">
                                                    <ComboBoxItem Content="Auto"/>
                                                    <ComboBoxItem Content="1280x720"/>
                                                    <ComboBoxItem Content="1600x900"/>
                                                    <ComboBoxItem Content="1920x1080"/>
                                                    <ComboBoxItem Content="2560x1440"/>
                                                </ComboBox>
                                            </StackPanel>
                                            <StackPanel Margin="0,0,0,12">
                                                <TextBlock x:Name="LblUpscaler" Text="Upscaler" Foreground="{StaticResource TextMuted}" FontSize="12" Margin="0,0,0,4"/>
                                                <ComboBox x:Name="CmbUpscaler">
                                                    <ComboBoxItem Content="Auto"/>
                                                    <ComboBoxItem Content="FSR 3"/>
                                                    <ComboBoxItem Content="FSR 4"/>
                                                    <ComboBoxItem Content="Off"/>
                                                </ComboBox>
                                            </StackPanel>
                                            <StackPanel Margin="0,0,14,12">
                                                <TextBlock x:Name="LblUpQual" Text="Upscale Quality" Foreground="{StaticResource TextMuted}" FontSize="12" Margin="0,0,0,4"/>
                                                <ComboBox x:Name="CmbUpQual">
                                                    <ComboBoxItem Content="Performance"/>
                                                    <ComboBoxItem Content="Balanced"/>
                                                    <ComboBoxItem Content="Quality"/>
                                                </ComboBox>
                                            </StackPanel>
                                            <StackPanel Margin="0,0,0,12">
                                                <TextBlock x:Name="LblFrameGen" Text="Frame Generation" Foreground="{StaticResource TextMuted}" FontSize="12" Margin="0,0,0,4"/>
                                                <ComboBox x:Name="CmbFrameGen">
                                                    <ComboBoxItem Content="Auto"/>
                                                    <ComboBoxItem Content="On"/>
                                                    <ComboBoxItem Content="Off"/>
                                                </ComboBox>
                                            </StackPanel>
                                            <StackPanel Margin="0,0,14,4">
                                                <TextBlock x:Name="LblWindow" Text="Window Mode" Foreground="{StaticResource TextMuted}" FontSize="12" Margin="0,0,0,4"/>
                                                <ComboBox x:Name="CmbWindow">
                                                    <ComboBoxItem Content="Borderless"/>
                                                    <ComboBoxItem Content="Windowed"/>
                                                </ComboBox>
                                            </StackPanel>
                                            <StackPanel Margin="0,0,0,4">
                                                <TextBlock x:Name="LblNightLight" Text="Night Lighting" Foreground="{StaticResource TextMuted}" FontSize="12" Margin="0,0,0,4"/>
                                                <ComboBox x:Name="CmbNightLight">
                                                    <ComboBoxItem x:Name="CmbNightNat" Content="Natural"/>
                                                    <ComboBoxItem x:Name="CmbNightBri" Content="Bright"/>
                                                </ComboBox>
                                            </StackPanel>
                                            <StackPanel Margin="0,8,14,4">
                                                <TextBlock x:Name="LblVrs" Text="VRS" Foreground="{StaticResource TextMuted}" FontSize="12" Margin="0,0,0,4"/>
                                                <ComboBox x:Name="CmbVrs">
                                                    <ComboBoxItem x:Name="CmbVrsOff" Content="Off (1x1)"/>
                                                    <ComboBoxItem x:Name="CmbVrsBal" Content="Balanced (2x1)"/>
                                                    <ComboBoxItem x:Name="CmbVrsAgg" Content="Aggressive (2x2)"/>
                                                </ComboBox>
                                            </StackPanel>
                                        </UniformGrid>
                                    </StackPanel>
                                </Border>

                                <Border Background="{StaticResource GlassCard}" BorderBrush="{StaticResource GlassBorder}" BorderThickness="1" CornerRadius="14" Padding="18,14" Margin="0,0,0,14">
                                    <StackPanel>
                                        <TextBlock x:Name="LblControlsTitle" Text="Controls" Foreground="{StaticResource TextPrimary}" FontSize="15" FontWeight="Bold" Margin="0,0,0,12"/>
                                        <UniformGrid Columns="2" Margin="0,0,0,12">
                                            <CheckBox x:Name="ChkMouse" Content="Keyboard &amp; Mouse" Margin="0,4"/>
                                            <CheckBox x:Name="ChkSkipIntro" Content="Skip Intro" Margin="0,4"/>
                                            <CheckBox x:Name="ChkOverlay" Content="Performance Overlay" Margin="0,4"/>
                                            <CheckBox x:Name="ChkPadPrio" Content="Controller Priority" Margin="0,4"/>
                                            <CheckBox x:Name="ChkEvenPacing" Content="Even Frame Pacing" Margin="0,4"/>
                                        </UniformGrid>
                                        <StackPanel>
                                            <DockPanel Margin="0,0,0,4">
                                                <TextBlock x:Name="LblDeadzone" Text="LT Deadzone" Foreground="{StaticResource TextMuted}" FontSize="12"/>
                                                <TextBlock x:Name="TxtDeadzoneVal" Text="115" Foreground="{StaticResource AccentLightBrush}" FontSize="12" FontWeight="Bold" HorizontalAlignment="Right"/>
                                            </DockPanel>
                                            <Slider x:Name="SldDeadzone" Minimum="0" Maximum="200" Value="115" IsSnapToTickEnabled="True" TickFrequency="5"/>
                                        </StackPanel>
                                    </StackPanel>
                                </Border>

                                <Button x:Name="BtnSaveDisplay" Style="{StaticResource HeroBtn}" Content="Save Settings" Height="44" HorizontalAlignment="Right" Padding="28,0" FontSize="14"/>
                            </StackPanel>
                        </ScrollViewer>

                        <!-- ==================== TAB 3: TOOLS & LAST RUN ==================== -->
                        <ScrollViewer x:Name="PanelTools" VerticalScrollBarVisibility="Auto" Visibility="Collapsed">
                            <StackPanel>
                                <Border Background="{StaticResource GlassCard}" BorderBrush="{StaticResource GlassBorder}" BorderThickness="1" CornerRadius="14" Padding="18,14" Margin="0,0,0,14">
                                    <StackPanel>
                                        <DockPanel Margin="0,0,0,10">
                                            <TextBlock x:Name="LblLastRunTitle" Text="Last Run Summary" Foreground="{StaticResource TextPrimary}" FontSize="15" FontWeight="Bold"/>
                                            <TextBlock x:Name="TxtLastRunFile" Text="" Foreground="{StaticResource TextMuted}" FontSize="11.5" HorizontalAlignment="Right" VerticalAlignment="Center"/>
                                        </DockPanel>
                                        <TextBlock x:Name="TxtLastRunNone" Text="" Foreground="{StaticResource TextMuted}" FontSize="12.5" Visibility="Collapsed"/>
                                        <UniformGrid x:Name="GridLastRunStats" Columns="4">
                                            <Border Background="#771E2534" CornerRadius="10" Padding="12,10" Margin="0,0,8,0">
                                                <StackPanel>
                                                    <TextBlock x:Name="LblStatDur" Text="DURATION" Foreground="{StaticResource TextMuted}" FontSize="10" FontWeight="Bold"/>
                                                    <TextBlock x:Name="ValStatDur" Text="-" Foreground="#FFFFFF" FontSize="20" FontWeight="Bold" Margin="0,4,0,0"/>
                                                </StackPanel>
                                            </Border>
                                            <Border Background="#771E2534" CornerRadius="10" Padding="12,10" Margin="0,0,8,0">
                                                <StackPanel>
                                                    <TextBlock x:Name="LblStatFps" Text="AVG FPS" Foreground="{StaticResource TextMuted}" FontSize="10" FontWeight="Bold"/>
                                                    <TextBlock x:Name="ValStatFps" Text="-" Foreground="{StaticResource AccentLightBrush}" FontSize="20" FontWeight="Bold" Margin="0,4,0,0"/>
                                                </StackPanel>
                                            </Border>
                                            <Border Background="#771E2534" CornerRadius="10" Padding="12,10" Margin="0,0,8,0">
                                                <StackPanel>
                                                    <TextBlock x:Name="LblStatP50" Text="P50 FRAME" Foreground="{StaticResource TextMuted}" FontSize="10" FontWeight="Bold"/>
                                                    <TextBlock x:Name="ValStatP50" Text="-" Foreground="#FFFFFF" FontSize="20" FontWeight="Bold" Margin="0,4,0,0"/>
                                                </StackPanel>
                                            </Border>
                                            <Border Background="#771E2534" CornerRadius="10" Padding="12,10">
                                                <StackPanel>
                                                    <TextBlock x:Name="LblStatReclaim" Text="RECLAIMS" Foreground="{StaticResource TextMuted}" FontSize="10" FontWeight="Bold"/>
                                                    <TextBlock x:Name="ValStatReclaim" Text="-" Foreground="#22C55E" FontSize="20" FontWeight="Bold" Margin="0,4,0,0"/>
                                                </StackPanel>
                                            </Border>
                                        </UniformGrid>
                                    </StackPanel>
                                </Border>

                                <Border Background="{StaticResource GlassCard}" BorderBrush="{StaticResource GlassBorder}" BorderThickness="1" CornerRadius="14" Padding="18,14">
                                    <StackPanel>
                                        <TextBlock x:Name="LblToolsTitle" Text="Tools" Foreground="{StaticResource TextPrimary}" FontSize="15" FontWeight="Bold" Margin="0,0,0,12"/>
                                        <UniformGrid Columns="2">
                                            <Button x:Name="BtnToolOpenLogs" Style="{StaticResource GlassBtn}" Content="Open Logs" Height="42" Margin="0,0,10,10"/>
                                            <Button x:Name="BtnToolClearCache" Style="{StaticResource GlassBtn}" Content="Clear Cache" Height="42" Margin="0,0,0,10"/>
                                            <Button x:Name="BtnToolZipLogs" Style="{StaticResource GlassBtn}" Content="ZIP Logs" Height="42" Margin="0,0,10,10"/>
                                            <Button x:Name="BtnToolRestoreIni" Style="{StaticResource GlassBtn}" Content="Restore Backup" Height="42" Margin="0,0,0,10"/>
                                            <Button x:Name="BtnToolPagefile" Style="{StaticResource GlassBtn}" Content="Pagefile Helper" Height="42" Margin="0,0,10,10"/>
                                            <Button x:Name="BtnToolVc" Style="{StaticResource GlassBtn}" Content="Download VC++" Height="42" Margin="0,0,0,10"/>
                                            <Button x:Name="BtnToolDefAdd" Style="{StaticResource GlassBtn}" Content="Add Defender Exclusion" Height="42" Margin="0,0,10,0"/>
                                            <Button x:Name="BtnToolDefRemove" Style="{StaticResource GlassBtn}" Content="Remove Defender Exclusion" Height="42"/>
                                        </UniformGrid>
                                    </StackPanel>
                                </Border>
                            </StackPanel>
                        </ScrollViewer>

                        <!-- ==================== TAB 4: ADVANCED ==================== -->
                        <DockPanel x:Name="PanelAdvanced" Visibility="Collapsed">
                            <StackPanel DockPanel.Dock="Top" Margin="0,0,0,10">
                                <TextBlock x:Name="LblAdvTitle" Text="Advanced" Foreground="{StaticResource TextPrimary}" FontSize="15" FontWeight="Bold" Margin="0,0,0,8"/>
                                <Grid>
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="*"/>
                                        <ColumnDefinition Width="Auto"/>
                                    </Grid.ColumnDefinitions>
                                    <TextBox x:Name="TxtAdvSearch" Height="34" VerticalContentAlignment="Center"/>
                                    <Button x:Name="BtnAdvApply" Grid.Column="1" Style="{StaticResource HeroBtn}" Content="Apply" FontSize="13" Padding="20,6" Margin="10,0,0,0"/>
                                </Grid>
                            </StackPanel>
                            <Border Background="{StaticResource GlassCard}" BorderBrush="{StaticResource GlassBorder}" BorderThickness="1" CornerRadius="14" Padding="10">
                                <ScrollViewer VerticalScrollBarVisibility="Auto">
                                    <StackPanel x:Name="AdvListPanel"/>
                                </ScrollViewer>
                            </Border>
                        </DockPanel>
                    </Grid>
                </Grid>

                <!-- Bottom Status Bar -->
                <Border Grid.Row="4" Background="#66080A0F" CornerRadius="0,0,18,18" Padding="20,0">
                    <Grid>
                        <TextBlock x:Name="TxtFooterStatus" Text="Ready" Foreground="{StaticResource TextMuted}" FontSize="11.5" VerticalAlignment="Center"/>
                        <TextBlock Text="github.com/xSavunBeyHD/Nextena" Foreground="#64748B" FontSize="11" HorizontalAlignment="Right" VerticalAlignment="Center"/>
                    </Grid>
                </Border>
            </Grid>
        </Border>
    </Grid>
</Window>
"@

$reader = New-Object System.Xml.XmlNodeReader ([xml]$xaml)
$window = [Windows.Markup.XamlReader]::Load($reader)

function Get-Ctrl([string]$Name) { return $window.FindName($Name) }

# ------------------------------------------------------------------ Animations (60 FPS WPF Storyboards)
function Start-FadeAnim($Element, [double]$From, [double]$To, [int]$Ms, [int]$DelayMs = 0) {
    $anim = New-Object System.Windows.Media.Animation.DoubleAnimation
    $anim.From = $From; $anim.To = $To
    $anim.Duration = [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds($Ms))
    if ($DelayMs -gt 0) { $anim.BeginTime = [TimeSpan]::FromMilliseconds($DelayMs) }
    $ease = New-Object System.Windows.Media.Animation.CubicEase
    $ease.EasingMode = [System.Windows.Media.Animation.EasingMode]::EaseOut
    $anim.EasingFunction = $ease
    $Element.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $anim)
}

function Start-StaggerEntrance($Element, [int]$DelayMs) {
    $tf = New-Object System.Windows.Media.TranslateTransform(0, 22)
    $Element.RenderTransform = $tf
    $Element.Opacity = 0
    Start-FadeAnim $Element 0.0 1.0 340 $DelayMs
    $slide = New-Object System.Windows.Media.Animation.DoubleAnimation(22.0, 0.0, [TimeSpan]::FromMilliseconds(360))
    $slide.BeginTime = [TimeSpan]::FromMilliseconds($DelayMs)
    $ease = New-Object System.Windows.Media.Animation.QuarticEase
    $ease.EasingMode = [System.Windows.Media.Animation.EasingMode]::EaseOut
    $slide.EasingFunction = $ease
    $tf.BeginAnimation([System.Windows.Media.TranslateTransform]::YProperty, $slide)
}

function Start-HeroPulse($Button) {
    $Button.ApplyTemplate() | Out-Null
    $glow = $Button.Template.FindName("glow", $Button)
    if ($glow) {
        $pulse = New-Object System.Windows.Media.Animation.DoubleAnimation(0.42, 0.90, [TimeSpan]::FromMilliseconds(1700))
        $pulse.AutoReverse = $true
        $pulse.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
        $glow.BeginAnimation([System.Windows.Media.Effects.DropShadowEffect]::OpacityProperty, $pulse)
    }
    $shimmerX = $Button.Template.FindName("shimmerX", $Button)
    if ($shimmerX) {
        $sweep = New-Object System.Windows.Media.Animation.DoubleAnimationUsingKeyFrames
        $sweep.Duration = [System.Windows.Duration]::new([TimeSpan]::FromMilliseconds(3600))
        $sweep.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
        $k1 = New-Object System.Windows.Media.Animation.LinearDoubleKeyFrame(-140.0, [System.Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::FromMilliseconds(0)))
        $k2 = New-Object System.Windows.Media.Animation.EasingDoubleKeyFrame(720.0, [System.Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::FromMilliseconds(1100)))
        $k3 = New-Object System.Windows.Media.Animation.DiscreteDoubleKeyFrame(-140.0, [System.Windows.Media.Animation.KeyTime]::FromTimeSpan([TimeSpan]::FromMilliseconds(3600)))
        $sweep.KeyFrames.Add($k1) | Out-Null
        $sweep.KeyFrames.Add($k2) | Out-Null
        $sweep.KeyFrames.Add($k3) | Out-Null
        $shimmerX.BeginAnimation([System.Windows.Media.TranslateTransform]::XProperty, $sweep)
    }
}

function Start-AmbientBreathing {
    $orb1 = Get-Ctrl "AuraOrb1"
    $orb2 = Get-Ctrl "AuraOrb2"
    if ($orb1) {
        $a1 = New-Object System.Windows.Media.Animation.DoubleAnimation(0.38, 0.82, [TimeSpan]::FromMilliseconds(5200))
        $a1.AutoReverse = $true
        $a1.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
        $orb1.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $a1)
    }
    if ($orb2) {
        $a2 = New-Object System.Windows.Media.Animation.DoubleAnimation(0.30, 0.68, [TimeSpan]::FromMilliseconds(6800))
        $a2.AutoReverse = $true
        $a2.RepeatBehavior = [System.Windows.Media.Animation.RepeatBehavior]::Forever
        $orb2.BeginAnimation([System.Windows.UIElement]::OpacityProperty, $a2)
    }
}

# ------------------------------------------------------------------ Advanced Catalog Builder
$script:AdvControls = @{}
function Build-AdvancedList([string]$Filter = "") {
    $panel = Get-Ctrl "AdvListPanel"
    $panel.Children.Clear()
    $script:AdvControls.Clear()
    $q = $Filter.Trim().ToLower()
    foreach ($item in $script:AdvancedCatalog) {
        if ($q -and ($item.Key.ToLower() -notlike "*$q*") -and ($item.Desc.ToLower() -notlike "*$q*")) { continue }
        $curVal = if ($script:Extra.Contains($item.Key)) { [string]$script:Extra[$item.Key] } else { [string]$item.Default }

        $row = New-Object System.Windows.Controls.Border
        $row.Background = (New-Object System.Windows.Media.BrushConverter).ConvertFromString("#441C2333")
        $row.CornerRadius = New-Object System.Windows.CornerRadius(8)
        $row.Padding = New-Object System.Windows.Thickness(12, 8, 12, 8)
        $row.Margin = New-Object System.Windows.Thickness(0, 0, 0, 6)

        $grid = New-Object System.Windows.Controls.Grid
        $c1 = New-Object System.Windows.Controls.ColumnDefinition; $c1.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star)
        $c2 = New-Object System.Windows.Controls.ColumnDefinition; $c2.Width = New-Object System.Windows.GridLength(130)
        $grid.ColumnDefinitions.Add($c1); $grid.ColumnDefinitions.Add($c2)

        $sp = New-Object System.Windows.Controls.StackPanel
        $tk = New-Object System.Windows.Controls.TextBlock
        $tk.Text = $item.Key; $tk.Foreground = [System.Windows.Media.Brushes]::White; $tk.FontWeight = "SemiBold"; $tk.FontSize = 12.5
        $td = New-Object System.Windows.Controls.TextBlock
        $td.Text = $item.Desc; $td.Foreground = (New-Object System.Windows.Media.BrushConverter).ConvertFromString("#94A3B8"); $td.FontSize = 11
        $sp.Children.Add($tk) | Out-Null; $sp.Children.Add($td) | Out-Null
        [System.Windows.Controls.Grid]::SetColumn($sp, 0)
        $grid.Children.Add($sp) | Out-Null

        if ($item.Type -eq "bool") {
            $cb = New-Object System.Windows.Controls.CheckBox
            $cb.IsChecked = ($curVal -eq "1")
            $cb.Content = if ($curVal -eq "1") { "ON (1)" } else { "OFF (0)" }
            $cb.HorizontalAlignment = "Right"
            $cb.Add_Checked({ $this.Content = "ON (1)" })
            $cb.Add_Unchecked({ $this.Content = "OFF (0)" })
            [System.Windows.Controls.Grid]::SetColumn($cb, 1)
            $grid.Children.Add($cb) | Out-Null
            $script:AdvControls[$item.Key] = $cb
        } else {
            $tb = New-Object System.Windows.Controls.TextBox
            $tb.Text = $curVal; $tb.Height = 28; $tb.VerticalContentAlignment = "Center"
            [System.Windows.Controls.Grid]::SetColumn($tb, 1)
            $grid.Children.Add($tb) | Out-Null
            $script:AdvControls[$item.Key] = $tb
        }
        $row.Child = $grid
        $panel.Children.Add($row) | Out-Null
    }
}

# ------------------------------------------------------------------ UI Refresh & Localization
function Set-DotColor($Dot, [string]$Status) {
    $hex = switch ($Status) { "green" { "#22C55E" } "yellow" { "#F59E0B" } default { "#EF4444" } }
    $Dot.Fill = (New-Object System.Windows.Media.BrushConverter).ConvertFromString($hex)
}

function Refresh-ProfileHighlights {
    $accentBrush = $window.Resources["AccentBrush"]
    $accentBg    = $window.Resources["AccentBgBrush"]
    $defaultBd   = (New-Object System.Windows.Media.BrushConverter).ConvertFromString("#24FFFFFF")
    $defaultBg   = (New-Object System.Windows.Media.BrushConverter).ConvertFromString("#B8161B26")
    foreach ($pair in @(@("safe8gb","BtnProfSafe"), @("balanced","BtnProfBal"), @("performance","BtnProfPerf"))) {
        $btn = Get-Ctrl $pair[1]
        if ($script:ActiveProfile -eq $pair[0]) {
            $btn.BorderBrush = $accentBrush; $btn.Background = $accentBg
        } else {
            $btn.BorderBrush = $defaultBd; $btn.Background = $defaultBg
        }
    }
}

function Refresh-LastRunCard {
    $sum = Get-LastRunSummary $script:LogsDir
    if (-not $sum) {
        (Get-Ctrl "TxtLastRunNone").Visibility = "Visible"
        (Get-Ctrl "GridLastRunStats").Visibility = "Collapsed"
        (Get-Ctrl "TxtLastRunFile").Text = ""
    } else {
        (Get-Ctrl "TxtLastRunNone").Visibility = "Collapsed"
        (Get-Ctrl "GridLastRunStats").Visibility = "Visible"
        (Get-Ctrl "TxtLastRunFile").Text = $sum.File
        (Get-Ctrl "ValStatDur").Text = "$($sum.DurMin) m"
        (Get-Ctrl "ValStatFps").Text = "$($sum.AvgFps)"
        (Get-Ctrl "ValStatP50").Text = "$($sum.P50Ms) ms"
        $rc = Get-Ctrl "ValStatReclaim"
        $rc.Text = "$($sum.Reclaims)"
        $rc.Foreground = (New-Object System.Windows.Media.BrushConverter).ConvertFromString($(if ($sum.Reclaims -eq 0) { "#22C55E" } else { "#F59E0B" }))
    }
}

function Refresh-UiText {
    (Get-Ctrl "TxtSubtitle").Text        = T "Subtitle"
    (Get-Ctrl "NavHome").Content         = T "NavHome"
    (Get-Ctrl "NavDisplay").Content      = T "NavDisplay"
    (Get-Ctrl "NavTools").Content        = T "NavTools"
    (Get-Ctrl "NavAdvanced").Content     = T "NavAdvanced"
    (Get-Ctrl "LblHealthGpu").Text       = T "HealthGpu"
    (Get-Ctrl "LblHealthRam").Text       = T "HealthRam"
    (Get-Ctrl "LblHealthDisk").Text      = T "HealthDisk"
    (Get-Ctrl "LblHealthVc").Text        = T "HealthVc"
    (Get-Ctrl "LblSetupTitle").Text      = T "SetupCardTitle"
    (Get-Ctrl "BtnChangeInstallDir").Content = T "BtnChangeDir"
    (Get-Ctrl "BtnCreateShortcut").Content   = T "BtnShortcut"
    (Get-Ctrl "LblGameDirTitle").Text    = T "GameDirTitle"
    (Get-Ctrl "BtnBrowseGame").Content   = T "BtnBrowse"
    (Get-Ctrl "LblProfilesTitle").Text   = T "ProfilesTitle"
    (Get-Ctrl "LblProfSafeTitle").Text   = T "ProfSafeTitle"
    (Get-Ctrl "LblProfSafeDesc").Text    = T "ProfSafeDesc"
    (Get-Ctrl "LblProfBalTitle").Text    = T "ProfBalTitle"
    (Get-Ctrl "LblProfBalDesc").Text     = T "ProfBalDesc"
    (Get-Ctrl "LblProfPerfTitle").Text   = T "ProfPerfTitle"
    (Get-Ctrl "LblProfPerfDesc").Text    = T "ProfPerfDesc"
    (Get-Ctrl "BtnPlay").Content         = T "BtnPlay"
    (Get-Ctrl "BtnWarm").Content         = T "BtnWarm"
    (Get-Ctrl "LblDisplayTitle").Text    = T "DisplayTitle"
    (Get-Ctrl "LblControlsTitle").Text   = T "ControlsTitle"
    (Get-Ctrl "LblRes").Text             = T "LblRes"
    (Get-Ctrl "LblUpscaler").Text        = T "LblUpscaler"
    (Get-Ctrl "LblUpQual").Text          = T "LblUpQual"
    (Get-Ctrl "LblFrameGen").Text        = T "LblFrameGen"
    (Get-Ctrl "LblWindow").Text          = T "LblWindow"
    (Get-Ctrl "LblNightLight").Text      = T "LblNightLight"
    (Get-Ctrl "CmbNightNat").Content     = T "NightNatural"
    (Get-Ctrl "CmbNightBri").Content     = T "NightBright"
    (Get-Ctrl "LblVrs").Text             = T "LblVrs"
    (Get-Ctrl "CmbVrsOff").Content       = T "VrsOff"
    (Get-Ctrl "CmbVrsBal").Content       = T "VrsBalanced"
    (Get-Ctrl "CmbVrsAgg").Content       = T "VrsAggressive"
    (Get-Ctrl "ChkMouse").Content        = T "LblMouse"
    (Get-Ctrl "ChkSkipIntro").Content    = T "LblSkipIntro"
    (Get-Ctrl "ChkOverlay").Content      = T "LblOverlay"
    (Get-Ctrl "ChkPadPrio").Content      = T "LblPadPrio"
    (Get-Ctrl "ChkEvenPacing").Content   = T "LblEvenPacing"
    (Get-Ctrl "LblDeadzone").Text        = T "LblDeadzone"
    (Get-Ctrl "BtnSaveDisplay").Content  = T "BtnSaveSettings"
    (Get-Ctrl "LblLastRunTitle").Text    = T "LastRunTitle"
    (Get-Ctrl "TxtLastRunNone").Text     = T "LastRunNone"
    (Get-Ctrl "LblStatDur").Text         = T "StatDuration"
    (Get-Ctrl "LblStatFps").Text         = T "StatAvgFps"
    (Get-Ctrl "LblStatP50").Text         = T "StatP50"
    (Get-Ctrl "LblStatReclaim").Text     = T "StatReclaims"
    (Get-Ctrl "LblToolsTitle").Text      = T "ToolsTitle"
    (Get-Ctrl "BtnToolOpenLogs").Content = T "ToolOpenLogs"
    (Get-Ctrl "BtnToolClearCache").Content = T "ToolClearCache"
    (Get-Ctrl "BtnToolZipLogs").Content  = T "ToolZipLogs"
    (Get-Ctrl "BtnToolRestoreIni").Content = T "ToolRestoreIni"
    (Get-Ctrl "BtnToolPagefile").Content = T "ToolPagefile"
    (Get-Ctrl "BtnToolVc").Content       = T "ToolVcDownload"
    (Get-Ctrl "BtnToolDefAdd").Content   = T "ToolDefAdd"
    (Get-Ctrl "BtnToolDefRemove").Content = T "ToolDefRemove"
    (Get-Ctrl "LblAdvTitle").Text        = T "AdvTitle"
    (Get-Ctrl "BtnAdvApply").Content     = T "AdvApply"
    (Get-Ctrl "BtnBannerUpdate").Content = T "BtnUpdateNow"

    # Hardware Health Badges
    $hw = $script:Hw
    Set-DotColor (Get-Ctrl "DotGpu") $hw.GpuStatus
    if ($hw.Vendor -eq "amd" -and $hw.GpuStatus -eq "green") {
        (Get-Ctrl "TxtHealthGpu").Text = [string]::Format((T "GpuOkAmd"), $hw.RdnaGen)
    } elseif ($hw.Vendor -eq "nvidia" -and $hw.GpuStatus -eq "yellow") {
        (Get-Ctrl "TxtHealthGpu").Text = T "GpuBetaNv"
    } else {
        (Get-Ctrl "TxtHealthGpu").Text = T "GpuUnsupported"
    }
    Set-DotColor (Get-Ctrl "DotRam") $hw.RamStatus
    (Get-Ctrl "TxtHealthRam").Text = if ($hw.RamStatus -eq "green") {
        [string]::Format((T "RamOk"), $hw.RamGB, $hw.PagefileGB)
    } else {
        [string]::Format((T "RamWarn"), $hw.RamGB)
    }
    Set-DotColor (Get-Ctrl "DotDisk") $(if ($hw.IsHdd) { "yellow" } else { "green" })
    (Get-Ctrl "TxtHealthDisk").Text = if ($hw.IsHdd) { [string]::Format((T "DiskHdd"), $hw.Drive) } else { [string]::Format((T "DiskSsd"), $hw.Drive) }
    Set-DotColor (Get-Ctrl "DotVc") $(if ($hw.VcInstalled) { "green" } else { "red" })
    (Get-Ctrl "TxtHealthVc").Text = if ($hw.VcInstalled) { T "VcOk" } else { T "VcMissing" }

    (Get-Ctrl "TxtSidebarGpu").Text  = $hw.GpuName
    (Get-Ctrl "TxtSidebarSpec").Text = "$($hw.VramGB) GB VRAM  •  $($hw.RamGB) GB RAM"

    $installed = Test-Path (Join-Path $script:InstallDir "victory.exe")
    if ($installed) {
        (Get-Ctrl "TxtSetupStatus").Text = [string]::Format((T "SetupInstalled"), $script:InstallDir, $script:LauncherVersion)
        (Get-Ctrl "BtnInstallOrUpdate").Content = T "BtnUpdateNow"
    } else {
        (Get-Ctrl "TxtSetupStatus").Text = T "SetupMissing"
        (Get-Ctrl "BtnInstallOrUpdate").Content = T "BtnInstallNow"
    }

    $gd = (Get-Ctrl "TxtGameDir").Text
    if (Verify-GameDirectory $gd) {
        (Get-Ctrl "TxtGameDirHint").Text = T "GameDirValid"
        (Get-Ctrl "TxtGameDirHint").Foreground = (New-Object System.Windows.Media.BrushConverter).ConvertFromString("#22C55E")
    } else {
        (Get-Ctrl "TxtGameDirHint").Text = T "GameDirInvalid"
        (Get-Ctrl "TxtGameDirHint").Foreground = (New-Object System.Windows.Media.BrushConverter).ConvertFromString("#F59E0B")
    }
}

function Load-ControlsFromIni {
    $gd = if ($script:Ini.Contains("GameDir")) { $script:Ini["GameDir"] } else { "" }
    (Get-Ctrl "TxtGameDir").Text = $gd

    function Select-Combo($Cmb, [string]$Val) {
        for ($i = 0; $i -lt $Cmb.Items.Count; $i++) {
            if ([string]$Cmb.Items[$i].Content -ieq $Val) { $Cmb.SelectedIndex = $i; return }
        }
        $Cmb.SelectedIndex = 0
    }
    Select-Combo (Get-Ctrl "CmbRes")      $(if ($script:Ini.Contains("Resolution")) { $script:Ini["Resolution"] } else { "Auto" })
    Select-Combo (Get-Ctrl "CmbUpscaler") $(if ($script:Ini.Contains("Upscaler")) { $script:Ini["Upscaler"] } else { "Auto" })
    Select-Combo (Get-Ctrl "CmbUpQual")   $(if ($script:Ini.Contains("UpscaleQuality")) { $script:Ini["UpscaleQuality"] } else { "Performance" })
    Select-Combo (Get-Ctrl "CmbFrameGen") $(if ($script:Ini.Contains("FrameGen")) { $script:Ini["FrameGen"] } else { "Auto" })
    Select-Combo (Get-Ctrl "CmbWindow")   $(if ($script:Ini.Contains("Window")) { $script:Ini["Window"] } else { "Borderless" })

    $amb = if ($script:Extra.Contains("VICTORY_AMBIENT")) { [double]$script:Extra["VICTORY_AMBIENT"] } else { 0.55 }
    (Get-Ctrl "CmbNightLight").SelectedIndex = if ($amb -gt 0.7) { 1 } else { 0 }

    $vrsVal = if ($script:Extra.Contains("VICTORY_VRS")) { [int]$script:Extra["VICTORY_VRS"] } else { 0 }
    (Get-Ctrl "CmbVrs").SelectedIndex = [math]::Max(0, [math]::Min(2, $vrsVal))

    (Get-Ctrl "ChkMouse").IsChecked     = (-not $script:Ini.Contains("Mouse") -or $script:Ini["Mouse"] -ieq "On")
    (Get-Ctrl "ChkSkipIntro").IsChecked = (-not $script:Ini.Contains("SkipIntro") -or $script:Ini["SkipIntro"] -ieq "On")
    (Get-Ctrl "ChkOverlay").IsChecked   = (-not $script:Ini.Contains("Overlay") -or $script:Ini["Overlay"] -ieq "On")
    (Get-Ctrl "ChkPadPrio").IsChecked   = ($script:Extra.Contains("VICTORY_PAD_PRIORITY") -and $script:Extra["VICTORY_PAD_PRIORITY"] -eq "1")
    (Get-Ctrl "ChkEvenPacing").IsChecked = ($script:Extra.Contains("VICTORY_EVEN_PACING") -and $script:Extra["VICTORY_EVEN_PACING"] -eq "1")

    $dz = if ($script:Extra.Contains("VICTORY_LT_DEADZONE")) { [double]$script:Extra["VICTORY_LT_DEADZONE"] } else { 115 }
    (Get-Ctrl "SldDeadzone").Value = $dz
    (Get-Ctrl "TxtDeadzoneVal").Text = "$([int]$dz)"
}

function Switch-Tab([string]$TabName) {
    $script:ActiveTab = $TabName
    $panels = @{ Home="PanelHome"; Display="PanelDisplay"; Tools="PanelTools"; Advanced="PanelAdvanced" }
    $navs   = @{ Home="NavHome";   Display="NavDisplay";   Tools="NavTools";   Advanced="NavAdvanced" }
    $accentBg = $window.Resources["AccentBgBrush"]
    $accentFg = $window.Resources["AccentLightBrush"]
    $mutedFg  = $window.Resources["TextMuted"]

    foreach ($k in $panels.Keys) {
        $p = Get-Ctrl $panels[$k]
        $b = Get-Ctrl $navs[$k]
        if ($k -eq $TabName) {
            $p.Visibility = "Visible"
            $b.Background = $accentBg; $b.Foreground = $accentFg; $b.Tag = "Active"
        } else {
            $p.Visibility = "Collapsed"
            $b.Background = [System.Windows.Media.Brushes]::Transparent; $b.Foreground = $mutedFg; $b.Tag = ""
        }
    }
    $hostGrid = Get-Ctrl "TabHost"
    $slideTf  = Get-Ctrl "TabSlide"
    Start-FadeAnim $hostGrid 0.0 1.0 210
    $sa = New-Object System.Windows.Media.Animation.DoubleAnimation(18.0, 0.0, [TimeSpan]::FromMilliseconds(220))
    $ease = New-Object System.Windows.Media.Animation.QuarticEase
    $ease.EasingMode = [System.Windows.Media.Animation.EasingMode]::EaseOut
    $sa.EasingFunction = $ease
    $slideTf.BeginAnimation([System.Windows.Media.TranslateTransform]::XProperty, $sa)

    if ($TabName -eq "Tools") { Refresh-LastRunCard }
    if ($TabName -eq "Advanced") { Build-AdvancedList (Get-Ctrl "TxtAdvSearch").Text }
}

# ------------------------------------------------------------------ Async One-Click Installer / Updater
function Start-OneClickInstallOrUpdate {
    if ($script:IsDownloading) { return }
    $script:IsDownloading = $true
    (Get-Ctrl "BtnInstallOrUpdate").IsEnabled = $false
    (Get-Ctrl "BtnBannerUpdate").IsEnabled = $false
    (Get-Ctrl "ProgressArea").Visibility = "Visible"
    (Get-Ctrl "InstallProgress").Value = 0
    (Get-Ctrl "TxtProgressInfo").Text = T "StatusChecking"
    (Get-Ctrl "TxtFooterStatus").Text = T "StatusChecking"

    $rel = Resolve-GitHubReleases $script:Hw
    if (-not $rel.CoreAsset) {
        (Get-Ctrl "TxtFooterStatus").Text = "GitHub release lookup failed."
        (Get-Ctrl "ProgressArea").Visibility = "Collapsed"
        (Get-Ctrl "BtnInstallOrUpdate").IsEnabled = $true
        (Get-Ctrl "BtnBannerUpdate").IsEnabled = $true
        $script:IsDownloading = $false
        return
    }

    $queue = [System.Collections.Queue]::new()
    $queue.Enqueue($rel.CoreAsset)
    if ($rel.Fsr3Asset -and -not (Test-Path (Join-Path $script:InstallDir "amd_fidelityfx_upscaler_dx12.dll"))) {
        $queue.Enqueue($rel.Fsr3Asset)
    }
    if ($script:Hw.SupportsFsr4 -and $rel.Fsr4Asset -and -not (Test-Path (Join-Path $script:InstallDir "amd_fidelityfx_upscaler_dx12_fsr4.dll"))) {
        $queue.Enqueue($rel.Fsr4Asset)
    }

    if (-not (Test-Path $script:InstallDir)) { New-Item -ItemType Directory -Path $script:InstallDir -Force | Out-Null }
    $tempDir = Join-Path $env:TEMP "nextena-dl-$(Get-Date -Format 'yyyyMMddHHmmss')"
    New-Item -ItemType Directory -Path $tempDir -Force | Out-Null

    # Preserve existing victory.ini across update
    $savedIni = $null
    if (Test-Path $script:IniPath) {
        $savedIni = [System.IO.File]::ReadAllText($script:IniPath)
        Copy-Item -Path $script:IniPath -Destination "$($script:IniPath).bak-$(Get-Date -Format 'yyyyMMdd-HHmmss')" -Force
    }

    $script:DlQueue = $queue
    $script:DlTemp  = $tempDir
    $script:DlSavedIni = $savedIni
    $script:DlTag   = $rel.TagName
    $script:DlSw    = [System.Diagnostics.Stopwatch]::new()

    $nextDownload = {
        if ($script:DlQueue.Count -eq 0) {
            if ($script:DlSavedIni) {
                [System.IO.File]::WriteAllText($script:IniPath, $script:DlSavedIni, (New-Object System.Text.UTF8Encoding($false)))
            }
            Remove-Item -Path $script:DlTemp -Recurse -Force -ErrorAction SilentlyContinue
            (Get-Ctrl "InstallProgress").Value = 100
            $doneMsg = [string]::Format((T "StatusDoneInstall"), $script:DlTag)
            (Get-Ctrl "TxtProgressInfo").Text = $doneMsg
            (Get-Ctrl "TxtFooterStatus").Text = $doneMsg
            (Get-Ctrl "UpdateBanner").Visibility = "Collapsed"
            (Get-Ctrl "BtnInstallOrUpdate").IsEnabled = $true
            (Get-Ctrl "BtnBannerUpdate").IsEnabled = $true
            $script:IsDownloading = $false
            Refresh-UiText
            return
        }
        $asset = $script:DlQueue.Dequeue()
        $destZip = Join-Path $script:DlTemp $asset.name
        $script:DlSw.Restart()
        $wc = New-Object System.Net.WebClient
        $wc.Headers.Add("User-Agent", "Nextena-Launcher-v2")
        $wc.Add_DownloadProgressChanged({
            param($s, $e)
            $elapsed = [math]::Max(0.1, $script:DlSw.Elapsed.TotalSeconds)
            $mbRec = $e.BytesReceived / 1MB
            $mbTot = [math]::Max(0.1, $e.TotalBytesToReceive / 1MB)
            $speed = $mbRec / $elapsed
            $pct   = $e.ProgressPercentage
            $window.Dispatcher.Invoke([Action]{
                (Get-Ctrl "InstallProgress").Value = $pct
                (Get-Ctrl "TxtProgressInfo").Text = [string]::Format((T "StatusDownloading"), $asset.name, $mbRec, $mbTot, $speed)
            })
        })
        $wc.Add_DownloadFileCompleted({
            param($s, $e)
            $window.Dispatcher.Invoke([Action]{
                if (-not $e.Error -and (Test-Path $destZip)) {
                    (Get-Ctrl "TxtProgressInfo").Text = [string]::Format((T "StatusExtracting"), $asset.name)
                    try {
                        $zip = [System.IO.Compression.ZipFile]::OpenRead($destZip)
                        foreach ($entry in $zip.Entries) {
                            if ([string]::IsNullOrEmpty($entry.Name)) { continue }
                            if ($entry.FullName -match '^(data|logs)[\\/]') { continue }
                            if ($entry.Name -ieq "victory.ini" -and $script:DlSavedIni) { continue }
                            $outPath = Join-Path $script:InstallDir $entry.FullName
                            $outDir = Split-Path -Parent $outPath
                            if (-not (Test-Path $outDir)) { New-Item -ItemType Directory -Path $outDir -Force | Out-Null }
                            [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $outPath, $true)
                        }
                        $zip.Dispose()
                    } catch {}
                }
                & $nextDownload
            })
        })
        $wc.DownloadFileAsync([Uri]$asset.browser_download_url, $destZip)
    }
    & $nextDownload
}

# ------------------------------------------------------------------ Launch Game / Pre-Warm
function Launch-Nextena([switch]$WarmOnly) {
    $exe = Join-Path $script:InstallDir "victory.exe"
    $gameDir = (Get-Ctrl "TxtGameDir").Text.Trim()
    if (-not (Test-Path $exe)) {
        [System.Windows.MessageBox]::Show("victory.exe not found in $($script:InstallDir). Click Install first.", "Nextena") | Out-Null
        return
    }
    if (-not $WarmOnly -and -not (Verify-GameDirectory $gameDir)) {
        [System.Windows.MessageBox]::Show((T "GameDirInvalid"), "Nextena") | Out-Null
        return
    }
    $script:Ini["GameDir"] = $gameDir
    Save-IniMap $script:IniPath $script:Ini $script:Extra

    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $exe
    $psi.WorkingDirectory = $script:InstallDir
    $psi.UseShellExecute = $false
    foreach ($k in $script:BaseEnv.Keys) { $psi.EnvironmentVariables[$k] = $script:BaseEnv[$k] }
    foreach ($k in $script:Extra.Keys)   { $psi.EnvironmentVariables[$k] = $script:Extra[$k] }

    if ($WarmOnly) {
        $psi.Arguments = "warm --used --jobs 6"
    } else {
        $gameExe = Find-GameExecutable $gameDir
        $psi.Arguments = "`"$gameExe`""
    }
    [System.Diagnostics.Process]::Start($psi) | Out-Null
    (Get-Ctrl "TxtFooterStatus").Text = if ($WarmOnly) { "Shader pre-warm started..." } else { "Launching Nextena..." }
}

# ------------------------------------------------------------------ Wire Events
(Get-Ctrl "TitleBar").Add_MouseLeftButtonDown({ $window.DragMove() })
(Get-Ctrl "BtnMin").Add_Click({ $window.WindowState = "Minimized" })
(Get-Ctrl "BtnClose").Add_Click({ $window.Close() })
(Get-Ctrl "BtnLang").Add_Click({
    $script:Lang = if ($script:Lang -eq "tr") { "en" } else { "tr" }
    Refresh-UiText
})

(Get-Ctrl "NavHome").Add_Click({ Switch-Tab "Home" })
(Get-Ctrl "NavDisplay").Add_Click({ Switch-Tab "Display" })
(Get-Ctrl "NavTools").Add_Click({ Switch-Tab "Tools" })
(Get-Ctrl "NavAdvanced").Add_Click({ Switch-Tab "Advanced" })

(Get-Ctrl "BtnProfSafe").Add_Click({
    $script:ActiveProfile = "safe8gb"
    Apply-ProfileToMaps "safe8gb" $script:Ini $script:Extra $script:Hw
    Save-IniMap $script:IniPath $script:Ini $script:Extra
    Load-ControlsFromIni; Refresh-ProfileHighlights
    (Get-Ctrl "TxtFooterStatus").Text = T "SavedToast"
})
(Get-Ctrl "BtnProfBal").Add_Click({
    $script:ActiveProfile = "balanced"
    Apply-ProfileToMaps "balanced" $script:Ini $script:Extra $script:Hw
    Save-IniMap $script:IniPath $script:Ini $script:Extra
    Load-ControlsFromIni; Refresh-ProfileHighlights
    (Get-Ctrl "TxtFooterStatus").Text = T "SavedToast"
})
(Get-Ctrl "BtnProfPerf").Add_Click({
    $script:ActiveProfile = "performance"
    Apply-ProfileToMaps "performance" $script:Ini $script:Extra $script:Hw
    Save-IniMap $script:IniPath $script:Ini $script:Extra
    Load-ControlsFromIni; Refresh-ProfileHighlights
    (Get-Ctrl "TxtFooterStatus").Text = T "SavedToast"
})

(Get-Ctrl "BtnBrowseGame").Add_Click({
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.SelectedPath = (Get-Ctrl "TxtGameDir").Text
    if ($dlg.ShowDialog() -eq "OK") {
        (Get-Ctrl "TxtGameDir").Text = $dlg.SelectedPath
        $script:Ini["GameDir"] = $dlg.SelectedPath
        $script:Hw = Get-HardwareHealth $dlg.SelectedPath
        Save-IniMap $script:IniPath $script:Ini $script:Extra
        Refresh-UiText
    }
})

(Get-Ctrl "BtnChangeInstallDir").Add_Click({
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.SelectedPath = $script:InstallDir
    if ($dlg.ShowDialog() -eq "OK") {
        $script:InstallDir = $dlg.SelectedPath.TrimEnd('\')
        $script:IniPath = Join-Path $script:InstallDir "victory.ini"
        $script:LogsDir = Join-Path $script:InstallDir "logs"
        Refresh-UiText
    }
})

(Get-Ctrl "BtnCreateShortcut").Add_Click({
    $desktop = [Environment]::GetFolderPath("Desktop")
    $lnkPath = Join-Path $desktop "Nextena.lnk"
    $batPath = Join-Path $script:InstallDir "Nextena_Setup.bat"
    if (-not (Test-Path $batPath)) { $batPath = Join-Path $script:AppDir "Nextena_Setup.bat" }
    $wsh = New-Object -ComObject WScript.Shell
    $sc = $wsh.CreateShortcut($lnkPath)
    $sc.TargetPath = $batPath
    $sc.WorkingDirectory = Split-Path -Parent $batPath
    $sc.WindowStyle = 7
    $sc.Description = "Nextena Launcher"
    $sc.Save()
    (Get-Ctrl "TxtFooterStatus").Text = [string]::Format((T "ShortcutCreated"), $lnkPath)
})

(Get-Ctrl "BtnInstallOrUpdate").Add_Click({ Start-OneClickInstallOrUpdate })
(Get-Ctrl "BtnBannerUpdate").Add_Click({ Start-OneClickInstallOrUpdate })
(Get-Ctrl "BtnPlay").Add_Click({ Launch-Nextena })
(Get-Ctrl "BtnWarm").Add_Click({ Launch-Nextena -WarmOnly })

(Get-Ctrl "SldDeadzone").Add_ValueChanged({
    (Get-Ctrl "TxtDeadzoneVal").Text = "$([int]$this.Value)"
})

(Get-Ctrl "BtnSaveDisplay").Add_Click({
    $script:Ini["Resolution"]     = [string](Get-Ctrl "CmbRes").SelectedItem.Content
    $script:Ini["Upscaler"]       = [string](Get-Ctrl "CmbUpscaler").SelectedItem.Content
    $script:Ini["UpscaleQuality"] = [string](Get-Ctrl "CmbUpQual").SelectedItem.Content
    $script:Ini["FrameGen"]       = [string](Get-Ctrl "CmbFrameGen").SelectedItem.Content
    $script:Ini["Window"]         = [string](Get-Ctrl "CmbWindow").SelectedItem.Content
    $script:Ini["Mouse"]          = if ((Get-Ctrl "ChkMouse").IsChecked) { "On" } else { "Off" }
    $script:Ini["SkipIntro"]      = if ((Get-Ctrl "ChkSkipIntro").IsChecked) { "On" } else { "Off" }
    $script:Ini["Overlay"]        = if ((Get-Ctrl "ChkOverlay").IsChecked) { "On" } else { "Off" }
    $script:Extra["VICTORY_PAD_PRIORITY"] = if ((Get-Ctrl "ChkPadPrio").IsChecked) { "1" } else { "0" }
    $script:Extra["VICTORY_EVEN_PACING"]  = if ((Get-Ctrl "ChkEvenPacing").IsChecked) { "1" } else { "0" }
    $script:Extra["VICTORY_LT_DEADZONE"]  = "$([int](Get-Ctrl 'SldDeadzone').Value)"
    if ((Get-Ctrl "CmbNightLight").SelectedIndex -eq 0) {
        $script:Extra["VICTORY_AMBIENT"] = "0.65"; $script:Extra["VICTORY_AMBIENT_AIR"] = "0.75"
        $script:Extra["VICTORY_AMBIENT_FLOOR"] = "0.22"; $script:Extra["VICTORY_AMBIENT_SETTLE"] = "400,0"
    } else {
        $script:Extra["VICTORY_AMBIENT"] = "0.85"; $script:Extra["VICTORY_AMBIENT_AIR"] = "1.5"
        $script:Extra["VICTORY_AMBIENT_FLOOR"] = "0.32"; $script:Extra["VICTORY_AMBIENT_SETTLE"] = "250,3"
    }
    $script:Extra["VICTORY_VRS"] = "$([math]::Max(0, (Get-Ctrl 'CmbVrs').SelectedIndex))"
    Save-IniMap $script:IniPath $script:Ini $script:Extra
    (Get-Ctrl "TxtFooterStatus").Text = T "SavedToast"
})

(Get-Ctrl "BtnToolOpenLogs").Add_Click({
    if (-not (Test-Path $script:LogsDir)) { New-Item -ItemType Directory -Path $script:LogsDir -Force | Out-Null }
    Start-Process explorer.exe $script:LogsDir
})
(Get-Ctrl "BtnToolClearCache").Add_Click({
    $cacheDir = if ($script:Extra.Contains("VICTORY_CACHE_DIR")) { $script:Extra["VICTORY_CACHE_DIR"] } else { Join-Path $script:InstallDir "cache" }
    $count = 0
    if (Test-Path $cacheDir) {
        $files = @(Get-ChildItem -Path $cacheDir -File -Recurse -ErrorAction SilentlyContinue)
        $count = $files.Count
        $files | Remove-Item -Force -ErrorAction SilentlyContinue
    }
    (Get-Ctrl "TxtFooterStatus").Text = [string]::Format((T "CacheCleared"), $count)
})
(Get-Ctrl "BtnToolZipLogs").Add_Click({
    if (-not (Test-Path $script:LogsDir)) { return }
    $zipOut = Join-Path ([Environment]::GetFolderPath("Desktop")) "Nextena-Logs-$(Get-Date -Format 'yyyyMMdd-HHmmss').zip"
    if (Test-Path $zipOut) { Remove-Item $zipOut -Force }
    [System.IO.Compression.ZipFile]::CreateFromDirectory($script:LogsDir, $zipOut)
    (Get-Ctrl "TxtFooterStatus").Text = [string]::Format((T "ZipCreated"), $zipOut)
})
(Get-Ctrl "BtnToolRestoreIni").Add_Click({
    $bak = Get-ChildItem -Path $script:InstallDir -Filter "victory.ini.bak*" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($bak) {
        Copy-Item -Path $bak.FullName -Destination $script:IniPath -Force
        $script:Ini = Read-IniMap $script:IniPath
        $script:Extra = Parse-Extra $(if ($script:Ini.Contains("Extra")) { $script:Ini["Extra"] } else { "" })
        Load-ControlsFromIni; Refresh-UiText
        (Get-Ctrl "TxtFooterStatus").Text = T "IniRestored"
    } else {
        (Get-Ctrl "TxtFooterStatus").Text = T "NoBackupFound"
    }
})
(Get-Ctrl "BtnToolPagefile").Add_Click({
    Start-Process "SystemPropertiesPerformance.exe"
    [System.Windows.MessageBox]::Show((T "PagefileGuide"), "Nextena") | Out-Null
})
(Get-Ctrl "BtnToolVc").Add_Click({
    Start-Process "https://aka.ms/vs/17/release/vc_redist.x64.exe"
})
(Get-Ctrl "BtnToolDefAdd").Add_Click({
    $cacheDir = if ($script:Extra.Contains("VICTORY_CACHE_DIR") -and -not [string]::IsNullOrWhiteSpace($script:Extra["VICTORY_CACHE_DIR"])) { $script:Extra["VICTORY_CACHE_DIR"] } else { Join-Path $script:InstallDir "cache" }
    if (-not (Test-Path $cacheDir)) { New-Item -ItemType Directory -Path $cacheDir -Force | Out-Null }
    $esc = $cacheDir.Replace("'", "''")
    try {
        Start-Process powershell.exe -Verb RunAs -Wait -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -Command `"Add-MpPreference -ExclusionPath '$esc'`""
        (Get-Ctrl "TxtFooterStatus").Text = [string]::Format((T "DefAddedToast"), $cacheDir)
    } catch {}
})
(Get-Ctrl "BtnToolDefRemove").Add_Click({
    $cacheDir = if ($script:Extra.Contains("VICTORY_CACHE_DIR") -and -not [string]::IsNullOrWhiteSpace($script:Extra["VICTORY_CACHE_DIR"])) { $script:Extra["VICTORY_CACHE_DIR"] } else { Join-Path $script:InstallDir "cache" }
    $esc = $cacheDir.Replace("'", "''")
    try {
        Start-Process powershell.exe -Verb RunAs -Wait -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -Command `"Remove-MpPreference -ExclusionPath '$esc'`""
        (Get-Ctrl "TxtFooterStatus").Text = [string]::Format((T "DefRemovedToast"), $cacheDir)
    } catch {}
})

(Get-Ctrl "TxtAdvSearch").Add_TextChanged({ Build-AdvancedList $this.Text })
(Get-Ctrl "BtnAdvApply").Add_Click({
    foreach ($k in $script:AdvControls.Keys) {
        $c = $script:AdvControls[$k]
        if ($c -is [System.Windows.Controls.CheckBox]) {
            $script:Extra[$k] = if ($c.IsChecked) { "1" } else { "0" }
        } elseif ($c -is [System.Windows.Controls.TextBox]) {
            $script:Extra[$k] = $c.Text.Trim()
        }
    }
    Save-IniMap $script:IniPath $script:Ini $script:Extra
    (Get-Ctrl "TxtFooterStatus").Text = T "SavedToast"
})

# ------------------------------------------------------------------ Window Loaded: Animations + Async Update Check
$window.Add_Loaded({
    Load-ControlsFromIni
    Refresh-UiText
    Refresh-ProfileHighlights
    Switch-Tab "Home"

    # Entrance Staggered Animations + Ambient Breathing Orbs + Shimmer
    Start-FadeAnim (Get-Ctrl "RootBorder") 0.0 1.0 320
    Start-AmbientBreathing
    Start-StaggerEntrance (Get-Ctrl "CardHeroStrip") 40
    Start-StaggerEntrance (Get-Ctrl "CardHealth") 90
    Start-StaggerEntrance (Get-Ctrl "CardSetup") 150
    Start-StaggerEntrance (Get-Ctrl "CardGameDir") 210
    Start-StaggerEntrance (Get-Ctrl "CardProfiles") 270
    Start-HeroPulse (Get-Ctrl "BtnPlay")
    Start-HeroPulse (Get-Ctrl "BtnInstallOrUpdate")

    if ($SelfTest) {
        Apply-ProfileToMaps "safe8gb" $script:Ini $script:Extra $script:Hw
        Save-IniMap $script:IniPath $script:Ini $script:Extra
        $rel = Resolve-GitHubReleases $script:Hw
        [Console]::WriteLine("SELFTEST_OK=1")
        [Console]::WriteLine("GPU=$($script:Hw.GpuName) | Vendor=$($script:Hw.Vendor) | Status=$($script:Hw.GpuStatus) | RDNA=$($script:Hw.RdnaGen)")
        [Console]::WriteLine("RAM=$($script:Hw.RamGB)GB | Pagefile=$($script:Hw.PagefileGB)GB | Disk=$($script:Hw.Drive)($($script:Hw.Media)) | VC=$($script:Hw.VcInstalled)")
        [Console]::WriteLine("INI_PATH=$($script:IniPath) | EXISTS=$(Test-Path $script:IniPath) | PORT_PLACE_RETRY=$($script:Extra['VICTORY_PORT_PLACE_RETRY']) | WAIT_MS=$($script:Extra['VICTORY_PIPELINE_WAIT_MS'])")
        [Console]::WriteLine("GH_TAG=$($rel.TagName) | CORE=$($rel.CoreAsset.name) | FSR3=$($rel.Fsr3Asset.name) | FSR4=$($rel.Fsr4Asset.name)")
        $window.Close()
        return
    }

    # Background non-blocking GitHub update check
    $timer = New-Object System.Windows.Threading.DispatcherTimer
    $timer.Interval = [TimeSpan]::FromMilliseconds(800)
    $timer.Add_Tick({
        $this.Stop()
        try {
            $rel = Resolve-GitHubReleases $script:Hw
            if ($rel.TagName -and ($rel.TagName -ne $script:LauncherVersion)) {
                (Get-Ctrl "TxtUpdateBanner").Text = [string]::Format((T "UpdateBanner"), $rel.TagName)
                (Get-Ctrl "UpdateBanner").Visibility = "Visible"
                Start-FadeAnim (Get-Ctrl "UpdateBanner") 0.0 1.0 260
            } elseif ($rel.TagName) {
                (Get-Ctrl "TxtFooterStatus").Text = [string]::Format((T "StatusUpToDate"), $rel.TagName)
            }
        } catch {}
    })
    $timer.Start()
})

$window.ShowDialog() | Out-Null
