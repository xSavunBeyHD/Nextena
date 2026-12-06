param(
    [switch]$SelfTest,
    [string]$AppDir = $PSScriptRoot
)

$ErrorActionPreference = "Stop"
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

$IniPath   = Join-Path $AppDir "victory.ini"
$ExePath   = Join-Path $AppDir "victory.exe"
$LogsDir   = Join-Path $AppDir "logs"
$TexDir    = Join-Path $AppDir "texstore"
$GameExe   = "game_scarlett_master.exe"

# Exact proven base env vars matching VIctory.ps1 so shader cache key 5a3bc6f3e4c16d23 is ALWAYS preserved.
$BaseEnv = [ordered]@{
    VICTORY_FSR_PC = "1"; VICTORY_AMBIENT = "0.85"; VICTORY_AMBIENT_AIR = "1.5"; VICTORY_AMBIENT_FLOOR = "0.32"; VICTORY_AMBIENT_REFLECT = "1"
    VICTORY_SCALAR_SPLITS = "0"; VICTORY_FRAMEGEN_AHEAD = "1"; VICTORY_FRAMEGEN_HUDLESS = "1"
    VICTORY_COMPUTE_WAIT_MS = "5000"; VICTORY_COMPUTE_LATE_WAIT_MS = "400"
    VICTORY_HELPER_PRIORITY = "1"; VICTORY_SUBMIT_FRAMES = "2"; VICTORY_CARD_STEPS = "2"; VICTORY_PLACED_ORDER = "1"; VICTORY_FETCH_CHECK = "1"
    VICTORY_TEXTURE_NO_WAIT = "1"; VICTORY_TEXTURE_LOOK_MS = "120"; VICTORY_EARLY_TEXTURES_MS = "45"; VICTORY_TEXTURE_STAGE_MS = "500"; VICTORY_RELAY = "2"; VICTORY_WIDE_BACK = "1"; VICTORY_WIDE_SPIN = "100"
    VICTORY_CARD_REHASH_RUNS = "1"; VICTORY_JOIN_COPIES = "1"; VICTORY_JOIN_BARRIERS = "1"; VICTORY_UP_QUEUE = "1"; VICTORY_INDIRECT_WINDOW = "0"
    VICTORY_RELAY_COPY = "1"; VICTORY_INDIRECT_BATCH = "1"; VICTORY_MAP_THREADS = "1"; VICTORY_CARD_AWAKE = "1"; VICTORY_SHOW_AFTER = "1"
    VICTORY_KEEP_SHOWN = "2"; VICTORY_TEXTURE_AWAY_MS = "3500"; VICTORY_THIN = "1"; VICTORY_THIN_THREADS = "4"; VICTORY_LAND_THREADS = "3"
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
    VICTORY_FSR_4K = "0"; VICTORY_FILL_TITLE = "2"
    MIMALLOC_PURGE_DELAY = "0"; MIMALLOC_ARENA_EAGER_COMMIT = "0"
    VICTORY_WINDOWS_BAR_MB = "0"
}

