# 方法论：容器 Linux 桌面“右键/菜单卡死”的分层定位

[← 返回 README](../../README.md) · [视频 VA-API 方法论](video-vaapi.md) · [兼容性](../reference/compatibility.md)

> 适用场景：Android 平板/手机上的 Droidspaces / 容器 Linux 桌面（Anland、Wayland/X11、KDE 等），
> 表现为右键无反应、菜单卡顿、窗口假死、光标转圈。以本仓库 2026-12-15 的
> “Dolphin 右键卡 1–2 分钟 → Ark `libarchiveHasLzo()`”事故为样例。
>
> 视频硬解绿屏/花屏的 NV12 几何定位另见 [视频 VA-API 方法论](video-vaapi.md)
> 与 [视频绿屏事故记录](../troubleshooting/video-green-screen.md)。

## 0. 原则

1. **先分层，后猜测**：输入层（Android/Anland/uinput）→ 合成器（KWin）→ 应用（Dolphin/Plasma）→
   插件 → 外部命令 → 内核/驱动。一次只验证一层。
2. **先拿到可复现触发 + 可抓取的现场**，再改系统。
3. **症状不是结论**：“改了内核”“suspend 后恢复”“鼠标闪烁”都只是线索，要在对应层用数据确认。
4. **优先修根因；规避方案必须可回滚**，并记录取舍。

## 1. 先建立检查通道

```bash
adb devices -l
adb shell 'su -c id'          # 需要 root
adb shell 'su -c "cat /data/local/Droidspaces/Pids/debian.pid"'
# 容器内执行命令（注意 droidspaces 的参数顺序）
adb shell "su -c '/data/local/Droidspaces/bin/droidspaces -n debian run -- /bin/bash -c \"id; uname -a\"'"
```

要点：

- `ps` 在 Android 主机侧看到的 PID 与容器内 PID 可能不同（PID namespace）；**在容器内用
  `droidspaces -n debian run -- ...` 看容器内 PID**，不要混用。
- 容器里可能没有编译器，但有 `python3`、`gdb`、`gdb` 符号；需要的小工具可在开发机用
  `aarch64-linux-gnu-gcc -static` 编译后 push 到 `/data/local/tmp`。
- 从容器拷二进制/库用 `adb pull` 前先 `cp` 到 `/data/local/tmp` 并 `chmod 644`；
  不要用 PowerShell 文本重定向抓二进制（会损坏/截断）。

## 2. 分层模型与快速判层

```
Android 输入 / uinput
        ↓
Anland（显示/输入转发）──→ Wayland compositor（KWin）
                                  ↓
                       应用：Dolphin / plasmashell / ...
                                  ↓
                       插件（KFileItemAction 等）→ 外部命令（ldd、7z、...）
                                  ↓
                            内核（DRM/input/信号）
```

快速判层实验：

| 实验 | 说明 |
|---|---|
| 桌面空白右键 vs 应用内右键 | 只有应用内坏 → 应用/插件；两者都坏 → 合成器/输入/全局 |
| 外接鼠标 vs 触屏 vs 虚拟鼠标 `BTN_RIGHT` | 所有指针来源都复现 → 不是某一硬件/驱动；只某一种 → 输入层 |
| `Shift+F10`/键盘菜单 vs 鼠标右键 | 键盘菜单正常而鼠标坏 → 输入；都坏 → 菜单逻辑 |
| 同一应用新建用户/新进程 | 新进程正常 → 进程内状态或首次初始化问题 |
| 卡住时 `gdb` 栈 | **最值钱的一步**：主线程阻塞在哪个函数一目了然 |

## 3. 输入隔离：uinput 虚拟鼠标（强烈推荐）

不要只靠手点：用 uinput 生成真实鼠标事件，可重复、无人值守，还能排除 Anland 触控/手写笔
的干扰。

- 源码：[scripts/uinput_mouse.c](../../scripts/uinput_mouse.c)
- 编译（开发机 WSL，静态链接）：

```bash
aarch64-linux-gnu-gcc -static -O2 -o uinput_mouse scripts/uinput_mouse.c
adb push uinput_mouse /data/local/tmp/uinput_mouse
adb shell 'su -c "chmod 755 /data/local/tmp/uinput_mouse"'
# 参数: x y hold_seconds do_click(1) button(1=右键 2=左键)
adb shell "su -c 'nohup /data/local/tmp/uinput_mouse 1900 1200 10 1 1 >/data/local/tmp/uinput.log 2>&1 &'"
```

