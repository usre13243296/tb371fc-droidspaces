# 方法论：从绿屏到 VA-API 几何 —— 用 sizeimage 和 MD5 定层

[← 返回 README](../../README.md) · [桌面卡死调试方法论](debug-desktop.md) · [兼容性](../reference/compatibility.md)

> 适用：Android 容器 Linux（Droidspaces/Chroot/PRoot + Anland）里 **VA-API 硬解** 出现绿屏、紫条、花屏、
> 马赛克或闪烁。样例是 2026-12-16 的 TB371FC（SM8250 / 骁龙 870，Kona 4.19，
> DroidSpaces Media Decode 0.5.1+d6b16e56 + Chrome on Anland）。
> 具体案子见 [视频绿屏事故记录](../troubleshooting/video-green-screen.md)。

## 1. 这是哪一层的问题

```
Chrome / FFmpeg / VLC
   └─ libva → VA driver（msm_drm_drv_video.so，DroidSpaces Media Decode）
        └─ V4L2 /dev/video32：OUTPUT=码流，CAPTURE=NV12 → msm_vidc → Venus 固件
             └─ CAPTURE 缓冲（USERPTR → ION）→ VA surface / dmabuf
                  └─ Mesa → KWin → Anland → Android Surface
```

| 对照实验 | 说明 |
|---|---|
| 关掉浏览器硬解（或 `--disable-accelerated-video-decode`）后正常 | 软件解码和显示/合成器至少有一条正常路径，重点查 VA/硬解层 |
| 软件解码也绿、界面也花 | 合成器 / Mesa / GPU / 显示层，不要先改 VA 驱动 |
| Android 原生播放器硬解也绿 | 厂商内核 `msm_vidc`、固件或 GPU 层；不是容器 VA 驱动 |
| Android 原生正常，容器里 FFmpeg 直解就错 | 容器 VA 驱动 / Mesa / V4L2 协商层 |
| FFmpeg 直解像素正确，但浏览器绿 | 浏览器 zero-copy / surface 导出 / fence / 合成层 |

**硬解“能启动、返回 30 帧、没报错”不等于帧正确。** 必须看像素或 MD5。

## 2. 先拿最小可复现现场，再改系统

1. 记录：`uname -a`、内核配置、容器发行版、`vainfo` 的 `Driver version`（包含 git 短 hash，
   能知道 dlopen 的是哪个 .so）、Chrome 版本及启动参数。
2. 找到**实际加载的 VA 驱动**。本机不是 Termux:VA（没有 termux-va daemon），而是 Debian 容器里的
   `/usr/lib/aarch64-linux-gnu/dri/msm_drm_drv_video.so`（DroidSpaces Media Decode 的 `LIBVA_DRIVER_NAME=msm_drm`）。
3. 抓日志（本机 Chrome 的 stderr 进了 systemd user journal）：

```bash
adb shell 'su -c "/data/local/Droidspaces/bin/droidspaces -n debian run -- \
  /usr/bin/journalctl --user -b --no-pager"' | grep -E 'v4l2|dmd-va|msm_vidc'

# 内核日志（例子）
adb shell 'su -c "dmesg | grep -Ei \"venus|vidc|hfi|smmu|kgsl\" | tail -n 100"'
```

4. 用 FFmpeg 把 10 秒的“浏览器问题”缩成 1 秒测试流。把 `DMD_VA_LOG=1` 打开可以看到
   `CAPTURE 就绪: ... stride=... slice_h=...` 和 `sizeimage`。命令：

```bash
cd /tmp
export LIBVA_DRIVER_NAME=msm_drm DMD_VA_LOG=1
ffmpeg -nostdin -hide_banner -loglevel error -y -f lavfi \
  -i testsrc2=size=1280x720:rate=30 -t 1 -c:v libx264 -preset ultrafast \
  -pix_fmt yuv420p -g 60 -bf 0 t720.mp4

# 只看有没有 error 不够：它不会告诉你像素错没错
ffmpeg -nostdin -hide_banner -loglevel info -vaapi_device /dev/dri/renderD128 \
  -hwaccel vaapi -hwaccel_output_format vaapi -i t720.mp4 -f null -

# 真正比较像素：软解 md5 vs hwdownload→nv12→yuv420p md5
ffmpeg -nostdin -hide_banner -loglevel error -i t720.mp4 -pix_fmt yuv420p -f md5 -
ffmpeg -nostdin -hide_banner -loglevel error -vaapi_device /dev/dri/renderD128 \
  -hwaccel vaapi -hwaccel_output_format vaapi -i t720.mp4 \
  -vf 'hwdownload,format=nv12' -pix_fmt yuv420p -f md5 -
```

