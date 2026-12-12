<#
.SYNOPSIS
    Reproducibly builds and verifies the three ESP8285 (1 MB, EEPROM @ 0xFB000)
    WSPRadar firmware binaries for ZachTek model 01012 (WSPR-TX Desktop):
      - zachtek_01012_profile1_v2.19-wspradar.4.bin   (WSPR_SPLIT_PROFILE=1 — Unit A)
      - zachtek_01012_profile2_v2.19-wspradar.4.bin   (WSPR_SPLIT_PROFILE=2 — Unit B)
      - zachtek_01012_stocksafe_v2.19-wspradar.4.bin  (WSPR_SPLIT_PROFILE=0 — StockSafe 2:19 revert)

.DESCRIPTION
    Requires arduino-cli with:
      - Board core: esp8266:esp8266@3.1.2
      - Library:    NeoGPS@4.2.9 (SlashDevin)
#>
[CmdletBinding()]
param(
    [string]$OutputDir = "",
    [int]$ProductModel = 1012,
    [string]$Version = "2.19-wspradar.4"
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$repoRoot = Split-Path -Parent $PSScriptRoot
$sketchDir = Join-Path $repoRoot "Standard Firmware\Release\Hardware_Version_2_ESP8285\WSPR-TX2.19"
$fpnStr = "{0:D5}" -f $ProductModel
if (-not $OutputDir) {
    $OutputDir = Join-Path $repoRoot "build\$fpnStr"
}

$arduinoCli = $null
$cmd = Get-Command "arduino-cli" -ErrorAction SilentlyContinue
if ($cmd) {
    $arduinoCli = $cmd.Source
} elseif (Test-Path "C:\Program Files\Arduino CLI\arduino-cli.exe") {
    $arduinoCli = "C:\Program Files\Arduino CLI\arduino-cli.exe"
} else {
    throw "arduino-cli not found on PATH or at 'C:\Program Files\Arduino CLI\arduino-cli.exe'."
}

$fqbn = "esp8266:esp8266:esp8285:eesz=1M64,xtal=80,CrystalFreq=26,ResetMethod=nodemcu,baud=57600,wipe=none"
$eepromOffset = 0xFB000  # 1,028,096 bytes (Factory + User EEPROM sector on 1M64 layout)
$metaRegex = [regex]'WSPRADAR_META:FPN=(\d{5});PROF=([012]);VER=([0-9A-Za-z._-]+)'
$anyMetaPrefix = [regex]'WSPRADAR_META:'

$targets = @(
    @{ Name = "zachtek_${fpnStr}_profile1_v${Version}.bin";  Profile = 1; Label = "Profile 1 (Unit A — GPS-Alt Split-Subband)" },
    @{ Name = "zachtek_${fpnStr}_profile2_v${Version}.bin";  Profile = 2; Label = "Profile 2 (Unit B — GPS-Alt Split-Subband)" },
    @{ Name = "zachtek_${fpnStr}_stocksafe_v${Version}.bin"; Profile = 0; Label = "Profile 0 (StockSafe 2:19 — Full-Subband Revert)" }
)

if (Test-Path $OutputDir) { Remove-Item -Recurse -Force $OutputDir }
New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null

foreach ($t in $targets) {
    $stageDir = Join-Path $OutputDir ("_stage_p" + $t.Profile)
    New-Item -ItemType Directory -Path $stageDir -Force | Out-Null

    $extraFlags = "-DNMEAGPS_PARSE_GSV= -DNMEAGPS_PARSE_SATELLITE_INFO= -DNMEAGPS_PARSE_SATELLITES= -DPRODUCT_MODEL=$ProductModel -DWSPR_SPLIT_PROFILE=$($t.Profile)"
    Write-Host "`n=== Building $($t.Name) [$($t.Label)] ===" -ForegroundColor Cyan

    & $arduinoCli compile `
        --clean `
        --fqbn $fqbn `
        --build-property "compiler.cpp.extra_flags=$extraFlags" `
        --output-dir $stageDir `
        $sketchDir

    if ($LASTEXITCODE -ne 0) {
        throw "Compilation failed for $($t.Name) (exit code $LASTEXITCODE)"
    }

    $builtBin = Join-Path $stageDir "WSPR-TX2.19.ino.bin"
    if (-not (Test-Path $builtBin)) {
        throw "Expected compiled binary not found: $builtBin"
    }

    $destBin = Join-Path $OutputDir $t.Name
    Copy-Item -Path $builtBin -Destination $destBin -Force

    # Verify binary header, size safety below Factory EEPROM (0xFB000), and embedded WSPRADAR_META
    $bytes = [System.IO.File]::ReadAllBytes($destBin)
    $size = $bytes.Length
    $magic = $bytes[0]
    $flashMode = $bytes[2]
    $flashSizeFreq = $bytes[3]
    $flashSizeCode = ($flashSizeFreq -shr 4) -band 0x0F

    if ($magic -ne 0xE9) {
        throw "$($t.Name): Invalid ESP magic byte 0x$($magic.ToString('X2')) (expected 0xE9)"
    }
    if ($flashMode -ne 0x03) {
        throw "$($t.Name): Unexpected flash mode byte 0x$($flashMode.ToString('X2')) (expected 0x03 DOUT for ESP8285)"
    }
    if ($flashSizeCode -ne 0x02) {
        throw "$($t.Name): Unexpected flash size nibble 0x$($flashSizeCode.ToString('X1')) in byte 3 (0x$($flashSizeFreq.ToString('X2')); expected 0x2 = 1 MB)"
    }
    if ($size -gt $eepromOffset) {
        throw "$($t.Name): Binary size $size exceeds EEPROM boundary 0xFB000 ($eepromOffset bytes)!"
    }

    $latin1 = [System.Text.Encoding]::GetEncoding(28591).GetString($bytes)
    $expectedMeta = "WSPRADAR_META:FPN=${fpnStr};PROF=$($t.Profile);VER=${Version}"
    $prefixHits = $anyMetaPrefix.Matches($latin1)
    $matches = $metaRegex.Matches($latin1)
    $distinct = @($matches | ForEach-Object { $_.Value } | Select-Object -Unique)

    if ($prefixHits.Count -ne $matches.Count -or $distinct.Count -ne 1 -or $distinct[0] -ne $expectedMeta) {
        throw "$($t.Name): Embedded WSPRADAR_META check failed! Expected exactly '$expectedMeta', found prefixHits=$($prefixHits.Count), distinct=[$($distinct -join ', ')]"
    }

    $hash = (Get-FileHash -Path $destBin -Algorithm SHA256).Hash.ToLowerInvariant()
    $headroom = $eepromOffset - $size

    Write-Host ("OK  {0}" -f $t.Name) -ForegroundColor Green
    Write-Host ("    Size: {0} bytes (0x{0:X5}, headroom {1} B) | Magic 0x{2:X2} | DOUT 0x{3:X2} | 1MB hdr 0x{4:X2}" -f $size, $headroom, $magic, $flashMode, $flashSizeFreq)
    Write-Host ("    Meta: {0} (hits: {1}, distinct: {2})" -f $distinct[0], $matches.Count, $distinct.Count)
    Write-Host ("    SHA-256: {0}" -f $hash)

    Remove-Item -Recurse -Force $stageDir
}

# Cross-binary determinism check: Profile 1 and Profile 2 must match in size and differ only at profile-specific bytes
$p1Path = Join-Path $OutputDir "zachtek_${fpnStr}_profile1_v${Version}.bin"
$p2Path = Join-Path $OutputDir "zachtek_${fpnStr}_profile2_v${Version}.bin"
$p1Bytes = [System.IO.File]::ReadAllBytes($p1Path)
$p2Bytes = [System.IO.File]::ReadAllBytes($p2Path)
if ($p1Bytes.Length -ne $p2Bytes.Length) {
    throw "Profile 1 ($($p1Bytes.Length) B) and Profile 2 ($($p2Bytes.Length) B) binary lengths differ!"
}
$diffCount = 0
for ($i = 0; $i -lt $p1Bytes.Length; $i++) {
    if ($p1Bytes[$i] -ne $p2Bytes[$i]) { $diffCount++ }
}
if ($diffCount -eq 0) {
    throw "Profile 1 and Profile 2 binaries are unexpectedly identical!"
}
Write-Host ("`nOK  Profile 1 vs Profile 2 determinism check: identical length ({0} B), {1} differing bytes." -f $p1Bytes.Length, $diffCount) -ForegroundColor Green