- `getevent -pl | grep "Anland Test Mouse"` 可确认设备枚举成功；
- 测试结束确认设备/进程已消失，避免残留虚拟鼠标。

> 若注入的真实 `BTN_RIGHT` 和行为问题一致，就可排除触屏/手写笔/Anland 手指轨迹假设，
> 把注意力放到桌面应用本身。

## 4. 卡住时的“五件套”

```bash
# 1) 截图（看 UI 状态、有没有弹窗、是否忙碌光标）
adb exec-out screencap -p > screen.png
# 2) 容器内进程树/状态/WCHAN
droidspaces -n debian run -- /bin/bash -c \
  'ps -eo pid,ppid,stat,wchan:24,pcpu,etime,comm,args --forest | grep -E "dolphin|kwin|plasmashell|ldd"'
# 3) 父进程的子孙（僵尸 ldd 往往在这里）
droidspaces -n debian run -- /bin/bash -c 'ps -o pid,ppid,stat,etime,comm,args --ppid <PID>'
# 4) GDB 主线程栈（阻塞函数）
droidspaces -n debian run -- /bin/bash -c \
  'gdb -q -batch -ex "set pagination off" -ex "thread 1" -ex "bt 15" -p <PID>'
# 5) 日志/内核日志
droidspaces -n debian run -- /bin/bash -c 'journalctl -b --since "-2 min" --no-pager | tail -40'
adb shell "su -c 'dmesg | tail -80'"
```

判读：

- 进程 `D` 状态 + kernel stack 等 → 内核/驱动/IO；继续看 `dmesg`、挂载、块设备。
- 进程 `S` 状态、停在 `poll/ppoll` 但 GDB 栈是某个库的 `waitForFinished/exec/waitpid` →
  用户态阻塞调用；**不要被“内核被改过”带偏**。
- 卡住时出现 `Z` 子进程（如 `ldd`）而父进程还在等 → 子进程退出通知/回收链路问题。
- 只有系统日志没有报错不代表没事：同步阻塞常常一条日志都没有。

## 5. 内核假设怎么证伪

如果涉及“子进程退出/等待”类问题，可直接验证内核信号/进程通知能力（容器内，root）：

```c
/* 最小验证：安装 SIGCHLD handler，fork 后看是否被调用 */
struct sigaction sa = {0};
sa.sa_sigaction = handler;                 // handler(int, siginfo_t*, void*)
sa.sa_flags = SA_NOCLDSTOP | SA_SIGINFO;
sigaction(SIGCHLD, &sa, NULL);
fork();                                    // 子进程 _exit(0)
// 读取 /proc/self/status 的 SigCgt，应出现 0x10000
```

并检查：

- `pidfd_open(pid, 0)` + `poll(pidfd)` 在子进程退出时是否唤醒；
- `waitid(P_PIDFD, ...)` / `clone(CLONE_PIDFD)` 是否支持（本机 `4.19.325` 返回 `EINVAL`，
  但 `pidfd_open` 存在——两者不是一回事）；
- `SIGCHLD` 是否被 block/ignore（`/proc/<pid>/status` 的 `SigBlk` / `SigIgn`）。

如果内核测试通过，而应用进程 `SigCgt` 里却没有期望的 handler，就要去查用户态库/框架
（如 Qt 的 `forkfd`、插件代码），而不是继续怀疑内核。

## 6. 本次案例的定位路径（可复用）

1. adb/root 连接 → 找到容器 `debian` 的 PID → 确认 KWin/Wayland + Plasma + Dolphin；
2. 无外接鼠标也能测试：uinput 注入真实 `BTN_RIGHT`；发现桌面空白处正常、Dolphin 异常；
3. 卡住时 GDB：`QProcess::waitForFinished()` ← `Kerfuffle::PluginManager::libarchiveHasLzo()`
   ← `supportedMimeTypes` ← `compressfileitemaction.so`；随后对**文件**右键又复现
   `extractfileitemaction.so` 的同一调用链（`filterBy` → `preferredPluginsFor`）；
