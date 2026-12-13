# Back up the boot-related partitions of a TB371FC before flashing.
# Saves to .\backup\<timestamp>\ and verifies device sha256 == local sha256.

$ErrorActionPreference = "Stop"

$stamp  = Get-Date -Format "yyyyMMdd-HHmmss"
$dir    = Join-Path $PSScriptRoot "..\backup\$stamp"
New-Item -ItemType Directory -Force -Path $dir | Out-Null
$remote = "/data/local/tmp/dsbackup"

Write-Host "备份目录: $dir"
adb shell "su -c 'rm -rf $remote; mkdir -p $remote'" | Out-Null

$parts = @("boot_b", "boot_a", "dtbo_b", "vbmeta_b")
$hashes = @{}

foreach ($p in $parts) {
    Write-Host "读取 $p ..."
    adb shell "su -c 'dd if=/dev/block/by-name/$p of=$remote/$p.img bs=1M 2>/dev/null; sync'" | Out-Null
}

Write-Host "计算设备端 SHA-256 ..."
$lines = adb shell "su -c 'sha256sum $remote/*.img'" | Out-String
foreach ($line in ($lines -split "`n")) {
    if ($line -match "^([0-9a-f]{64})\s+$remote/(\S+)") { $hashes[$Matches[2]] = $Matches[1] }
}

$bad = 0
foreach ($p in $parts) {
    $file = "$p.img"
    adb pull "$remote/$file" (Join-Path $dir $file) 2>$null | Out-Null
    $local = (Get-FileHash (Join-Path $dir $file) -Algorithm SHA256).Hash.ToLower()
    $dev   = $hashes[$file]
    if ($dev -and $local -eq $dev) {
        Write-Host "  [ OK ] $file  $local" -ForegroundColor Green
    } else {
        Write-Host "  [FAIL] $file  设备=$dev 本地=$local" -ForegroundColor Red
        $bad++
    }
}

adb shell "su -c 'rm -rf $remote'" | Out-Null

if ($bad -eq 0) {
    Write-Host ""
    Write-Host "备份完成并已校验。恢复命令：" -ForegroundColor Green
    Write-Host "  powershell -ExecutionPolicy Bypass -File .\scripts\restore-boot.ps1 -Image `"$dir\boot_b.img`""
} else {
    Write-Host "备份校验失败（$bad 项），请勿刷机。" -ForegroundColor Red
    exit 1
}
