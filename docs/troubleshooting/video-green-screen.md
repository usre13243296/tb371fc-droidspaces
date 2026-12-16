# INCIDENT — 容器 Chrome 视频绿屏/花屏（DroidSpaces VA-API 的 NV12 几何）

[← 返回 README](../../README.md) · [FAQ](../getting-started/faq.md) · [兼容性](../reference/compatibility.md)

日期：2026-12-16  
设备：Lenovo TB371FC（SM8250 / 骁龙 870，Kona 4.19），ZUI 16.0.474  
环境：Droidspaces 的 Debian 13 容器 + KWin Wayland + Anland，Google Chrome 158.0.8127.107  
解码路径：Chrome → libva → **DroidSpaces V4L2 VA-API driver 0.5.1+d6b16e56**
（`/usr/lib/aarch64-linux-gnu/dri/msm_drm_drv_video.so`）→ `/dev/video32`（vendor `msm_vidc` / Venus）

**结论：根因不在 Anland，也不在本次为容器编译的内核配置，而在容器里的 DroidSpaces Media Decode
VA 驱动。它把 64 位 Kona 内核的 512 对齐 NV12 几何当成了 128/32 对齐的残留值并改小：**

- 1280×720：真实 `stride=1536, slice_h=1024`，驱动改成 `1280 / 736`
- 1920×1080：真实 `stride=2048, slice_h=1536`，驱动改成 `1920 / 1088`
- 每行错位 + Y/UV 平面偏移 → 绿屏/紫条/闪屏

方法是先用 V4L2 `sizeimage` 验算，再用 FFmpeg 的软解/硬解 MD5 对照确认；完整通用方法见
[视频 VA-API 方法论](../methodology/video-vaapi.md)。

## 1. 证据

### 1.1 journal 里的几何自相矛盾

修复前 Chrome 的用户 journal 中出现：

```text
[v4l2] CAPTURE stride 残留 1536（宽 1280 应为 1280），已纠正
[v4l2] CAPTURE 就绪: 1280x720（有效 1280x720）stride=1280 slice_h=736 24 缓冲 x 2359296 字节

[v4l2] CAPTURE stride 残留 2048（宽 1920 应为 1920），已纠正
[v4l2] CAPTURE 就绪: 1920x1088（有效 1920x1088）stride=1920 slice_h=1088 24 缓冲 x 4718592 字节
```

`sizeimage=2359296` 与 `1536×1024×3/2` 完全一致，而按它“纠正”后的 `1280×736×3/2` 只有 1413120。
`sizeimage=4718592 = 2048×1536×3/2` 也证明 1080p 的 2048/1536 才是真实几何。

### 1.2 内核源码怎么描述真实几何

`smith-dog/kernel-tb371fc@c3df39c5`：

- `include/uapi/media/msm_media_info.h`：`#if __BITS_PER_LONG == 64` 时
  `NV12_STRIDE_ALIGNMENT=512`、`NV12_SCANLINE_ALIGNMENT=512`
- `techpack/video/msm/vidc/msm_vdec.c`：
  - `bytesperline = VENUS_Y_STRIDE(color_format, width)`
  - `plane_fmt[0].reserved[0] = VENUS_Y_SCANLINES(color_format, height)`
- `VENUS_Y_STRIDE(NV12,1280)=1536`，`VENUS_Y_SCANLINES(NV12,720)=1024`

本次为容器编的内核只改了 namespace/netfilter/ctn730，并没有改 `msm_vidc`。64 位下的 512 对齐来自
厂商 UAPI 头文件，是这代 Kona 的预期返回，不是“上一个流的残留”。

### 1.3 修复前 FFmpeg：帧数对、像素错

1 秒 1280×720 H.264 testsrc2：

- 软解 MD5：`1b93c2ad2fbdf52072a896696f614d1f`
- 硬解 `hwdownload,format=nv12` 后 MD5：`e7f1d2281d6f1529e29b7e8848190924`（不等）
- `DestroyContext: 送入 30 单元，取回 30 帧`，rc=0 —— **返回帧数正常并不能证明像素正确**
- 下载的硬解首帧是绿紫条纹；软解是正常色条

### 1.4 不是根因的日志

| 日志 | 判读 |
|---|---|
| `msm_vidc: err : ... Unknown control 0x992016` | 4.19 Kona 的 `msm_vdec_s_ctrl` 不处理该控制项（由 S_FMT(NV12) 推导 SECONDARY），只是 default 分支打印；non-fatal |
| `REQBUFS 失败: Invalid argument` → `REQBUFS(DMABUF) 被拒，回退 USERPTR` | 老内核不接受 DMABUF REQBUFS；USERPTR 回退后能正常 `会话就绪` |
| `MESA: error: kgsl_pipe_get_param ... invalid param id: 14` | KGSL/Turnip 常见噪声，修复后一样存在 |
| `--ozone-platform=wayland 与 Vulkan 不兼容` 警告 | Chrome 启动参数警告；不是本次绿屏的原因，未改后端/参数 |

## 2. 修复实现

只改 **DroidSpaces Media Decode 0.5.1** 的 `vaapi-driver/src/v4l2_backend.c`（`setup_capture`），
补丁：[patches/vaapi-kona-512-stride-slice.patch](../../patches/vaapi-kona-512-stride-slice.patch)。

