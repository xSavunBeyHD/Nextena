param(
    [ValidateSet("Menu", "Info", "Optimize", "Warm", "Diag", "Launch")]
    [string]$Mode = "Menu",
    [string]$AppDir = $PSScriptRoot
)

$ErrorActionPreference = "Stop"

$IniPath = Join-Path $AppDir "victory.ini"
$ExePath = Join-Path $AppDir "victory.exe"
$LauncherPs1 = Join-Path $AppDir "VIctory.ps1"
$LogsDir = Join-Path $AppDir "logs"

function Read-IniMap([string]$Path) {
    $map = [ordered]@{}
    if (Test-Path $Path) {
        foreach ($line in Get-Content $Path) {
            if ($line -match '^\s*([^=]+?)=(.*)$') {
                $map[$matches[1].Trim()] = $matches[2].Trim()
            }
        }
    }
    return $map
}

function Parse-Extra([string]$ExtraStr) {
    $map = [ordered]@{}
    if ([string]::IsNullOrWhiteSpace($ExtraStr)) { return $map }
    foreach ($part in ($ExtraStr -split ';')) {
        if ($part -match '^\s*([^=]+?)=(.*)$') {
            $map[$matches[1].Trim()] = $matches[2].Trim()
        }
    }
    return $map
}

function Get-HardwareProfile([string]$GameDir) {
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    $cs = Get-CimInstance Win32_ComputerSystem | Select-Object -First 1
    $gpus = Get-CimInstance Win32_VideoController | Where-Object { $_.Name -notmatch 'Microsoft Basic|Parsec|Virtual' }
    $gpu = $gpus | Sort-Object AdapterRAM -Descending | Select-Object -First 1
    $ramGB = [math]::Round(($cs.TotalPhysicalMemory / 1GB), 1)
    $vramGB = if ($gpu -and $gpu.AdapterRAM -gt 0) { [math]::Round(($gpu.AdapterRAM / 1GB), 1) } else { 8.0 }
    # Win32_VideoController.AdapterRAM caps at 4 GiB (uint32); read qwMemorySize from registry if available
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
    $mediaType = "Unknown"
    try {
        $part = Get-Partition -DriveLetter $driveLetter -ErrorAction Stop
        $disk = Get-PhysicalDisk | Where-Object { $_.DeviceId -eq "$($part.DiskNumber)" } | Select-Object -First 1
        if ($disk) { $mediaType = "$($disk.MediaType)" }
    } catch {}

    $hasF310 = $false
    try {
        $f310 = Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.InstanceId -match 'VID_046D&PID_C21D' }
        if ($f310) { $hasF310 = $true }
    } catch {}

    return [pscustomobject]@{
        CpuName     = if ($cpu) { $cpu.Name.Trim() } else { "Unknown CPU" }
        Threads     = if ($cpu) { [int]$cpu.NumberOfLogicalProcessors } else { 8 }
        RamGB       = $ramGB
        GpuName     = if ($gpu) { $gpu.Name.Trim() } else { "Unknown GPU" }
        VramGB      = $vramGB
        GameDrive   = "${driveLetter}:"
        MediaType   = $mediaType
        HasF310     = $hasF310
    }
}

function Show-HardwareInfo {
    $ini = Read-IniMap $IniPath
    $gameDir = if ($ini.Contains("GameDir")) { $ini["GameDir"] } else { "" }
    $hw = Get-HardwareProfile $gameDir
    Write-Host ""
    Write-Host "=== NEXTENA v0.5.1 - SISTEM VE YAPILANDIRMA ===" -ForegroundColor Cyan
    Write-Host "  CPU         : $($hw.CpuName) ($($hw.Threads) thread)"
    Write-Host "  RAM         : $($hw.RamGB) GB"
    Write-Host "  GPU         : $($hw.GpuName) (~$($hw.VramGB) GB VRAM)"
    Write-Host "  Oyun Diski  : $($hw.GameDrive) ($($hw.MediaType)) -> $gameDir"
    Write-Host "  LogitechF310: $(if ($hw.HasF310) { 'Algilandi (LT deadzone korumasi aktif)' } else { 'Takili degil / baska kol' })"
    if (Test-Path $ExePath) {
        $fi = Get-Item $ExePath
        Write-Host "  victory.exe : $([math]::Round($fi.Length / 1MB, 2)) MB (Guncelleme: $($fi.LastWriteTime.ToString('yyyy-MM-dd HH:mm')))"
    }
    Write-Host "  Coalescing  : ACIK (HDD 256 KiB / SSD 64 KiB, max 2 MiB tek okuma)" -ForegroundColor Green
    Write-Host "  Zero-Black  : ACIK (already_resident + low-mip + otomatik netlestirme)" -ForegroundColor Green
    Write-Host "  2-Tier VRAM : ACIK (>=1 MiB shader buffer %35 ozel rezerv)" -ForegroundColor Green
}

