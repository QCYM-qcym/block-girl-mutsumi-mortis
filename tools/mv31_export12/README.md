# Windows 原生启动实验

在 Windows x64 和 Python 3.11+ 下，从本仓库的已批准提交构建。复用 MV30 已核验的标准引擎与两份许可，另从 [Godot 4.7.2 官方发行页](https://github.com/godotengine/godot/releases/tag/4.7.2-stable) 取得标准版 `Godot_v4.7.2-stable_export_templates.tpz`。引擎、许可和 TPZ 的 SHA-256 固定在 export.py，脚本只取出 windows_release_x86_64.exe 到新目录，不安装系统模板。

```powershell
python -B tools/mv31_export12/export.py --cache E:/godot/tools/mv30-godot/4.7.2-stable --tpz E:/godot/qa/mv31-pack12-1798572613893/templates.tpz --commit 35c7e3c09b11ffc9012485ff6af114fecdced924 --output E:/godot/qa/mv31-pack12-new
python -B -m unittest discover -s tests/beta_sprint/mv31_pack12 -v
```

每次使用仓外全新路径。只有脚本成功退出且日志审查通过的 trial 目录供本地实验，其他目录含暂存源码和工具，不可分发。trial 中保留许可证和同名 EXE、PCK，双击 Mutsumi.exe。旧版 MV30 的 Play.cmd 在原独立包内继续使用。手动运行原生版使用 %APPDATA% 下按提交前 12 位区分的 MV31Trial_ 目录，同一提交的不同副本会共享这个试验存档。自动化验证在每个进程单独的临时 profile 中进行。

脚本只在 Git 快照副本中设定试验存档名、保留文本场景并生成预设，排除无尺寸的 SVG 符号源图集，保留实际图标。从美术清单删除 baseline_file 字段以去除绝对路径，保留机关状态合同。脚本以字节码导出，PCK 可提取，不能保证保密。entries.json 和 files.json 分别记录包内目录及产物摘要。审计覆盖明文 GDScript、常见工具和用户文件、JSON 清单及已知本地路径模式，不代替完整隐私和资产授权审查。

默认入口用原生 Release EXE 执行 90 帧无图形冷启动。官方模板禁用场景覆盖，逐关 15 帧运行和外部 probe.gd 由同版本编辑器挂载相同 PCK，检查目录、五张地图烘焙和媒体加载。检查各阶段同名 .json、.stdout 和 .stderr。十关跑通不代表存档流程或图形驱动通过。当前基线前四关单场景退出有 ObjectDB 警告。正式采用前仍需人工双击、图形和完整流程验收。未签名，未发布。


## MV38 许可核验

示例 SHA 已含 00 提供的 docs/beta-sprint/mv38/FONT-CREDITS.txt。实际导出请选择含该文件的集成提交，原有两份 OFL 保留。缺少独立署名的旧包无法通过当前封装检查。

tools/mv31_export12/notices.json 登记项目声明源路径和摘要，目标为 licenses 下同名文件。Lucide 对应 glyphs.gd，两份 OFL 和独立署名对应两份 TTF，音频说明对应 18 个 exports WAV，另 14 个 P01 WAV 沿用项目 manifest 的 CC0 声明。Godot 两份许可由引擎缓存提供并加 Godot- 前缀。导出前核对这 35 项资产及声明，遇到同名、大小写冲突、摘要不符或未登记的字体和音频时停止。更新依赖时同步复核声明与摘要，不要直接按新输入自动刷新。此清单不判断授权效力。

封装和复核使用 CLI 的 build / verify 或 checked_payload 入口，重新比对固定许可摘要及可信 entries.json 中的受管资源路径。底层 payload 只做收据及文件读取检查。运行 python -B -m unittest discover -s tests/beta_sprint/mv38_pack12 -v 验证新增限制。
