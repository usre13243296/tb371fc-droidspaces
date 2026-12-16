# Flash a verified TB371FC Droidspaces boot image to boot_b, reboot, then read it back and verify.
#
# Recommended (default, v1.1 APatch image):
#   powershell -ExecutionPolicy Bypass -File .\scripts\flash-boot.ps1
#
# Known images are hash-checked automatically by filename:
#   .\flash-boot.ps1 -Image .\images\boot-pure-4.19.325.img
#   .\flash-boot.ps1 -Image .\images\boot-nopen-variantD.img      # v1.0 Magisk legacy
#
# For a custom/self-patched image, pass its SHA-256 explicitly:
#   .\flash-boot.ps1 -Image .\images\my-boot.img -ExpectSha256 <64-hex-sha256>

param(
    [string]$Image = (Join-Path $PSScriptRoot "..\images\boot-APatch-4.19.325.img"),
    [string]$Slot  = "boot_b",
    [string]$ExpectSha256 = ""
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path $Image)) { throw "找不到镜像: $Image" }
$len = (Get-Item $Image).Length
if ($len -ne 100663296) { throw "镜像大小 $len 不符（应为 100663296）" }

$hash = (Get-FileHash $Image -Algorithm SHA256).Hash.ToLower()
$known = @{
    "boot-APatch-4.19.325.img"  = "16f8aa0f92aac81d27a3e39d6b65afe0f05574e6f75409bc4bdc7c7c61bd24e0"
    "boot-pure-4.19.325.img"    = "33e9684d18cd16e082bdea9ff01a921cd6d49bd0cbf18f5080f965788da67486"
    "boot-nopen-variantD.img"   = "db159369cfc0e44a7f3cb635fc92b88c08191bb0f0510675a774c83361761bf9"
}

if (-not $ExpectSha256) {
    $leaf = Split-Path $Image -Leaf
    if ($known.ContainsKey($leaf)) {
        $ExpectSha256 = $known[$leaf]
    } else {
        throw "未知镜像文件名 '$leaf'，无法自动校验。请显式传入 -ExpectSha256 <SHA-256>；不要跳过校验。"
    }
}

$ExpectSha256 = $ExpectSha256.Trim().ToLower()
Write-Host "镜像       : $Image"
Write-Host "实际 SHA256: $hash"
Write-Host "预期 SHA256: $ExpectSha256"
if ($hash -ne $ExpectSha256) { throw "SHA-256 与预期不符，拒绝刷入。" }

Write-Host "`n[1/4] 重启到 bootloader ..."
adb reboot bootloader
Start-Sleep -Seconds 8

Write-Host "[2/4] 刷写 $Slot ..."
fastboot flash $Slot $Image
if ($LASTEXITCODE -ne 0) { throw "fastboot flash 失败" }

Write-Host "[3/4] 重启 ..."
fastboot reboot

Write-Host "[4/4] 等待开机并回读校验（约 45 秒）..."
Start-Sleep -Seconds 45
adb wait-for-device
$devHash = (adb shell "su -c `"dd if=/dev/block/by-name/$Slot bs=1M 2>/dev/null | sha256sum`"" | Out-String).Split(' ')[0].Trim()
Write-Host "设备 $Slot SHA256: $devHash"
if ($devHash -eq $hash) {
    Write-Host "回读校验通过：刷入内容与镜像一致。" -ForegroundColor Green
    Write-Host "下一步：按 docs\getting-started\install.md 第 5 节验证；或在 Git Bash/WSL 运行 .\scripts\verify-device.sh"
} else {
    Write-Warning "回读不一致！请立即执行 .\scripts\restore-boot.ps1"
    exit 1
}