function Apply-Optimize {
    $ini = Read-IniMap $IniPath
    $gameDir = if ($ini.Contains("GameDir")) { $ini["GameDir"] } else { "" }
    $hw = Get-HardwareProfile $gameDir
    $extraRaw = if ($ini.Contains("Extra")) { $ini["Extra"] } else { "" }
    $extra = Parse-Extra $extraRaw

    if (Test-Path $IniPath) {
        Copy-Item -Force $IniPath "$IniPath.bak"
    }

    # Preserve user's essential paths & UX preferences
    if (-not $ini.Contains("GameDir")) { $ini["GameDir"] = $gameDir }
    $ini["Mouse"] = "On"
    $ini["Overlay"] = "On"
    $ini["Precompile"] = "On"
    $ini["SkipIntro"] = "On"
    $extra["VICTORY_PAD_PRIORITY"] = "0"
    if ($hw.HasF310 -and -not $extra.Contains("VICTORY_LT_DEADZONE")) {
        $extra["VICTORY_LT_DEADZONE"] = "115"
    }

    # HDD/SSD-agnostic DirectStorage streaming
    $extra["VICTORY_DSTORAGE_SMART_HDD"] = "1"
    $extra["VICTORY_DSTORAGE_COALESCE"] = "1"
    $extra["VICTORY_DSTORAGE_STAGING_MB"] = if ($hw.RamGB -le 20) { "64" } else { "128" }
    if ($hw.MediaType -eq "HDD") {
        $extra["VICTORY_DSTORAGE_HDD_CONCURRENCY"] = "2"
    } elseif ($hw.MediaType -eq "SSD") {
        $extra["VICTORY_DSTORAGE_HDD_CONCURRENCY"] = "6"
    }

    # VRAM-scaled zero-black texture + 2-tier card-buffer policy
    if ($hw.VramGB -le 9.5) {
        $extra["VICTORY_VRAM_MARGIN_MB"] = "384"
        $extra["VICTORY_PRESSURE_LEVELS"] = "3"
        $extra["VICTORY_TEXTURE_MAX"] = "512"
        $extra["VICTORY_TEXTURE_ROOM_PERCENT"] = "92"
        $extra["VICTORY_TEXTURE_KEEP_PERCENT"] = "78"
        $extra["VICTORY_CARD_BUFFERS_MIN_KB"] = "512"
        $extra["VICTORY_CARD_BUFFERS_MB"] = "640"
        $extra["VICTORY_CARD_WINDOWS_MB"] = "160"
        $extra["VICTORY_CARD_ROOM_FOR_TARGETS_MB"] = "1280"
        $extra["VICTORY_POOL_BLOCK_MB"] = "16"
    } elseif ($hw.VramGB -le 13.5) {
        $extra["VICTORY_VRAM_MARGIN_MB"] = "384"
        $extra["VICTORY_PRESSURE_LEVELS"] = "2"
        $extra["VICTORY_TEXTURE_MAX"] = "1024"
        $extra["VICTORY_TEXTURE_ROOM_PERCENT"] = "90"
        $extra["VICTORY_TEXTURE_KEEP_PERCENT"] = "75"
        $extra["VICTORY_CARD_BUFFERS_MIN_KB"] = "512"
        $extra["VICTORY_CARD_BUFFERS_MB"] = "896"
        $extra["VICTORY_CARD_WINDOWS_MB"] = "384"
        $extra["VICTORY_CARD_ROOM_FOR_TARGETS_MB"] = "1792"
        $extra["VICTORY_POOL_BLOCK_MB"] = "32"
    } else {
        $extra["VICTORY_VRAM_MARGIN_MB"] = "512"
        $extra["VICTORY_PRESSURE_LEVELS"] = "2"
        $extra["VICTORY_TEXTURE_MAX"] = "2048"
        $extra["VICTORY_TEXTURE_ROOM_PERCENT"] = "90"
        $extra["VICTORY_TEXTURE_KEEP_PERCENT"] = "80"
        $extra["VICTORY_CARD_BUFFERS_MIN_KB"] = "512"
        $extra["VICTORY_CARD_BUFFERS_MB"] = "1536"
        $extra["VICTORY_CARD_WINDOWS_MB"] = "768"
        $extra["VICTORY_CARD_ROOM_FOR_TARGETS_MB"] = "2560"
        $extra["VICTORY_POOL_BLOCK_MB"] = "64"
    }

    # Universal Nextena stability & smoothness
    $extra["VICTORY_ALLOCATOR_POOL"] = "1"
    $extra["VICTORY_ALLOCATOR_APPENDS"] = "32"
    $extra["VICTORY_CARD_BUFFERS_FIRST"] = "1"
    $extra["VICTORY_SWEEP_BUDGET_MS"] = "12"
    $extra["VICTORY_TEXTURE_NO_WAIT"] = "1"
    $extra["VICTORY_AMBIENT"] = "0.85"
    $extra["VICTORY_AMBIENT_AIR"] = "1.5"
    $extra["VICTORY_AMBIENT_FLOOR"] = "0.32"
    $extra["VICTORY_PORT_DESCRIPTORS_EVERY"] = "2"
    $extra["VICTORY_PORT_DESCRIPTORS_CHECK"] = "64"
    if ($hw.RamGB -le 20) {
        $extra["VICTORY_WINDOWS_BAR_MB"] = "0"
        $extra["VICTORY_FILE_CACHE"] = "0"
    }

    $pairs = foreach ($k in $extra.Keys) { "$k=$($extra[$k])" }
    $ini["Extra"] = ($pairs -join ";")

    $outLines = foreach ($k in $ini.Keys) { "$k=$($ini[$k])" }
    Set-Content -Path $IniPath -Value $outLines -Encoding ASCII
    Write-Host "[OK] victory.ini donanimina gore optimize edildi (yedek: victory.ini.bak)." -ForegroundColor Green
}

