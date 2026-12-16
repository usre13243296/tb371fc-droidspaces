# 事故记录：Dolphin 右键菜单卡死 1–2 分钟（Ark / Kerfuffle / QProcess）

[← 返回 README](../../README.md) · [FAQ](../getting-started/faq.md) · [兼容性](../reference/compatibility.md)

日期：2026-12-15
环境：TB371FC（ZUI 16.0.474 / Android 14），内核 `4.19.325-perf+`（Droidspaces 适配版），
Debian 13 trixie，Plasma 6.3.6（Wayland / Anland），Qt 6.8.2，Ark `4:25.04.3-1`，
Dolphin `4:25.04.3-1`。
状态：**已定位、已修复**（直接修 `libarchiveHasLzo()`，恢复 Ark 的压缩/解压右键）。

## 症状

- Dolphin 中右键文件、侧栏或空白处，菜单不出来，进程像卡死 1–2 分钟；
- 桌面空白处右键可以正常弹菜单；
- 卡住时鼠标可能显示 KWin 的忙碌/转圈光标（窗口无响应时的跟随提示）；
- 与用蓝牙鼠标还是触屏无关：用 uinput 虚拟鼠标注入真实 `BTN_RIGHT` 可稳定复现。

## 根因

Ark 为 Dolphin 提供两个 KFileItemAction 插件：

```
/usr/lib/aarch64-linux-gnu/qt6/plugins/kf6/kfileitemaction/compressfileitemaction.so
/usr/lib/aarch64-linux-gnu/qt6/plugins/kf6/kfileitemaction/extractfileitemaction.so
```

Dolphin 右键时加载它们，它们调用 `Kerfuffle::PluginManager::supportedMimeTypes()`
（或 `preferredPluginsFor()`），首次调用会执行：

```cpp
static bool s_libarchiveHasLzo = libarchiveHasLzo();
```

`libarchiveHasLzo()` 的实现（Ark 25.04.3）：

```cpp
QProcess dependencyTool;
dependencyTool.setProgram("ldd");
dependencyTool.setArguments({ pluginPath });
dependencyTool.start();
dependencyTool.waitForFinished();          // 默认 30 s 超时
// ... 第二次同样启动 ldd 并 waitForFinished()
```

它本意是检查 libarchive 是否链接了 liblzo。但在本机：

1. `ldd` 几乎立即退出，**变成僵尸进程（`Z`）**，父进程是 Dolphin；
2. Dolphin 的 QProcess 在 `waitForFinished()` 里 `ppoll` 一个 QProcess 轮询数组：
   stdin/stdout/stderr 均为 `-1`，只有第 4 项 `forkfd = 41` 有效；
3. fd 41/42 是 Qt `forkfd` 回退实现创建的一对 pipe。该 pipe 的写端本应由 forkfd 的
   `SIGCHLD` 处理函数在子进程退出时写入；但 Dolphin 进程的 `SigCgt` 里**没有 SIGCHLD**
   （`SigCgt: 00000001000004e8`，bit16 = 0）；
4. 所以 pipe 永远不可读，`waitForFinished()` 只能等 30 s 超时；`QProcess` 析构时还会再等一轮，
   右键菜单因此被阻塞约 1–2 分钟。

GDB 栈（Dolphin 主线程，卡住时）：

```
QProcess::waitForFinished(int)
Kerfuffle::PluginManager::libarchiveHasLzo()
Kerfuffle::PluginManager::supportedMimeTypes(...)      # 或 filterBy / preferredPluginsFor
compressfileitemaction.so / extractfileitemaction.so
```

现场进程（节选）：

```
2494 dolphin
2613 2494 Z ldd
```

`plasmashell` 中也观察到过 `Z` 状态的 `ldd` 子进程（PID 658），说明 Plasma 在某种
文件项动作路径上也会触发同一段 Kerfuffle 代码。

## 为什么不是改过的内核

逐项实测（容器内）：

| 检查 | 结果 |
|---|---|
| 安装 `SIGCHLD` handler（`sa_handler` 与 `SA_SIGINFO` 两种都测） | `sigaction` 返回 0，`SigCgt` 出现 `0x10000`，子进程退出能收到信号 |
| `pidfd_open` + `poll(pidfd)` | 可用；子进程退出时 poll 正常唤醒 |
| `waitid(P_PIDFD, ...)` / `clone(CLONE_PIDFD)` | 返回 `EINVAL`（内核不支持 P_PIDFD/CLONE_PIDFD，Qt 应走普通 fork/SIGCHLD 回退） |
| 内核日志（dmesg） | 无 hung task、无 DRM/input 异常；`ctn730` 相关修复仍在 |