本机修复前：软解 `1b93c2ad2fbdf52072a896696f614d1f`，硬解 `e7f1d2281d6f1529e29b7e8848190924`；
而且“硬解”确实返回 30/30 帧、进程 rc=0。**不是解码器没工作，而是在用错的几何读正确（或部分正确）的帧。**

## 3. 验算：用 `sizeimage` 交叉检查 stride / slice

`msm_vidc` 的线性 NV12 CAPTURE 有两组几何来自内核：

- `plane_fmt[0].bytesperline` = `VENUS_Y_STRIDE(color, width)`
- `plane_fmt[0].reserved[0]` = `VENUS_Y_SCANLINES(color, height)`（slice_height）
- 8bit NV12 的 `sizeimage ≈ stride × slice_height × 3/2`

样例的 Kona 4.19 源码（`smith-dog/kernel-tb371fc@c3df39c5`，
`include/uapi/media/msm_media_info.h`）：

```c
#if __BITS_PER_LONG == 64
#define NV12_STRIDE_ALIGNMENT 512
#define NV12_SCANLINE_ALIGNMENT 512
#endif
```

于是 `VENUS_Y_STRIDE(VENUS_NV12, 1280)=1536`，`VENUS_Y_SCANLINES(...,720)=1024`；
`1536 × 1024 × 3/2 = 2359296`，和 V4L2 日志里的 `sizeimage=2359296` 完全对上。
但故障 VA 驱动按“stride 128 对齐、slice 32 对齐”的假设，把它改成了：

| 输出 | 驱动实际返回值 | 被错误“纠正”为 | 真正 sizeimage |
|---|---:|---:|---:|
| 1280×720 | stride 1536 / slice 1024 | 1280 / 736 | 2359296 |
| 1920×1080 | stride 2048 / slice 1536 | 1920 / 1088 | 4718592 |
| 3840×2160 | stride 4096 / slice 2560 | 3840 / 2160 | 15728640 |

**判据：`sizeimage` 还是 2359296，而计算用 1280×736×1.5=1413120 对不上，就是几何错了。**
换分辨率也可能残留上一个流的 stride/slice，所以必须跑“非 1080p 分辨率”与“切分辨率”的测试。
不能只测 1080p：某些设备 open 后的默认 CAPTURE 几何恰好就是 1920×1088，会让这个 bug 蒙混过关。

> 通用化：对齐值不是固定 128 或 512。以 `msm_media_info.h` 的 `VENUS_Y_STRIDE` /
> `VENUS_Y_SCANLINES` 为准，优先使用驱动回填的 `bytesperline` 和 `reserved[0]`；
> 不要照抄本样例的 512，也不要照抄上游的 128/32。

## 4. 修复怎么实现的（最小改动）

只在 **DroidSpaces Media Decode 的 VA driver** 里改两处对齐（不打内核补丁、不改 Anland）：

```c
// src/v4l2_backend.c, setup_capture()
- int want_stride = (d->w + 127) & ~127;
+ int want_stride = (d->w + 511) & ~511;

- int aligned = (d->slice_height + 31) & ~31;
+ int slice_align = (bpp2 == 1) ? 512 : 32;
+ int aligned = (d->slice_height + slice_align - 1) & ~(slice_align - 1);
```

第一处让驱动返回的正确 stride（1536/2048/4096）不再被改小；第二处让 slice_height 使用 512 行对齐
（720→1024，1080→1536，2160→2560）。然后：

1. 下载和本机 `Driver version` 的短 hash 一致的源码：DroidSpaces Media Decode
   `d6b16e56b078d457a304fef08e6e59968a6acbd4`（0.5.1）；
2. 在容器里 `patch -p1` → `make -C vaapi-driver` → 安装 `msm_drm_drv_video.so`；
3. 备份原 .so 并校验 SHA；记录新旧 SHA；
4. **重启 Chrome 的 GPU 进程或整个 Chrome**（进程已 dlopen 的旧 .so 不会因为文件替换而消失）；
5. 跑自测矩阵，确认 MD5 全等。

仓库里的入口：

- `scripts/tb371fc-fix-vaapi-stride.sh status|apply|revert` —— 下载固定 commit 的源码 → 打补丁 → 构建 → SHA 校验 + 备份 → 安装
- `scripts/video-vaapi-selftest.sh` —— 多分辨率/多编码 的“软解 MD5 == 硬解 MD5”矩阵
- `patches/vaapi-kona-512-stride-slice.patch` —— 只对 DroidSpaces Media Decode 0.5.1 的补丁