function Run-ShaderWarm {
    $ini = Read-IniMap $IniPath
    $extraRaw = if ($ini.Contains("Extra")) { $ini["Extra"] } else { "" }
    $extra = Parse-Extra $extraRaw
    $gameDir = if ($ini.Contains("GameDir")) { $ini["GameDir"] } else { "" }
    $cacheDir = if ($extra.Contains("VICTORY_CACHE_DIR")) { $extra["VICTORY_CACHE_DIR"] } else { Join-Path $AppDir "cache" }
    $hw = Get-HardwareProfile $gameDir
    $jobs = [math]::Max(4, [math]::Min(8, [int]($hw.Threads / 2)))

    Write-Host "Shader onbellegi isitiliyor (cache=$cacheDir, jobs=$jobs)..." -ForegroundColor Cyan
    $env:VICTORY_CACHE_DIR = $cacheDir
    $env:VICTORY_DATA_DIR = Join-Path $AppDir "data"
    $env:VICTORY_GAME_DIR = $gameDir
    $env:VICTORY_VIEW_HEAP_BITS = "22"
    $env:VICTORY_PORT_CBV = "1"
    $env:VICTORY_PORT_CONSTANTS = "1"
    $env:VICTORY_PORT_ALL = "1"
    $env:VICTORY_LIBRARY = "1"
    $env:VICTORY_AMBIENT = "0.85"
    $env:VICTORY_AMBIENT_AIR = "1.5"
    $env:VICTORY_AMBIENT_FLOOR = "0.32"
    $env:VICTORY_AMBIENT_REFLECT = "1"

    & $ExePath warm --used --jobs $jobs
    if ($LASTEXITCODE -eq 0) {
        Write-Host "[OK] Shader onbellegi hazir ve dogrulandi." -ForegroundColor Green
    } else {
        Write-Host "[UYARI] Shader warm cikis kodu: $LASTEXITCODE" -ForegroundColor Yellow
    }
}

