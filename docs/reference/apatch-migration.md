# Root 迁移记录：Magisk → KernelSU（失败）→ APatch（2026-12-15）

> 这是一份**历史决策与验证记录**，解释为什么 v1.1 改用 APatch。当前安装步骤请看
> [APatch Root 指南](../getting-started/root-apatch.md)；下载与文件校验看
> [安装与刷写](../getting-started/install.md)。

## 为什么选 APatch，而不是 KernelSU

- 社区内核树 `smith-dog/kernel-tb371fc` 的 **v2.3（2026-12-13）已放弃 KernelSU**：
  backslashxx 的 KernelSU fork 仓库 404（停止维护），上游 tiann/KernelSU 自 v1.0 起不再支持非 GKI 内核。
  项目把 Root 改为 **APatch / KernelPatch**，并发布了纯内核镜像与 APatch 修补示例。
- 我实际验证：用该树 v2.2 的 `CONFIG_KSU=m` 内核（含我们自己的编译版）与项目自带 kspatched 镜像
  分别启动，`ksu.ko` 都能加载（`/proc/modules` 有 `ksu`，管理器显示"工作中"），但 **`ksud` 用户态
  自举始终没发生**（无 `ksud` 进程、无 su），连项目自己的 kspatched 镜像也一样 → KernelSU 这条路
  在本机不可用。
- APatch 一次成功：KernelPatch 直接嵌入内核 Image，不依赖 init.rc 注入链路。

## 最终状态

| 项目 | 值 |
|---|---|
| Root 方案 | **APatch 11307 + KernelPatch 0.14.0**（Full：内核补丁 + 系统补丁） |
| 内核 | **我们自己的 `4.19.325-perf+` Image**（variant D：ctn730 关闭、NF_TABLES/XT MASQ/CGROUP_NET_PRIO），未采用项目 t105 内核 |
| 内核镜像哈希 | `boot-APatch-4.19.325.img` sha256 `16f8aa0f…` |
| 超级密钥 | 临时：`droidspaces123`（哈希嵌入镜像，可在 APatch 设置里修改） |
| 管理器 | `me.bmax.apatch`（APatch 11307） |
| 已卸载 | Magisk（com.topjohnwu.magisk）、KernelSU 管理器（me.weishu.kernelsu） |
| magisk 域 su | `su -c id` → uid=0，context `u:r:magisk:s0`，SELinux Enforcing |
| Droidspaces | 模块 post-fs-data/service 由 APatch 执行，daemon 正常自启（PID 735） |
| Anland | 桌面正常渲染；0 条 avc、0 次 onPause、su 正常 |

## 具体改动

1. **APatch boot 镜像** = 我们的纯内核 boot（kernel = `Image-penoff-4.19.325`，ramdisk = 从设备备份还原的
   原厂 ramdisk，DTB 尾 = 设备原厂）再用 `kptools` 打 KernelPatch：
   ```
   kptools -p -i boot-pure.img -k kpimg -S droidspaces123 -o boot-apatch.img
   ```
   kpimg/kptools 来自 APatch 11307 APK（assets/kpimg、lib/arm64-v8a/libkptools.so）。
2. **APatch 超级用户授权**（`/data/adb/ap/package_config`）：
   ```
   pkg,exclude,allow,uid,to_uid,sctx
   com.anland.consumer,0,1,10277,0,u:r:magisk:s0
   com.droidspaces.app,0,1,10275,0,u:r:magisk:s0
   ```
   - sctx 选 `u:r:magisk:s0`：实测若用默认的 `u:r:untrusted_app:s0`，Anland 的 root 助手
     （`AnlandFdHelper`）连 `stat()` 目标 socket 都被 SELinux 拒绝（报 "Socket Not Found"）；
     用 magisk 上下文（宽松）后助手能正常访问 `/data/local/Droidspaces/Net/`。
3. **APatch SELinux 规则模块** `/data/adb/modules/anland-apatch-sock/`：
   ```
   allow untrusted_app magisk unix_stream_socket { read write }
   ```
   APatch 的 `apd` 会在 post-fs-data 加载模块 `sepolicy.rule`（已确认 droidspaces 模块的规则生效）。
   作用：su 助手在 magisk 域创建的 socketpair 能被 App（untrusted_app）读写。

## 回滚到 Magisk

1. `fastboot flash boot_b images/boot-nopen-variantD.img`（我们的内核 + Magisk 27 ramdisk）；
2. 重新安装 `/sdcard/Download/Magisk27.0.apk`（数据仍在 `/data/adb/magisk`）；
3. 如需 Anland 在 Magisk 下正常，重新装回 `anland-magisk-sock` 模块并加入
   `allow untrusted_app magisk unix_stream_socket { read write }` 规则；背景见
   [手写笔事故记录](../troubleshooting/pen-suspend.md) 与 [Root 指南](../getting-started/root-apatch.md#4-备选magisk-路线v10-legacy)。

## 遗留事项

- 原 Magisk 模块 `zygisk_lsposed` 依赖 Zygisk，APatch 没有 Zygisk，**LSPosed 将不再工作**；
  需要装 ZygiskNext（KernelPatch 的 Zygisk 实现）或迁移 LSPosed 到兼容方案。
- `busybox-ndk` 模块仍可被 APatch 加载（未逐个验证）。
- `/data/adb/magisk` 旧目录未删（无害）。
- 超级密钥 `droidspaces123` 是临时值，建议在 APatch App 里改掉。