4. `ps --ppid`：`ldd` 子进程为 `Z`；QProcess 的 poll 数组中只剩 forkfd pipe；
5. 读 `/proc/<dolphin>/status`：`SigCgt` 无 SIGCHLD；因此 forkfd 的退出 pipe 永远没人写；
6. 内核侧验证 SIGCHLD、pidfd 都正常 → 判断是用户态 Qt/Ark 链路；
7. 看 Ark 源码：`libarchiveHasLzo()` 同步跑 `ldd` 只为判断 libarchive 是否链接 liblzo；
   `ldd libarchive.so.13` 实际无 lzo → 正确值就是 `false`；
8. 定位函数地址：`gdb -q -batch -ex "info functions libarchiveHasLzo" libkerfuffle.so.25.04.3`
   → `0x81ee8`；`objdump` 确认 `paciasp; sub sp,sp,#0x150` 开头；
9. 写幂等补丁脚本（SHA 校验 + 备份 + 写 8 字节 `mov w0,#0; ret` + 回读验证 + `revert`），
   先在本地副本验证字节，再在设备上应用；
10. 重启 Dolphin 验证：右键立即出菜单、出现“压缩/解压”子菜单、无 `ldd` 子进程。

补丁脚本（见 [scripts/tb371fc-fix-ark-lzo.py](../../scripts/tb371fc-fix-ark-lzo.py)）的关键是
**只改已知版本的一个函数**，不重新编译、不碰内核、不替换功能。

## 7. 什么时候该改哪里

| 证据 | 处理 |
|---|---|
| `gdb` 指向第三方插件的同步 `QProcess::waitForFinished`，且子进程已退 | 优先改插件/库中这次“不必要的同步探测”，让函数走无子进程的快路径 |
| 内核信号/进程通知测试失败 | 才考虑内核/驱动；记录 `uname`、配置、复现最小 C 程序 |
| 只有某个输入设备触发 | 查输入驱动 / `libinput debug-events` / udev |
| 卡在 `D` 状态且 `dmesg` 有 GPU/IO 错 | 查 DRM/GPU/存储；suspend/resume 变化可作为线索但需日志证据 |

修改系统库/插件前：备份原文件、记录 SHA-256、脚本必须能在升级后**拒绝误改**并提供回滚。

## 8. 补丁更新/移植

如果 Ark 升级：`libarchiveHasLzo()` 的偏移和文件哈希都会变。流程：

```bash
# 找新函数地址
gdb -q -batch -ex "info functions libarchiveHasLzo" \
  /usr/lib/aarch64-linux-gnu/libkerfuffle.so.25.04.3
# 反汇编确认开头（预期 paciasp / sub sp,...；aarch64 下常见）
aarch64-linux-gnu-objdump -d --start-address=0x<地址> --stop-address=0x<地址+0x40> libkerfuffle.so.*
# 确认偏移=虚拟地址（通常首个 PT_LOAD 的 vaddr=offset=0）
aarch64-linux-gnu-readelf -l libkerfuffle.so.* | grep LOAD
# 更新脚本中的 OFFSET、EXPECTED_SHA256、ORIGINAL_PROLOGUE 后再 apply
```

改动后务必在设备上专门验证“右键 -> 菜单 -> 压缩/解压”整条路径。

## 9. 难度评价

**中等偏高**，但可工程化：

- 难点不在打补丁，而在**定位**：症状容易被误判成输入驱动/改过的内核，实际需要
  uinput 隔离 + GDB 栈 + 子进程/僵尸 + Qt `QProcess`/forkfd 知识组合；
- 没有 root/GDB/容器 exec 通道时很难；本文这套工具链在约 30–60 分钟内可以定位到函数级；
- 找到 `libarchiveHasLzo()` 后修复很干净：一个 8 字节补丁 + 脚本 + 回滚。

## 10. 常见坑

- 只看 `journalctl` 就下结论：同步阻塞常常没有日志；
- 用 Android 主机的 PID 去 kill/attach 容器内进程；
- 用 PowerShell 文本重定向保存二进制导致库文件损坏；
- 只禁用 `compressfileitemaction.so`：右键**文件**仍会被 `extractfileitemaction.so`
  的同一 `libarchiveHasLzo()` 卡住；
- 以为换一套 service menu 就完成：那只是替代功能，ARK 的“压缩/解压”菜单仍不可用；
- 打完补丁不重启 Dolphin：旧进程仍映射旧库；
- 升级包覆盖后不重打补丁：脚本要能通过 SHA 自动识别并提示。
