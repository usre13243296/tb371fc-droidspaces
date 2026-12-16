# 参与贡献

感谢你愿意改进 TB371FC Droidspaces Kernel。这个项目面向一台具体设备、一个具体固件，所以**可复现的证据比“我这边也能用”更有价值**。

先读 [README](README.md)、[兼容性矩阵](docs/reference/compatibility.md) 和 [FAQ](docs/getting-started/faq.md)。

## 最有用的贡献

1. **可复现的兼容性报告**：型号 TB371FC、完整固件版本串、`uname -r`、Root 方案与版本、当前槽位、操作步骤、实际/预期结果、脱敏后的日志。
2. **新的真机验证**：例如相机实拍、USB-OTG、长时间音频、深度睡眠唤醒、systemd 发行版或 Docker/Podman；请说明是哪个镜像/版本。
3. **文档纠错**：命令跑不通、链接失效、步骤自相矛盾、把“未验证”写成“支持”，都欢迎提 Issue 或 PR。
4. **范围明确的修复**：脚本/补丁修复请附最小复现步骤和验证结果；涉及内核、ramdisk、SELinux 或安全机制的改动要先说明取舍。

## 提交 Issue 前

- 先搜索已有 Issue，避免重复；确认已读过适用的安装/排障文档。
- 使用 Issue 表单填写环境与复现步骤。**不要上传**：个人 `boot` 备份中的私有数据、序列号、IMEI、账号、token、真实超级密钥。只贴必要日志。
- 如果是安全问题（例如密钥泄漏、权限绕过、脚本危险行为），不要公开贴利用细节；按 [SECURITY](SECURITY.md) 处理。

## 提交 Pull Request

- 一个 PR 聚焦一件事，说明**改了什么、为什么、怎么验证**。
- 命令/脚本改动：运行语法检查；能本地模拟的给出输出。涉及真机的结果，写清设备/固件/版本。
- 修改安装步骤或文件路径时，同步检查：`README.md`、`README.en.md`、`docs/README.md`、`CHANGELOG.md`、`site/` 对应页面、`site/llms-full.txt`。
- 保留 v1.0 Magisk 的 legacy 说明与历史事故记录，不要把它们改写成当前推荐方案。
- 不要提交 96 MiB 的 boot 镜像、`backup/` 下的个人备份、下载的 APK 或内核构建产物；发布资产走 Releases。
- 文档去口语化、结论先行，新增事实要给出来源或验证记录。

## 本地检查

仓库根目录运行（需要 Python 3.10+）：

```bash
python3 scripts/check-docs.py
```

如果该脚本尚未随你的分支提供，至少检查 Markdown 相对链接、`site/` 内链、`sitemap.xml`、JSON-LD 与脚本语法。CI 通过不代表已经做过真机验证；真机结果请在 PR 里单独说明。

## 许可与来源

内核为 GPL-2.0，详情见 [NOTICE](docs/reference/notice.md)。提交代码/文档即表示你同意按仓库现有对应部分的许可与来源约定分发；不要提交来源不明或不允许再分发的厂商文件。
