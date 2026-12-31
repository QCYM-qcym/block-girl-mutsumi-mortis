# 方块少女 · 双世界 Windows 试玩交接

2026-12-31 · 00 集成 · MV87 · 内部试玩

## 试玩入口

打开 [本机试玩目录](file:///E:/godot/beta-sprint-builds/Mutsumi_Dual_Worlds_20261231_01/) 中的 `Mutsumi-Win64/Mutsumi.exe`。换电脑时完整解压 `Mutsumi-Win64.zip`，保留相邻的 PCK 和许可文件。无需另装引擎。

用 WASD 或方向键移动，Q/E 转向，空格切换世界，R 重置，Esc 暂停。第二章按屏幕提示操作，情境或加强提示下可按 H。暂停后继续保留位置，从主菜单继续则回到最近关卡起点。

存档位于 `%APPDATA%\MV31Trial_ca9b80c7d70c\mutsumi_veilshift\beta_progress.json`。同一用户的本版副本共享进度，与[昨日版本](../mv30/WINDOW_02.md)分开。首次体验请使用独立 Windows 用户或隔离配置，保留原存档。

## 版本与变化

`feat/spatial-formal-chapter-01` 从 `b90cff71155519c512a0c83b149800dec9a4df35` 合入预验 `0bd58034459093147bc12fd954f9180f9ee753bd`。打包源码 `ca9b80c7d70cf1ad6f1595fc29802f56488cff4b` 与预验树相同，已核对 origin。后续文档提交不影响包身份。

| Godot 4.7.2 · Windows x64 | SHA-256 |
| --- | --- |
| ZIP | `0b9bbf5ba458b70d4ea1c288896cc55fb2774b2d62be6fce9421f7e6ff38ff46` |
| EXE | `d34d36f3be1a6c49c56525ae86469b92e4f417ddf0b43cf00dd80c385c4b0562` |
| PCK | `5f164ed842895af0d5b0343d5562c6d61284255a6bda39d6e1d71d47b790a3db` |

菜单角色增加视线和侧倾细节，表里世界的材质、远景、机关与落脚反馈同步变化。改善转向、受阻和落地动效，调整音乐交接和按钮声，暂停时按需调整画面以避开角色。保留 L01–L05、S01–S05 的原谜题与存档规则。未接入 L06，未替换冻结母版或 A2 候选。

## 自动验收

证据根目录为本机 `E:/godot/qa/`。图形测试使用私有桌面和隔离配置。各行独立计数。

| 对象 | 观察 | 证据 |
| --- | --- | --- |
| 封装 | ZIP 12 项校验、中文路径解压，导入与导出标准错误为空 | `mv87-00-final01/verify.log`、`native/origin.json`（同目录下） |
| 交付 EXE 副本 | 960×720 OpenGL，1280×720 与 1920×1080 D3D12。各 150 帧载入 Shell 后正常退出，仅覆盖启动 | `mv87-00-final01/published/result.json`、`mv87-00-final01/native-matrix/` |
| 编辑器挂载同哈希 PCK | 新游戏 150、继续 95、冷启动 37 项通过。十关完成并解锁，冷启动恢复 S05 起点 | `mv32-quality03-00-mv87-01/`、`mv87-00-final01/receipt.log` |
| 交付 PCK 连击 | 960×720 与 900×700 合计 182 项、24 图。取消设置后连击仍暂停，恢复保留 (0,4)，主动返回再继续为 (0,5) | `mv50-qa08-published87/receipt.json` |
| 预验暂停构图 | 76 个暂停样本中角色遮挡从 28 降至 0。修改后记录标识父提交，已核对实测 Shell 与最终提交一致 | `mv84-ui07-stage25before/`、`mv84-ui07-stage25after/` |
| 预验音频 | Dummy 驱动十关串行 257 项通过，L05 转 S01 播放实例释放用时 712 毫秒。未实听扬声器 | `mv86-audio11-final01/analysis.json` |

## 留给 08

优先检查角色待机、转换世界的配色与声场、窄窗口暂停和跨章尾音。设置面板展开时仍可能遮挡角色。真人首玩、实体设备输入和扬声器听感均未验收。

限帧退出仍有 ObjectDB 警告。包扫描 `mv87-00-final01/privacy.log` 返回 3（REVIEW），九处匹配位于七处字体表及两处网格索引缓冲区，未确认个人信息。保留人工复核项，未宣称通过发布审查。
