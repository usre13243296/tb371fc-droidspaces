# Preflight check for the TB371FC Droidspaces kernel package.
# Read-only: does not write anything to the device.
# Exit code 0 = safe to continue, 1 = do NOT flash.

$ErrorActionPreference = "Stop"

function Get-Prop($name) {
    (adb shell "getprop $name" 2>$null | Out-String).Trim()
}

function Fail($msg) {
    Write-Host "  [FAIL] $msg" -ForegroundColor Red
    $script:bad++
}

function Ok($msg) {
    Write-Host "  [ OK ] $msg" -ForegroundColor Green
}

$bad = 0

Write-Host "== device =="
$devlines = @(adb devices | ForEach-Object { $_.Trim() } | Where-Object { $_ -match '^\S+\s+device$' })
if ($devlines.Count -eq 0) {
    Write-Host "没有找到已授权的 ADB 设备。请连接 USB 并允许调试。" -ForegroundColor Red
    exit 1
}
if ($devlines.Count -gt 1) {
    Write-Host "检测到多台设备，请只保留目标设备。" -ForegroundColor Red
    exit 1
}
Ok "ADB 设备已连接（$($devlines[0])）"

Write-Host "== model / firmware =="
$model = Get-Prop "ro.product.model"
$build = Get-Prop "ro.build.display.id"
$slot  = Get-Prop "ro.boot.slot_suffix"
$lock  = Get-Prop "ro.boot.flash.locked"
$vb    = Get-Prop "ro.boot.verifiedbootstate"

if ($model -eq "TB371FC") { Ok "型号 $model" } else { Fail "型号为 '$model'，本包只支持 TB371FC" }
if ($build -match "ZUI_16\.0\.474") { Ok "固件 $build" } else { Fail "固件 '$build' 不是 ZUI_16.0.474，镜像的 DTB/ramdisk 可能不匹配" }
if ($slot -eq "_b") { Ok "当前槽位 _b" } else { Write-Host "  [WARN] 当前槽位 $slot（本包镜像基于 _b 槽打包，仍可刷入 boot_b）" -ForegroundColor Yellow }
if ($lock -eq "0") { Ok "bootloader 已解锁" } else { Fail "bootloader 未解锁（flash.locked=$lock）" }
if ($vb -eq "orange" -or $vb -eq "yellow") { Ok "verifiedbootstate=$vb" } else { Write-Host "  [WARN] verifiedbootstate=$vb" -ForegroundColor Yellow }

Write-Host "== kernel page size / partition =="
$page = (adb shell "getconf PAGE_SIZE" 2>$null | Out-String).Trim()
if ($page -eq "4096") { Ok "页大小 4096" } else { Fail "页大小 '$page'，本包只支持 4K 页" }

$pbsize = (adb shell "su -c 'blockdev --getsize64 /dev/block/by-name/boot_b'" 2>$null | Out-String).Trim()
if ($pbsize -eq "100663296") { Ok "boot_b 分区 100663296 字节" }
elseif ([string]::IsNullOrWhiteSpace($pbsize)) { Write-Host "  [WARN] 无法读取分区大小（需要 root），跳过此项" -ForegroundColor Yellow }
else { Fail "boot_b 分区大小为 '$pbsize'，与镜像几何不符" }

Write-Host "== root =="
$suid = (adb shell "su -c id" 2>$null | Out-String).Trim()
if ($suid -match "uid=0") { Ok "root 可用（$suid）" } else { Write-Host "  [WARN] 未检测到 root；刷写本身不需要，但备份/回读校验需要" -ForegroundColor Yellow }

Write-Host "== image =="
$img = Join-Path $PSScriptRoot "..\images\boot-nopen-variantD.img"
if (-not (Test-Path $img)) { Fail "找不到镜像 $img"; exit 1 }
$len = (Get-Item $img).Length
if ($len -eq 100663296) { Ok "镜像大小 100663296 字节" } else { Fail "镜像大小 $len 不符" }
$hash = (Get-FileHash $img -Algorithm SHA256).Hash.ToLower()
$expect = "db159369cfc0e44a7f3cb635fc92b88c08191bb0f0510675a774c83361761bf9"
if ($hash -eq $expect) { Ok "镜像 SHA-256 校验通过" } else { Fail "镜像 SHA-256 不匹配：$hash" }

Write-Host ""
if ($bad -eq 0) {
    Write-Host "预检通过。下一步：.\scripts\backup-boot.ps1" -ForegroundColor Green
    exit 0
} else {
    Write-Host "预检未通过（$bad 项）。不要刷机。" -ForegroundColor Red
    exit 1
}