function Show-Diagnostics {
    if (-not (Test-Path $LogsDir)) {
        Write-Host "Henuz log klasoru yok: $LogsDir" -ForegroundColor Yellow
        return
    }
    $latest = Get-ChildItem -Path $LogsDir -Filter "run-*.log" | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $latest) {
        Write-Host "Henuz run-*.log bulunamadi." -ForegroundColor Yellow
        return
    }
    Write-Host ""
    Write-Host "=== SON OTURUM TELEMETRISI: $($latest.Name) ($([math]::Round($latest.Length/1MB, 1)) MB) ===" -ForegroundColor Cyan
    $tail = Get-Content $latest.FullName -Tail 8000
    $patterns = @(
        @{ Label = "FPS / Frame  "; Regex = 'fps,.*ms/frame' },
        @{ Label = "VRAM / RAM   "; Regex = 'gpu memory heartbeat' },
        @{ Label = "TEX_HEALTH   "; Regex = 'TEX_HEALTH \(totals\):' },
        @{ Label = "Low-Mip Blur "; Regex = 'textures blurry instead of black' },
        @{ Label = "CPU ShaderRd "; Regex = 'shader writes looked for on the CPU per frame' },
        @{ Label = "Card Copies  "; Regex = 'host copies in the card''s memory:' },
        @{ Label = "Landing Time "; Regex = 'landing per frame \(VICTORY_LAND' },
        @{ Label = "Coalescing   "; Regex = 'Nextena dstorage read coalescing stats' }
    )
    foreach ($p in $patterns) {
        $hit = $tail | Select-String -Pattern $p.Regex | Select-Object -Last 1
        if ($hit) {
            $clean = ($hit.Line -replace '^\S+\s+\w+\s+[\w:]+:\s+', '').Trim()
            Write-Host "  $($p.Label): $clean"
        }
    }
}

function Launch-Game {
    Write-Host "Nextena v0.5.1 baslatiliyor..." -ForegroundColor Green
    Start-Process powershell -ArgumentList "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "`"$LauncherPs1`"" -WorkingDirectory $AppDir
}

switch ($Mode) {
    "Info"     { Show-HardwareInfo }
    "Optimize" { Show-HardwareInfo; Apply-Optimize }
    "Warm"     { Run-ShaderWarm }
    "Diag"     { Show-Diagnostics }
    "Launch"   { Launch-Game }
    "Menu" {
        while ($true) {
            Show-HardwareInfo
            Write-Host ""
            Write-Host "  [1] Oyunu Baslat (Nextena v0.5.5)" -ForegroundColor Green
            Write-Host "  [2] Donanima Gore Otomatik Optimize Et (victory.ini)" -ForegroundColor Yellow
            Write-Host "  [3] Shader Onbellegini Isit / Dogrula (5a3bc6f3e4c16d23)" -ForegroundColor Cyan
            Write-Host "  [4] Son Oturum Performans / Hata Raporunu Goster" -ForegroundColor Magenta
            Write-Host "  [0] Cikis"
            Write-Host ""
            $choice = Read-Host "Secimin"
            switch ($choice.Trim()) {
                "1" { Launch-Game; break }
                "2" { Apply-Optimize; Read-Host "Devam icin Enter" }
                "3" { Run-ShaderWarm; Read-Host "Devam icin Enter" }
                "4" { Show-Diagnostics; Read-Host "Devam icin Enter" }
                "0" { return }
                default { Write-Host "Gecersiz secim." -ForegroundColor Red }
            }
        }
    }
}