```diff
-        int want_stride = (d->w + 127) & ~127;
+        int want_stride = (d->w + 511) & ~511;
...
-    int aligned = (d->slice_height + 31) & ~31;
+    int slice_align = (bpp2 == 1) ? 512 : 32;
+    int aligned = (d->slice_height + slice_align - 1) & ~(slice_align - 1);
```

- 第一处保留驱动正确返回的 512 对齐 stride（1536/2048/4096），不再“纠正”到 128 对齐；
- 第二处让 8bit NV12 的 slice_height 用 512 行对齐（720→1024、1080→1536、2160→2560）。

流程（完整脚本在 [scripts/tb371fc-fix-vaapi-stride.sh](../../scripts/tb371fc-fix-vaapi-stride.sh)）：

1. 读 `vainfo | grep 'Driver version'` 的 build ID，取同版本源码
   （`d6b16e56b078d457a304fef08e6e59968a6acbd4`，0.5.1）；
2. `patch -p1` → `make -C vaapi-driver`；
3. 备份原 `msm_drm_drv_video.so`（SHA-256 `5440142c9581af9505450d7d21db83d5c49c27ebe54a162d6064911774c83127`）
   → 安装新库（本地第一次构建：`faad7f03…`；脚本从下载源码重建：`c1c46c19…`。带 `-g` 的 .so 会因
   源码路径/DWARF 不同而变 hash，所以脚本把安装后的 SHA 写到
   `/var/lib/tb371fc-fixes/vaapi-stride.sha`，`status` 以它识别“已补”）；
4. 重启 Chrome 的 GPU 进程 / Chrome，让已 dlopen 旧 `.so` 的进程重新加载；
5. 跑矩阵验证。`apply` 只对已知原版 SHA 生效，自动备份到
   `/var/lib/tb371fc-fixes/msm_drm_drv_video.so.0.5.1.orig`，`revert` 可回滚。

## 3. 验证（FFmpeg，软解 MD5 = 硬解 MD5）

| 分辨率 / 码流 | MD5（修复后软硬解一致） | 修复后 stride / slice |
|---|---|---|
| 1280×720 H.264 | `1b93c2ad2fbdf52072a896696f614d1f` | 1536 / 1024 |
| 1024×576 H.264 | `318f658ea3f363fea42a8473506c476d` | 1024 / 1024 |
| 1536×864 H.264 | `f7f9eeed4f015a86cf7e6f285209509b` | 1536 / 1024 |
| 1920×1080 H.264 | `5aea4a19cf92361c3c09f14cc78cfedb` | 2048 / 1536 |
| 856×480（驱动输出 864×480） | `8c0d43b9f74f09cbca6108cfece6975c` | 1024 / 512 |
| 864×480 H.264 | `9ef7d794f1831de21066c118a285b3cd` | 1024 / 512 |
| 3840×2160 H.264 | `7441f58c15a573ef1607ab54a8760ffd` | 4096 / 2560 |
| 1280×720 HEVC | `7f16351c651ed32d49890861b594be54` | 1536 / 1024 |
| 1280×720 VP9 | `2752e578b725a164575f6da21595e7cd` | 1536 / 1024 |

每项 30/30 帧（4K 同）。`scripts/video-vaapi-selftest.sh` 可重跑这张矩阵（生成 testsrc2→软解 MD5→
硬解 `hwdownload,format=nv12` MD5→比较并打印 geometry），修复前 720p 用例会 FAIL。
这些 MD5 是当次生成的测试流指纹，换编码器版本/线程数会变；**判据是同一次运行的软解 == 硬解**。
VP8 未验证（本次生成测试流时编码器不可用，与修复无关）。

## 4. 用法 / 回滚

在容器里（root，能访问 `/dev/video32`、`/dev/dri/renderD128`、`/dev/ion`）：

```bash
bash scripts/tb371fc-fix-vaapi-stride.sh status
bash scripts/tb371fc-fix-vaapi-stride.sh apply     # 也可加 --src-dir <已下载源码目录>
# 重启 Chrome 或只重启 GPU 进程
bash scripts/video-vaapi-selftest.sh
# 回滚：
bash scripts/tb371fc-fix-vaapi-stride.sh revert
```

脚本依赖：`bash`、`ffmpeg`、`vainfo`（可选）、以及构建所需的
`build-essential pkg-config libva-dev libdrm-dev curl patch`；对应 `apt-get install` 命令见脚本头。

回滚也可手工执行：

```bash
cp /usr/lib/aarch64-linux-gnu/dri/msm_drm_drv_video.so.orig-0.5.1 \
   /usr/lib/aarch64-linux-gnu/dri/msm_drm_drv_video.so
# 然后重启 Chrome/GPU 进程
```

## 5. 注意 / 上游

- 这是这台 4.19 Kona 的**最小本地修复**；不要把 512 写死为通用规则。更通用的修法应从
  `msm_media_info.h` 的 `VENUS_Y_STRIDE`/`VENUS_Y_SCANLINES`（或直接使用驱动回填的
  `bytesperline` / `reserved[0]`）取几何，而不是假设 128/32。
- 同一个几何假设会影响所有分辨率，不只 720p；本机 1080p 和 4K 也中招。
- 改完库后旧的 Chrome GPU 进程仍会用旧映射，必须重启（或只杀其 `--type=gpu-process`）。
- 只看 `vainfo`（只列 profile）或 `ffmpeg -f null -`（丢弃像素）会漏掉这个 bug；要看 MD5。