在容器里（root/有 `/dev/video32` 与 `/dev/dri/renderD128` 权限）：

```bash
bash scripts/tb371fc-fix-vaapi-stride.sh status
bash scripts/tb371fc-fix-vaapi-stride.sh apply
# 重启 Chrome 或它的 GPU 进程后再测
bash scripts/video-vaapi-selftest.sh
```

若仓库不在容器里：可在容器里 `git clone` 这个仓库；或把 `scripts/` 和 `patches/` 保持相对布局
放到容器中。脚本默认按 `脚本目录/../patches/...` 找 patch，也可用 `PATCH=` 环境变量指定。

## 5. 修复后的验证矩阵

使用同样的测试流，`-vf hwdownload,format=nv12` 后转 yuv420p，与软件解码比较 MD5：

| 用例 | 修复前 | 修复后 |
|---|---|---|
| 1280×720 H.264 | 硬解 MD5 与软解不等（绿紫条） | 全等（`stride=1536 slice_h=1024`） |
| 1024×576 H.264 | 不等 | 全等 |
| 1536×864 H.264 | 不等 | 全等 |
| 1920×1080 H.264 | 不等 | 全等（`stride=2048 slice_h=1536`） |
| 856×480 → 驱动输出 864×480 | — | 全等 |
| 864×480 H.264 | 不等 | 全等 |
| 3840×2160 H.264 | — | 全等（`stride=4096 slice_h=2560`） |
| 1280×720 HEVC | — | 全等 |
| 1280×720 VP9 | — | 全等 |

每项都确认 30/30 帧返回（4K 同）。验证命令与数值也见事故记录的“验证”表。
`video-vaapi-selftest.sh` 可复现这张表；修复前跑 720p 用例会 FAIL。
MD5 是当次测试流的指纹（x264/x265 版本、线程数不同会变），要比较的是**同一次运行内**的软解/硬解。

## 6. 不要被这些红鲱鱼带偏

| 看到的信息 | 实际含义 |
|---|---|
| `msm_vidc: Unknown control 0x992016` | 4.19 Kona 的 `msm_vdec_s_ctrl` 不处理该控制项（`STREAM_OUTPUT_MODE` 由 `S_FMT(NV12)` 推导 SECONDARY）。驱动 default 分支打印，non-fatal。不是失败判断依据 |
| `REQBUFS(DMABUF) → EINVAL → 回退 USERPTR` | 老内核不接受 DMABUF REQBUFS，驱动回退 USERPTR 后正常建立会话。看的是后面的 `会话就绪` 和实际帧 |
| `MESA: error: kgsl_pipe_get_param: invalid param id: 14` | KGSL/Turnip 常见噪声；修复后照样出现，和绿屏无直接关系 |
| `--ozone-platform=wayland` / Vulkan 警告 | Chrome 启动参数兼容性警告；本次绿屏由几何解释，和该警告无关，不要先乱改 ANGLE/后端 |
| `vainfo` 能列出 H.264/HEVC/VP9 profile | 只是静态能力声明，**不代表解码出的像素正确**；也不代表 profile 全是固件真支持 |
| `ffmpeg -f null -` 帧计数正常 | 只走控制路径/丢弃帧，不验证像素；要用 `hwdownload` + MD5 或看缓冲 |
| 只测 1080p 过了 | 旧驱动默认 CAPTURE 几何可能恰好 1080p，必须测非 1080p、非 128 倍数宽、切分辨率 |
| “改过内核” | 是线索不是结论。先用原生/软解/直解 MD5 定层；这次是容器 VA 驱动，不是内核配置/Anland |

## 7. 一页复现清单（照做）

1. `vainfo | grep 'Driver version'` 记录 VA 驱动 build ID；确认 libva 实际 dlopen 的是哪一个 .so。
2. `journalctl --user -b | grep -E 'v4l2|dmd-va'` 找 `CAPTURE 就绪: ... stride=... slice_h=...`。
3. 生成 720p/1080p testsrc2 → 软解 MD5 vs `hwdownload` 硬解 MD5。**不等**就继续。
4. 找内核的 `VENUS_Y_STRIDE` / `VENUS_Y_SCANLINES`，算 `sizeimage = stride × slice × 1.5`；
   与 journal 的 `sizeimage`、bytesperline 对照；`reserved[0]` 是 driver 返回的 scanlines。
5. 改对应对齐/几何假设 → 重编 VA 驱动 → 备份并安装 → 重启 GPU 进程 → 重跑第 3 步与矩阵。
6. 把“修复前/后数值、驱动 build ID、内核版本、验证矩阵”写进 INCIDENT；脚本和 patch 一起提交。
