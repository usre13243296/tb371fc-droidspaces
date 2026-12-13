# Restore boot_b from a backup.
#   .\restore-boot.ps1                       # newest backup\*\boot_b.img
#   .\restore-boot.ps1 -Image .\backup\...\boot_b.img

param(
    [string]$Image = "",
    [string]$Slot  = "boot_b"
)

$ErrorActionPreference = "Stop"

if (-not $Image) {
    $root = Join-Path $PSScriptRoot "..\backup"
    $cand = Get-ChildItem -Path $root -Recurse -Filter "boot_b.img" -ErrorAction SilentlyContinue |
            Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $cand) { throw "backup\ 下找不到 boot_b.img，请用 -Image 指定你的备份" }
    $Image = $cand.FullName
}

if (-not (Test-Path $Image)) { throw "找不到备份: $Image" }
$hash = (Get-FileHash $Image -Algorithm SHA256).Hash.ToLower()
Write-Host "恢复镜像: $Image"
Write-Host "SHA256  : $hash"

adb reboot bootloader
Start-Sleep -Seconds 8
fastboot flash $Slot $Image
if ($LASTEXITCODE -ne 0) { throw "fastboot flash 失败" }
fastboot reboot
Start-Sleep -Seconds 40
adb wait-for-device
adb shell uname -a
Write-Host ""
Write-Host "已恢复。若开机正常，说明回滚成功。" -ForegroundColor Green
