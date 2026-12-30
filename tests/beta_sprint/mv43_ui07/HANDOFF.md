# MV43 · 07 设置页修复交接

基线 `5b377cd4a10b746f7f388b021d07f170966de565`，分支 `feat/mv43-ui07`。唯一生产改动是 `game/feel/ui/game_feel_ui.gd`。没有修改冻结控件、存档、Host 或关卡逻辑。00 合入此单提交时需保留其 `a438a1d100994095c0b818b2bfc3b7562c23bb70` 的章节说明和教程开关文字。

| MV42 复现路径 | 修复及复测结果 |
| --- | --- |
| 滚动时误调滑块 | 四个滑块实例关闭滚轮编辑。960×720 指针停在列表中心滚到底，应用后重开，音量仍为 100/100/100，提示强度为情境。核验了临时槽载荷与 SFX 总线。 |
| 手动滚动后编辑隐藏控件 | 保留鼠标选定的滚动位置。若焦点行被裁切，第一次编辑键仅找回整行，再按才编辑。检查向下滚动后的左键、拖滚动条回顶部后的空格。Tab 和 Esc 保持原行为。 |
| 全屏切回窗口 | 滚动区重排后再确保焦点可见。恢复到 960×720 时“全屏”带框显示，Esc 恢复已存全屏，另测鼠标取消和应用窗口模式。 |
| 开关焦点不明显 | 5 个开关在行内绘制 2 px 轮廓，跟随表里调色板和增强文字对比，保留 44 px 目标高度。行距缩到 14 px，900×700 到底时整行可见。960×720 操作提示行获焦与失焦的明显像素差从 0 变为 1583，阈值为任一 RGB 分量变化大于 30/255。 |
| 操作说明 | 三行明确 Tab、左右键或拖动、空格、Esc 和选中“应用”后按 Enter 保存。章节和保留教程说明由 00 的 Host 提供。组合验证确认三行操作加两行章节说明在四种尺寸均可读。 |

## 运行与证据

在分支根目录执行，重跑时使用未存在的输出目录。默认验证本提交，`--with-host` 在隔离项目副本读取上列 00 提交中的 Host 和第二章脚本。原工作树不变，分别记录 sources.json 与 tested.json。

```powershell
python -B tests/beta_sprint/mv43_ui07/run.py E:/godot/qa/mv43-ui07-owner-01 --cache-from E:/godot/worktrees/mv31-integration
python -B tests/beta_sprint/mv43_ui07/run.py E:/godot/qa/mv43-ui07-host-03 --cache-from E:/godot/worktrees/mv31-integration --with-host
```

Godot 4.7.2 stable ed1daf0bf，Windows D3D12 Forward+，Dummy 音频。仅在隔离桌面和独立 APPDATA 运行正式场景，复用 MV42 的临时槽相对名与 GUI 事件。表世界 960×720、1920×1080，里世界 900×700、1280×720。每轮输出 `checks/report.json`、`checks/process.json`、引擎日志和原尺寸 PNG。重点看 `900_input_hints.png`、`960_saved.png`、`960_recover.png`、`windowed_preview.png`。

初版检查在旧生产代码上记录 51 项断言失败，包含同一问题的多项检验。首轮组合检查因新增键码类型推断问题中止，已显式指定类型。之后加强鼠标切换的轮廓验证。`host-03` 组合回归 1397 项断言、53 张截图，失败为 0。干净提交版结果见仓库外的交接回执。没有在本轮重复游玩第二章或验证 H 的 Runtime 行为。未进行真人、正式发行包或实际扬声器验收，未单独捕获 stderr。