结论：内核信号投递与 pidfd 通知能力正常；问题在**用户态 Qt 6.8.2 的 QProcess/forkfd
在本环境中没有安装/保留了它的 SIGCHLD 处理函数**，使 `forkfd` 的退出 pipe 没人写。
本机 libarchive 的依赖里也没有 liblzo（`ldd libarchive.so.13` 无 lzo），所以
`libarchiveHasLzo()` 的正确答案本来就是 `false`。

## 修复（直接修根因函数，不用替代菜单）

把 `Kerfuffle::PluginManager::libarchiveHasLzo()` 改为直接返回 `false`，从而消除
`ldd` 子进程和同步等待；Ark 的压缩/解压插件保持原样启用。

- 库：`/usr/lib/aarch64-linux-gnu/libkerfuffle.so.25.04.3`（Ark 4:25.04.3-1）
- 函数：`Kerfuffle::PluginManager::libarchiveHasLzo()`，虚拟地址/文件偏移 `0x81ee8`
- 原开头（8 字节）：`3f 23 03 d5 ff 43 05 d1`（`paciasp; sub sp, sp, #0x150`）
- 补丁（8 字节）：`00 00 80 52 c0 03 5f d6`（`mov w0, #0; ret`）
- 原文件 SHA-256：`9ce3342b25b70a61d0d6b2f5356ea176de129623a2af0aa5a25c63eb2cb0e07a`

脚本：**[scripts/tb371fc-fix-ark-lzo.py](../../scripts/tb371fc-fix-ark-lzo.py)**

```bash
# 在 Debian 容器内以 root 运行
python3 tb371fc-fix-ark-lzo.py status
python3 tb371fc-fix-ark-lzo.py apply
# 重启 Dolphin（或注销重登）
pkill -x dolphin
```

脚本行为：

1. 校验 `libkerfuffle.so.25.04.3` 的 SHA-256，非已知版本直接拒绝，避免升级后被误改；
2. 把原文件备份到 `/var/lib/tb371fc-fixes/libkerfuffle.so.25.04.3.orig`；
3. 在 `0x81ee8` 写入 8 字节补丁并回读验证；
4. 把 `compressfileitemaction.so.disabled` / `extractfileitemaction.so.disabled`
   （如果存在）恢复为 `.so`；
5. `revert` 可从备份恢复；`status` 查看当前状态。

本次已在设备上执行 `apply`：

```
state   : patched
plugin  : compressfileitemaction.so: live=True
plugin  : extractfileitemaction.so: live=True
sha256  : 3d22ad59d8728c0b0dca6d035ba132ccb75c6a8bbb17f6788cfd97cce27e3bd5
```

## 验证（实测）

- 重启 Dolphin 后，对文件右键：菜单**立即弹出**；
- 菜单中 **“压缩”** 子菜单（Ark compress plugin）与 **“解压”** 子菜单（Ark extract plugin）均出现；
- 右键事件期间不再出现 `ldd` 子进程/僵尸；
- 桌面空白右键仍正常。

## 取舍与升级注意

- Ark 不再通过 `ldd` 探测 LZO 支持，固定按“无 LZO”处理。本机 libarchive 本来就没链接
  liblzo，因此语义正确；只影响 `application/x-tzo` 这类需要 lzop 的 MIME 判断。
- 修改系统库后 `dpkg -V` 会报告 `libkerfuffle` 校验差异，属预期。
- APT 升级若覆盖了 `libkerfuffle.so.25.04.3`：重新运行脚本即可——同版本会重新打补丁；
  如果 Ark 升到新版本，脚本会因 SHA 不匹配而拒绝，需要重新定位函数偏移并更新脚本常量
  （方法见 [桌面卡死调试方法论](../methodology/debug-desktop.md)）。
- 调试期间临时用过的 Dolphin service menu 替代方案已移除；不需要绕开 Ark 的功能。
- 旧版（只禁用插件）不再作为推荐做法。

## 最小复现/取证步骤

```bash
# 1) 找进程和栈（卡住时）
gdb -q -batch -ex "set pagination off" -ex "thread 1" -ex "bt 12" -p "$(pgrep -x dolphin)" | tail -18
# 2) 看子进程是否僵尸
ps -o pid,ppid,stat,etime,comm --ppid "$(pgrep -x dolphin)"
# 3) 找补丁地址
gdb -q -batch -ex "info functions libarchiveHasLzo" \
  /usr/lib/aarch64-linux-gnu/libkerfuffle.so.25.04.3
# 4) 确认 libarchive 是否真的链接 lzo（没有则返回 false 合理）
ldd /usr/lib/aarch64-linux-gnu/libarchive.so.13 | grep -i lzo || echo "no liblzo"
```

完整的分层定位方法见 [桌面卡死调试方法论](../methodology/debug-desktop.md)。