function Read-IniMap([string]$Path) {
    $map = [ordered]@{}
    if (Test-Path $Path) {
        foreach ($line in Get-Content $Path) {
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

function Get-HardwareProfile([string]$GameDir) {
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    $cs  = Get-CimInstance Win32_ComputerSystem | Select-Object -First 1
    $gpus = Get-CimInstance Win32_VideoController | Where-Object { $_.Name -notmatch 'Microsoft Basic|Parsec|Virtual' }
    $gpu = $gpus | Sort-Object AdapterRAM -Descending | Select-Object -First 1
    $ramGB = [math]::Round(($cs.TotalPhysicalMemory / 1GB), 1)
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
    $driveLetter = if ($GameDir -match '^([A-Za-z]):') { $matches[1].ToUpper() } else { "G" }
    $media = "HDD"
    try {
        $part = Get-Partition -DriveLetter $driveLetter -ErrorAction Stop
        $disk = Get-PhysicalDisk | Where-Object { $_.DeviceId -eq "$($part.DiskNumber)" } | Select-Object -First 1
        if ($disk) { $media = "$($disk.MediaType)" }
    } catch {}
    $f310 = $false
    try {
        if (Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -match 'VID_046D&PID_C21D' }) { $f310 = $true }
    } catch {}
    return [pscustomobject]@{
        CpuName = if ($cpu) { $cpu.Name.Trim() } else { "CPU" }
        Threads = if ($cpu) { [int]$cpu.NumberOfLogicalProcessors } else { 8 }
        RamGB   = $ramGB
        GpuName = if ($gpu) { $gpu.Name.Trim() } else { "GPU" }
        VramGB  = $vramGB
        Drive   = "${driveLetter}:"
        Media   = $media
        HasF310 = $f310
    }
}

function Get-TexStoreSizeMB {
    if (-not (Test-Path $TexDir)) { return 0.0 }
    $sum = (Get-ChildItem -Path $TexDir -File -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
    if (-not $sum) { return 0.0 }
    return [math]::Round($sum / 1MB, 1)
}

function Build-RuntimeEnv($ini, $extra, $hw) {
    $envMap = [ordered]@{}
    foreach ($k in $BaseEnv.Keys) { $envMap[$k] = $BaseEnv[$k] }

    # CPU threading
    $t = $hw.Threads
    $envMap["VICTORY_PIPELINE_WORKERS"] = [string]([math]::Max(2, [math]::Min(6, [int]($t / 4))))
    if ($t -ge 16) { $envMap["VICTORY_THIN_THREADS"] = "8"; $envMap["VICTORY_LAND_THREADS"] = "4" }
    elseif ($t -ge 12) { $envMap["VICTORY_THIN_THREADS"] = "6"; $envMap["VICTORY_LAND_THREADS"] = "3" }
    else { $envMap["VICTORY_THIN_THREADS"] = "4"; $envMap["VICTORY_LAND_THREADS"] = "2" }

    $envMap["VICTORY_FILE_PHYSICAL"] = "0"

    # Core paths
    $gameDir = if ($ini.Contains("GameDir")) { $ini["GameDir"] } else { "" }
    $envMap["VICTORY_GAME_DIR"]       = $gameDir
    $envMap["VICTORY_DATA_DIR"]       = Join-Path $AppDir "data"
    $envMap["VICTORY_FIDELITYFX_DIR"] = Join-Path $AppDir "fidelityfx"
    $envMap["VICTORY_CACHE_DIR"]      = if ($extra.Contains("VICTORY_CACHE_DIR")) { $extra["VICTORY_CACHE_DIR"] } else { Join-Path $AppDir "cache" }
    $envMap["VICTORY_LOG"]            = "info"

    # Console & resolution
    $console = if ($ini["Console"] -eq "Series X") { "series-x" } else { "series-s" }
    $res = if ($ini.Contains("Resolution")) { $ini["Resolution"] } else { "Auto" }
    $dm = switch ($res) { "4K" { "3840x2160" } "1440p" { "2560x1440" } default { "1920x1080" } }
    $envMap["VICTORY_DISPLAY_MODE"] = $dm
    $envMap["VICTORY_WINDOW_MODE"]  = if ($ini["Window"] -eq "Windowed") { "windowed" } else { "borderless" }
    $envMap["VICTORY_KBM_PC"]       = if ($ini["Mouse"] -eq "Off") { "0" } else { "1" }
    $envMap["VICTORY_PANEL"]        = if ($ini["Overlay"] -eq "Off") { "0" } else { "1" }
    $envMap["VICTORY_SKIP_INTRO"]   = if ($ini["SkipIntro"] -eq "Off") { "0" } else { "1" }

    # Upscaler & FrameGen
    $up = if ($ini.Contains("Upscaler")) { $ini["Upscaler"] } else { "Auto" }
    $uq = if ($ini.Contains("UpscaleQuality")) { $ini["UpscaleQuality"] } else { "Performance" }
    if ($up -eq "Off") {
        $envMap["VICTORY_FSR_PC"] = "0"; $envMap["VICTORY_FSR_4K"] = "0"
    } else {
        $envMap["VICTORY_FSR_PC"] = "1"
        if ($up -eq "FSR 3" -or $up -eq "Auto") { $envMap["VICTORY_FSR_VERSION"] = "3" }
        $envMap["VICTORY_FSR_4K"] = if ($console -eq "series-x") { $uq.ToLower() } else { "0" }
    }
    $fr = if ($ini.Contains("FrameRate")) { $ini["FrameRate"] } else { "Locked 30" }
    switch ($fr) {
        "Uncapped (unstable)"   { $envMap["VICTORY_FRAME_INTERVAL_MS"] = "16.667" }
        default                 { $envMap["VICTORY_FRAME_INTERVAL_MS"] = "33.333" }
    }
    $envMap["VICTORY_VSYNC"] = "0"
    $envMap["VICTORY_ALLOW_TEARING"] = "1"

    $fg = if ($ini.Contains("FrameGen")) { $ini["FrameGen"] } else { "Off" }
    if ($fr -eq "Locked 30 + Frame Gen" -and $fg -eq "Off") { $fg = "FSR 3 FG" }
    $envMap["VICTORY_FIDELITYFX_FRAMEGEN"] = if ($up -eq "Off" -or $fg -eq "Off") { "0" } else { "1" }
    if ($ini.Contains("RayTracing") -and $ini["RayTracing"] -eq "Software") { $envMap["VICTORY_BVH_BUILDER"] = "1" }

    # Apply Extra overrides last (includes Nextena tuning & optional texstore)
    foreach ($k in $extra.Keys) { $envMap[$k] = $extra[$k] }

    return [pscustomobject]@{ Env = $envMap; Console = $console; GameDir = $gameDir }
}

$ini = Read-IniMap $IniPath
if (-not $ini.Contains("GameDir")) { $ini["GameDir"] = "" }
$extraRaw = if ($ini.Contains("Extra")) { $ini["Extra"] } else { "" }
$extra = Parse-Extra $extraRaw
$hw = Get-HardwareProfile $ini["GameDir"]

# Colors
$cBg      = [System.Drawing.Color]::FromArgb(17, 19, 24)
$cCard    = [System.Drawing.Color]::FromArgb(26, 29, 38)
$cInput   = [System.Drawing.Color]::FromArgb(38, 43, 56)
$cText    = [System.Drawing.Color]::FromArgb(238, 242, 248)
$cMuted   = [System.Drawing.Color]::FromArgb(155, 164, 181)
$cAccent  = [System.Drawing.Color]::FromArgb(0, 212, 170)
$cPurple  = [System.Drawing.Color]::FromArgb(124, 92, 255)
$cDanger  = [System.Drawing.Color]::FromArgb(220, 76, 100)

$fontTitle  = New-Object System.Drawing.Font("Segoe UI", 16, [System.Drawing.FontStyle]::Bold)
$fontSub    = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Regular)
$fontSec    = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
$fontLbl    = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Regular)
$fontBtnBig = New-Object System.Drawing.Font("Segoe UI", 11.5, [System.Drawing.FontStyle]::Bold)
$fontBtn    = New-Object System.Drawing.Font("Segoe UI", 9.5, [System.Drawing.FontStyle]::Bold)

$form = New-Object System.Windows.Forms.Form
$form.Text = "Nextena Launcher v0.7.2"
$form.Size = New-Object System.Drawing.Size(760, 690)
$form.StartPosition = "CenterScreen"
$form.FormBorderStyle = "FixedSingle"
$form.MaximizeBox = $false
$form.BackColor = $cBg
$form.ForeColor = $cText

function New-Label($text, $x, $y, $w, $h, $font, $color) {
    $l = New-Object System.Windows.Forms.Label
    $l.Text = $text; $l.Location = New-Object System.Drawing.Point($x, $y)
    $l.Size = New-Object System.Drawing.Size($w, $h); $l.Font = $font; $l.ForeColor = $color
    return $l
}

function New-Combo($items, $selected, $x, $y, $w) {
    $cb = New-Object System.Windows.Forms.ComboBox
    $cb.Location = New-Object System.Drawing.Point($x, $y)
    $cb.Size = New-Object System.Drawing.Size($w, 26)
    $cb.DropDownStyle = "DropDownList"
    $cb.FlatStyle = "Flat"
    $cb.BackColor = $cInput; $cb.ForeColor = $cText; $cb.Font = $fontLbl
    foreach ($it in $items) { [void]$cb.Items.Add($it) }
    $idx = if ($null -ne $selected) { $cb.Items.IndexOf($selected) } else { -1 }
    $cb.SelectedIndex = if ($idx -ge 0) { $idx } else { 0 }
    return $cb
}

function New-Check($text, $checked, $x, $y, $w) {
    $chk = New-Object System.Windows.Forms.CheckBox
    $chk.Text = $text; $chk.Checked = $checked
    $chk.Location = New-Object System.Drawing.Point($x, $y)
    $chk.Size = New-Object System.Drawing.Size($w, 24)
    $chk.Font = $fontLbl; $chk.ForeColor = $cText; $chk.BackColor = [System.Drawing.Color]::Transparent
    return $chk
}

function New-Button($text, $x, $y, $w, $h, $bg, $fg, $font) {
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $text; $b.Location = New-Object System.Drawing.Point($x, $y)
    $b.Size = New-Object System.Drawing.Size($w, $h); $b.FlatStyle = "Flat"
    $b.FlatAppearance.BorderSize = 0; $b.BackColor = $bg; $b.ForeColor = $fg; $b.Font = $font
    $b.Cursor = [System.Windows.Forms.Cursors]::Hand
    return $b
}

# Header
    $form.Controls.Add((New-Label "NEXTENA LAUNCHER" 20 14 260 30 $fontTitle $cAccent))
    $form.Controls.Add((New-Label "v0.7.2  |  L0 Parked Textures  |  DirectStorage  |  Async TexVault" 280 23 450 20 $fontSub $cMuted))
    $hwText = "$($hw.CpuName) ($($hw.Threads)T)  •  $($hw.RamGB) GB RAM  •  $($hw.GpuName) (~$($hw.VramGB) GB)  •  $($hw.Drive) ($($hw.Media))"
    $form.Controls.Add((New-Label $hwText 22 48 700 20 $fontSub $cMuted))
    
    # GPU Profile badge
    $gpuName = $hw.GpuName
    $isNvidia = $gpuName -match '(RTX|GTX)'
    $isAmd = $gpuName -match '(RX\s*\d|Vega|R9|R7)'
    $isRtx2000Plus = $gpuName -match 'RTX\s*[234]\d{3}'
    $isGtx1016 = $gpuName -match 'GTX\s*1[06]'
    $hasMeshShaders = $false
    if ($isNvidia) {
        if ($isRtx2000Plus) { $hasMeshShaders = $true }
        if ($isGtx1016) { $hasMeshShaders = $false }
    }
    if ($isAmd) {
        $hasMeshShaders = $gpuName -match 'RX\s*[67]\d{3}'
    }
    $profileBadge = ""
    if ($isNvidia) {
        if ($isRtx2000Plus) { $profileBadge = "[NVIDIA Beta — FSR 3 Active]" }
        elseif ($isGtx1016) { $profileBadge = "[NVIDIA Unsupported — GTX 10/16]" }
        else { $profileBadge = "[NVIDIA Unknown]" }
    } elseif ($isAmd) {
        if ($hasMeshShaders) { $profileBadge = "[AMD RDNA 2+ — Fully Supported]" }
        else { $profileBadge = "[AMD Pre-RDNA 2 — Limited]" }
    } else {
        $profileBadge = "[Unknown GPU]"
    }
    $form.Controls.Add((New-Label "GPU Profil: $profileBadge" 22 70 600 20 $fontSec $cAccent))

# Card 1: Oyun & Goruntu
$card1 = New-Object System.Windows.Forms.Panel
$card1.Location = New-Object System.Drawing.Point(20, 76); $card1.Size = New-Object System.Drawing.Size(704, 185); $card1.BackColor = $cCard
$form.Controls.Add($card1)

$card1.Controls.Add((New-Label "OYUN VE GORUNTU AYARLARI" 16 10 300 22 $fontSec $cAccent))

$card1.Controls.Add((New-Label "Oyun Klasoru:" 16 42 105 22 $fontLbl $cMuted))
$txtGameDir = New-Object System.Windows.Forms.TextBox
$txtGameDir.Text = $ini["GameDir"]; $txtGameDir.Location = New-Object System.Drawing.Point(125, 39)
$txtGameDir.Size = New-Object System.Drawing.Size(470, 26); $txtGameDir.BackColor = $cInput; $txtGameDir.ForeColor = $cText; $txtGameDir.BorderStyle = "FixedSingle"; $txtGameDir.Font = $fontLbl
$card1.Controls.Add($txtGameDir)
$btnBrowse = New-Button "Sec..." 605 38 82 26 $cInput $cText $fontBtn
$btnBrowse.Add_Click({
    $fbd = New-Object System.Windows.Forms.FolderBrowserDialog
    $fbd.SelectedPath = $txtGameDir.Text
    if ($fbd.ShowDialog() -eq "OK") { $txtGameDir.Text = $fbd.SelectedPath }
})
$card1.Controls.Add($btnBrowse)

$card1.Controls.Add((New-Label "Konsol Profili:" 16 80 105 22 $fontLbl $cMuted))
$cbConsole = New-Combo @("Series S", "Series X") ($ini["Console"]) 125 77 145
$card1.Controls.Add($cbConsole)

$card1.Controls.Add((New-Label "Cozunurluk:" 290 80 85 22 $fontLbl $cMuted))
$cbRes = New-Combo @("Auto", "1080p", "1440p", "4K") ($ini["Resolution"]) 380 77 110
$card1.Controls.Add($cbRes)

$card1.Controls.Add((New-Label "Pencere:" 508 80 65 22 $fontLbl $cMuted))
$cbWin = New-Combo @("Borderless", "Windowed") ($ini["Window"]) 577 77 110
$card1.Controls.Add($cbWin)

$card1.Controls.Add((New-Label "FPS Modu:" 16 116 105 22 $fontLbl $cMuted))
$cbFps = New-Combo @("Locked 30", "Locked 30 + Frame Gen", "Uncapped (unstable)") ($ini["FrameRate"]) 125 113 185
$card1.Controls.Add($cbFps)

$card1.Controls.Add((New-Label "Frame Gen:" 326 116 80 22 $fontLbl $cMuted))
$fgVal = if ($ini["FrameGen"] -eq "Off") { "Off" } elseif ($ini["FrameGen"] -match "FSR 3") { "FSR 3 FG" } else { "Auto" }
$cbFg = New-Combo @("Off", "FSR 3 FG", "Auto") $fgVal 410 113 115
$card1.Controls.Add($cbFg)

$card1.Controls.Add((New-Label "Upscaler:" 536 116 65 22 $fontLbl $cMuted))
$cbUp = New-Combo @("Auto", "FSR 3", "Off") ($ini["Upscaler"]) 604 113 83
$card1.Controls.Add($cbUp)

$card1.Controls.Add((New-Label "Not: Araba arkasindaki titreyen hayalet goruntuyu onlemek icin Frame Gen = Off onerilir." 16 152 670 20 $fontSub $cMuted))

# Card 2: Nextena Kaplama & Streaming
$card2 = New-Object System.Windows.Forms.Panel
$card2.Location = New-Object System.Drawing.Point(20, 272); $card2.Size = New-Object System.Drawing.Size(704, 185); $card2.BackColor = $cCard
$form.Controls.Add($card2)

$card2.Controls.Add((New-Label "NEXTENA KAPLAMA VE STREAMING MOTORU" 16 10 380 22 $fontSec $cAccent))

$card2.Controls.Add((New-Label "Kaplama Cozunurlugu:" 16 44 150 22 $fontLbl $cMuted))
$texMaxVal = if ($extra.Contains("VICTORY_TEXTURE_MAX")) { $extra["VICTORY_TEXTURE_MAX"] } else { "0" }
$cbTexMax = New-Combo @("0", "2048", "1024", "768", "512") $texMaxVal 170 41 110
$card2.Controls.Add($cbTexMax)

$card2.Controls.Add((New-Label "Camur Korumasi (Mip):" 305 44 155 22 $fontLbl $cMuted))
$plVal = if ($extra.Contains("VICTORY_PRESSURE_LEVELS")) { $extra["VICTORY_PRESSURE_LEVELS"] } else { "1" }
$cbPressure = New-Combo @("0", "1", "2", "3") $plVal 465 41 75
$card2.Controls.Add($cbPressure)
$card2.Controls.Add((New-Label "(0=Orijinal, 1=Net)" 546 45 152 20 $fontSub $cMuted))

$coalOn = (-not $extra.Contains("VICTORY_DSTORAGE_COALESCE")) -or ($extra["VICTORY_DSTORAGE_COALESCE"] -ne "0")
$chkCoalesce = New-Check "DirectStorage Read-Coalescing + Akilli HDD/SSD Siralamasi (0 byte ek disk)" $coalOn 16 80 650
$card2.Controls.Add($chkCoalesce)

$texStoreOn = $extra.Contains("VICTORY_TEXTURE_STORE") -and (-not [string]::IsNullOrWhiteSpace($extra["VICTORY_TEXTURE_STORE"])) -and ($extra["VICTORY_TEXTURE_STORE"] -ne "0")
$chkTexStore = New-Check "Hizli Doku Onbellegi (VICTORY_TEXTURE_STORE - acilista netlik, 1-15 GB disk kullanir)" $texStoreOn 16 112 560
$card2.Controls.Add($chkTexStore)

$lblTexSize = New-Label ("Disk: $(Get-TexStoreSizeMB) MB") 18 144 260 22 $fontSub $cMuted
$card2.Controls.Add($lblTexSize)

$btnClearTex = New-Button "Doku Onbellegini Temizle" 505 140 182 28 $cDanger $cText $fontBtn
$btnClearTex.Add_Click({
    if (Test-Path $TexDir) {
        Remove-Item -Recurse -Force $TexDir -ErrorAction SilentlyContinue
        $lblTexSize.Text = "Disk: 0 MB (Temizlendi)"
        [System.Windows.Forms.MessageBox]::Show("Hizli doku onbellegi temizlendi.", "Nextena", "OK", "Information") | Out-Null
    } else {
        [System.Windows.Forms.MessageBox]::Show("Temizlenecek doku onbellegi yok.", "Nextena", "OK", "Information") | Out-Null
    }
})
$card2.Controls.Add($btnClearTex)

# Card 3: Kontrol & Arayuz
$card3 = New-Object System.Windows.Forms.Panel
$card3.Location = New-Object System.Drawing.Point(20, 468); $card3.Size = New-Object System.Drawing.Size(704, 100); $card3.BackColor = $cCard
$form.Controls.Add($card3)

$card3.Controls.Add((New-Label "KONTROL VE ARAYUZ" 16 10 250 22 $fontSec $cAccent))

$chkMouse = New-Check 'Mouse + Klavye (" tusu imleci gizler)' ($ini["Mouse"] -ne "Off") 16 40 285
$card3.Controls.Add($chkMouse)

$chkOverlay = New-Check "Performans HUD Overlay" ($ini["Overlay"] -ne "Off") 315 40 200
$card3.Controls.Add($chkOverlay)

$chkIntro = New-Check "Intro Atla" ($ini["SkipIntro"] -ne "Off") 535 40 130
$card3.Controls.Add($chkIntro)

$card3.Controls.Add((New-Label "Gamepad LT Deadzone (F310 fren kaymasi icin 115):" 16 70 335 22 $fontLbl $cMuted))
$numLt = New-Object System.Windows.Forms.NumericUpDown
$numLt.Minimum = 0; $numLt.Maximum = 200
$ltCur = if ($extra.Contains("VICTORY_LT_DEADZONE")) { [int]$extra["VICTORY_LT_DEADZONE"] } elseif ($hw.HasF310) { 115 } else { 0 }
$numLt.Value = [math]::Min(200, [math]::Max(0, $ltCur))
$numLt.Location = New-Object System.Drawing.Point(355, 67); $numLt.Size = New-Object System.Drawing.Size(70, 24)
$numLt.BackColor = $cInput; $numLt.ForeColor = $cText; $numLt.Font = $fontLbl
$card3.Controls.Add($numLt)

# Save helper
$SaveAll = {
    $ini["GameDir"]    = $txtGameDir.Text.Trim()
    $ini["Console"]    = [string]$cbConsole.SelectedItem
    $ini["Resolution"] = [string]$cbRes.SelectedItem
    $ini["Window"]     = [string]$cbWin.SelectedItem
    $ini["FrameRate"]  = [string]$cbFps.SelectedItem
    $ini["FrameGen"]   = [string]$cbFg.SelectedItem
    $ini["Upscaler"]   = [string]$cbUp.SelectedItem
    $ini["Mouse"]      = if ($chkMouse.Checked) { "On" } else { "Off" }
    $ini["Overlay"]    = if ($chkOverlay.Checked) { "On" } else { "Off" }
    $ini["SkipIntro"]  = if ($chkIntro.Checked) { "On" } else { "Off" }
    if (-not $ini.Contains("Quality")) { $ini["Quality"] = "Auto" }
    if (-not $ini.Contains("Performance")) { $ini["Performance"] = "On" }
    if (-not $ini.Contains("UpscaleQuality")) { $ini["UpscaleQuality"] = "Performance" }
    if (-not $ini.Contains("Precompile")) { $ini["Precompile"] = "On" }
    if (-not $ini.Contains("RayTracing")) { $ini["RayTracing"] = "Off" }
    if (-not $ini.Contains("Ultrawide")) { $ini["Ultrawide"] = "Off" }

    $extra["VICTORY_PAD_PRIORITY"]       = "0"
    $extra["VICTORY_LT_DEADZONE"]        = [string]([int]$numLt.Value)
    $extra["VICTORY_TEXTURE_MAX"]        = [string]$cbTexMax.SelectedItem
    $extra["VICTORY_PRESSURE_LEVELS"]    = [string]$cbPressure.SelectedItem
    $extra["VICTORY_DSTORAGE_SMART_HDD"] = if ($chkCoalesce.Checked) { "1" } else { "0" }
    $extra["VICTORY_DSTORAGE_COALESCE"]  = if ($chkCoalesce.Checked) { "1" } else { "0" }
    $extra["VICTORY_CARD_BUFFERS_MIN_KB"] = "512"
    $extra["VICTORY_CARD_BUFFERS_MB"]     = if ($hw.VramGB -le 9.5) { "560" } elseif ($hw.VramGB -le 13.5) { "896" } else { "1536" }
    $extra["VICTORY_CARD_WINDOWS_MB"]     = if ($hw.VramGB -le 9.5) { "128" } else { "384" }
    $extra["VICTORY_VRAM_MARGIN_MB"]      = if ($hw.VramGB -le 9.5) { "512" } else { "384" }
    $extra["VICTORY_TEXTURE_ROOM_PERCENT"]= if ($hw.VramGB -le 9.5) { "82" } else { "92" }
    $extra["VICTORY_TEXTURE_KEEP_PERCENT"]= if ($hw.VramGB -le 9.5) { "58" } else { "75" }
    $extra["VICTORY_TEX_PARK"]            = "1"
    $extra["VICTORY_TEX_PARK_MAX_MB"]     = if ($hw.RamGB -le 20) { "768" } else { "3072" }
    $extra["VICTORY_FILE_PHYSICAL"]       = "0"

    if ($chkTexStore.Checked) {
        $extra["VICTORY_TEXTURE_STORE"]        = $TexDir
        $extra["VICTORY_TEXTURE_STORE_RAM_MB"] = if ($hw.RamGB -le 20) { "1024" } else { "2048" }
    } else {
        if ($extra.Contains("VICTORY_TEXTURE_STORE")) { $extra.Remove("VICTORY_TEXTURE_STORE") }
        if ($extra.Contains("VICTORY_TEXTURE_STORE_RAM_MB")) { $extra.Remove("VICTORY_TEXTURE_STORE_RAM_MB") }
    }

    $pairs = foreach ($k in $extra.Keys) { "$k=$($extra[$k])" }
    $ini["Extra"] = ($pairs -join ";")
    $outLines = foreach ($k in $ini.Keys) { "$k=$($ini[$k])" }
    Set-Content -Path $IniPath -Value $outLines -Encoding ASCII
}

# Bottom Action Buttons
$btnPlay = New-Button "OYUNU BASLAT  (NEXTENA v0.7.2)" 20 584 295 46 $cAccent $cBg $fontBtnBig
$btnPlay.Add_Click({
    & $SaveAll
    $rt = Build-RuntimeEnv $ini $extra $hw
    $gameBin = Join-Path $rt.GameDir $GameExe
    if (-not (Test-Path -LiteralPath $ExePath)) {
        [System.Windows.Forms.MessageBox]::Show("victory.exe bulunamadi: $ExePath`n`nGitHub'da 'Code -> Download ZIP' yerine Releases sekmesindeki Nextena release paketini indirin.", "Nextena", "OK", "Error") | Out-Null; return
    }
    $d3d12Core = Join-Path $AppDir "D3D12\D3D12Core.dll"
    if (-not (Test-Path -LiteralPath $d3d12Core)) {
        [System.Windows.Forms.MessageBox]::Show("D3D12\D3D12Core.dll eksik!`nRelease zip icindeki D3D12 klasorunu victory.exe yanina cikarin.", "Nextena", "OK", "Error") | Out-Null; return
    }
    if ($rt.Env["VICTORY_FSR_PC"] -eq "1") {
        $ffxDll = Join-Path $AppDir "fidelityfx\amd_fidelityfx_upscaler_dx12.dll"
        if (-not (Test-Path -LiteralPath $ffxDll)) {
            [System.Windows.Forms.MessageBox]::Show("fidelityfx\amd_fidelityfx_upscaler_dx12.dll eksik!`nReleases sayfasindaki FidelityFX zip dosyalarini da ayni klasore cikarin (veya Upscaler = Off secin).", "Nextena", "OK", "Error") | Out-Null; return
        }
    }
    # GPU vendor & capability check
    $gpuName = $hw.GpuName
    $isNvidia = $gpuName -match '(RTX|GTX)'
    $isAmd = $gpuName -match '(RX\s*\d|Vega|R9|R7)'
    $isRtx2000Plus = $gpuName -match 'RTX\s*[234]\d{3}'
    $isGtx1016 = $gpuName -match 'GTX\s*1[06]'
    $hasMeshShaders = $false
    if ($isNvidia) {
        # RTX 2000+ (Turing/Ampere/Ada/Blackwell) support Mesh Shaders
        if ($isRtx2000Plus) { $hasMeshShaders = $true }
        # GTX 10/16 do not support Mesh Shaders
        if ($isGtx1016) { $hasMeshShaders = $false }
    }
    if ($isAmd) {
        # AMD RDNA 2+ (RX 6000+) support Mesh Shaders
        $hasMeshShaders = $gpuName -match 'RX\s*[67]\d{3}'
    }
    if ($isNvidia) {
        if ($isRtx2000Plus) {
            Write-Host "NVIDIA RTX 2000+ detected: [NVIDIA Beta — FSR 3 Active]"
        } elseif ($isGtx1016) {
            $gpuAns = [System.Windows.Forms.MessageBox]::Show("Tespit edilen GPU ($gpuName) donanimsal Mesh Shader desteklemiyor (GTX 10/16 serisi).`n`nNextena NVIDIA beta yolu Mesh Shaders gerektirir. Yine de baslatmayi denemek istiyor musunuz?", "Nextena - GPU Uyarisi", "YesNo", "Warning")
            if ($gpuAns -ne "Yes") { return }
        }
    }
    if (-not $hasMeshShaders -and -not $isRtx2000Plus) {
        $gpuAns = [System.Windows.Forms.MessageBox]::Show("Tespit edilen GPU ($gpuName) donanimsal Mesh Shader desteklemiyor olabilir (minimum AMD RX 6000 / RDNA 2 veya NVIDIA RTX 2000+ gerekir).`n`nYine de baslatmayi denemek istiyor musunuz?", "Nextena - GPU Uyarisi", "YesNo", "Warning")
        if ($gpuAns -ne "Yes") { return }
    }
    if (-not (Test-Path -LiteralPath $gameBin)) {
        [System.Windows.Forms.MessageBox]::Show("$GameExe bulunamadi: $gameBin", "Nextena", "OK", "Warning") | Out-Null; return
    }
    $running = @(Get-Process victory -ErrorAction SilentlyContinue)
    if ($running) {
        $ans = [System.Windows.Forms.MessageBox]::Show("Oyun zaten calisiyor. Kapatip yeniden baslatilsin mi?", "Nextena", "YesNo", "Question")
        if ($ans -ne "Yes") { return }
        $running | Stop-Process -Force -ErrorAction SilentlyContinue
        Start-Sleep -Milliseconds 500
    }
    Get-ChildItem env: | Where-Object Name -match '^(VICTORY|MIMALLOC)_' | ForEach-Object { Remove-Item "env:$($_.Name)" }
    foreach ($k in $rt.Env.Keys) { Set-Item "env:$k" ([string]$rt.Env[$k]) }
    New-Item -ItemType Directory -Force $LogsDir | Out-Null
    $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
    $logFile = Join-Path $LogsDir "run-$stamp.log"
    $env:VICTORY_LOG_FILE         = $logFile
    $env:VICTORY_FRAME_TIMES_FILE = Join-Path $LogsDir "frames-$stamp.csv"
    $rt.Env.GetEnumerator() | Sort-Object Name | ForEach-Object { "$($_.Name)=$($_.Value)" } | Set-Content (Join-Path $LogsDir "settings-$stamp.txt")
    $proc = Start-Process -FilePath $ExePath -WorkingDirectory $AppDir -ArgumentList @('run', '--console', $rt.Console, "`"$gameBin`"", '--execute') -PassThru
    $btnPlay.Enabled = $false
    $btnPlay.Text = "Baslatiliyor..."
    [System.Windows.Forms.Application]::DoEvents()
    $exitedEarly = $false
    for ($i = 0; $i -lt 30; $i++) {
        Start-Sleep -Milliseconds 100
        [System.Windows.Forms.Application]::DoEvents()
        if ($proc.HasExited) { $exitedEarly = $true; break }
    }
    if ($exitedEarly) {
        $btnPlay.Enabled = $true
        $btnPlay.Text = "OYUNU BASLAT  (NEXTENA v0.7.2)"
        $errTail = if (Test-Path $logFile) {
            (Get-Content $logFile -Tail 15 | Out-String).Trim()
        } else {
            "Log olusturulamadi (ExitCode: $($proc.ExitCode)). Visual C++ 2015-2022 x64 Runtime ve guncel AMD surucusu kurulu oldugundan emin olun."
        }
        [System.Windows.Forms.MessageBox]::Show("Oyun acilista kapandi (ExitCode: $($proc.ExitCode)).`n`nSon log satirlari:`n$errTail", "Nextena - Baslatma Hatasi", "OK", "Error") | Out-Null
        return
    }
    $form.Close()
})
$form.Controls.Add($btnPlay)

$btnSave = New-Button "Ayarlari Kaydet" 328 584 126 46 $cInput $cText $fontBtn
$btnSave.Add_Click({
    & $SaveAll
    [System.Windows.Forms.MessageBox]::Show("Ayarlar victory.ini dosyasina kaydedildi.", "Nextena", "OK", "Information") | Out-Null
})
$form.Controls.Add($btnSave)

$btnWarm = New-Button "Shader Isit" 466 584 120 46 $cPurple $cText $fontBtn
$btnWarm.Add_Click({
    & $SaveAll
    $rt = Build-RuntimeEnv $ini $extra $hw
    $jobs = [math]::Max(4, [math]::Min(8, [int]($hw.Threads / 2)))
    Get-ChildItem env: | Where-Object Name -match '^(VICTORY|MIMALLOC)_' | ForEach-Object { Remove-Item "env:$($_.Name)" }
    foreach ($k in $rt.Env.Keys) { Set-Item "env:$k" ([string]$rt.Env[$k]) }
    Start-Process powershell -ArgumentList "-NoProfile","-ExecutionPolicy","Bypass","-Command","& `"$ExePath`" warm --used --jobs $jobs; Write-Host ''; Read-Host 'Tamamlandi. Kapatmak icin Enter'" -WorkingDirectory $AppDir
})
$form.Controls.Add($btnWarm)

$btnDiag = New-Button "Son Log Raporu" 598 584 126 46 $cInput $cText $fontBtn
$btnDiag.Add_Click({
    $latest = Get-ChildItem -Path $LogsDir -Filter "run-*.log" -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $latest) {
        [System.Windows.Forms.MessageBox]::Show("Henuz log dosyasi yok.", "Nextena", "OK", "Information") | Out-Null; return
    }
    $tail = Get-Content $latest.FullName -Tail 8000
    $lines = @("Log: $($latest.Name) ($([math]::Round($latest.Length/1MB,1)) MB)", "")
    foreach ($pair in @(
        @("FPS / Frame", 'fps,.*ms/frame'),
        @("VRAM / RAM", 'gpu memory heartbeat'),
        @("TEX_HEALTH", 'TEX_HEALTH \(totals\):'),
        @("Low-Mip", 'textures blurry instead of black'),
        @("CPU ShaderRd", 'shader writes looked for on the CPU per frame'),
        @("Coalescing", 'Nextena dstorage read coalescing stats')
    )) {
        $hit = $tail | Select-String -Pattern $pair[1] | Select-Object -Last 1
        if ($hit) {
            $clean = ($hit.Line -replace '^\S+\s+\w+\s+[\w:]+:\s+', '').Trim()
            $lines += "[$($pair[0])]"
            $lines += $clean
            $lines += ""
        }
    }
    [System.Windows.Forms.MessageBox]::Show(($lines -join "`r`n"), "Nextena Son Oturum Raporu", "OK", "Information") | Out-Null
})
$form.Controls.Add($btnDiag)

if ($SelfTest) {
    $rt = Build-RuntimeEnv $ini $extra $hw
    Write-Output "SELFTEST OK: console=$($rt.Console) view_heap=$($rt.Env['VICTORY_VIEW_HEAP_BITS']) port_cbv=$($rt.Env['VICTORY_PORT_CBV']) port_all=$($rt.Env['VICTORY_PORT_ALL']) fg=$($rt.Env['VICTORY_FIDELITYFX_FRAMEGEN']) pressure=$($rt.Env['VICTORY_PRESSURE_LEVELS']) tex_max=$($rt.Env['VICTORY_TEXTURE_MAX']) coalesce=$($rt.Env['VICTORY_DSTORAGE_COALESCE']) texstore=$($rt.Env.Contains('VICTORY_TEXTURE_STORE'))"
    $form.Dispose()
    exit 0
}

[void]$form.ShowDialog()
