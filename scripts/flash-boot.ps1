# Flash the Droidspaces kernel to boot_b, then read back and verify the hash.
#   .\flash-boot.ps1                    # package image
#   .\flash-boot.ps1 -Image x.img       # any 100663296-byte boot image

param(
    [string]$Image = (Join-Path $PSScriptRoot "..\images\boot-nopen-variantD.img"),
    [string]$Slot  = "boot_b",
    [string]$ExpectSha256 = "db159369cfc0e44a7f3cb635fc92b88c08191bb0f0510675a774c83361761bf9"
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path $Image)) { throw "找不到镜像: $Image" }
$len = (Get-Item $Image).Length
if ($len -ne 100663296) { throw "镜像大小 $len 不符（应为 100663296）" }

$hash = (Get-FileHash $Image -Algorithm SHA256).Hash.ToLower()
Write-Host "镜像  : $Image"
Write-Host "SHA256: $hash"
if ($ExpectSha256 -and $hash -ne $ExpectSha256) { throw "SHA-256 与预期不符，拒绝刷入（如确要刷，传 -ExpectSha256 ''）" }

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
    Write-Host "下一步：运行 .\scripts\verify-device.sh（或按 INSTALL.md 第 4 节逐项检查）"
} else {
    Write-Warning "回读不一致！请立即执行 .\scripts\restore-boot.ps1"
    exit 1
}
