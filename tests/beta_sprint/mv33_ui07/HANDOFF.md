# MV33 · 07 全章完成与重玩

本轮基于 `bd6a4b36d7ff8bbf44711cfab671a9cc10bee442`。00 可直接接入本提交，无需增加公共字段或迁移存档。

- `chapter_catalog.gd` 按正式目录的两个章节各五个不同 ID 逐一核对 `completed`。短目录、重复条目、历史存档里的多余 ID都不能凑齐十关。以后扩充章节时需同步更新 `CHAPTER_SIZES` 和对应测试。
- `menu_view.gd` 和 `chapter_progress.gd` 复用现有控件、调色板和动作。仅全通且位于终点时，结算页显示「旅程完成」、两章的 5 / 5、合计 10 / 10 和保存状态。无后续关卡时隐藏原禁用按钮。可回看、重玩、返回主菜单或重试保存。全通选关页在窗口缩放后保持当前焦点关卡可见。
- Shell 已在展示前合并本次通关，未传入首次通关标记。界面只表达现有进度。重玩末关仍显示完成状态，重玩其他关沿用「关卡完成」，重复游玩已通关的下一关时标为「重玩下一关」。不推测首次达成，不增加状态。主菜单、流程和存储合同保持原样。

## 复测

在 Windows 独立工作树中使用与基线资源匹配的导入缓存和已核验的 Godot 4.7.2。每条命令需指定一个全新的证据目录。

```powershell
python -B tests/beta_sprint/mv33_ui07/run.py E:/godot/qa/mv33-ui07-final-cases-01 cases
python -B tests/beta_sprint/mv33_ui07/run.py E:/godot/qa/mv33-ui07-final-campaign-01 campaign
python -B tests/beta_sprint/mv33_ui07/run.py E:/godot/qa/mv33-ui07-final-previous-01 previous
python -B tests/beta_sprint/mv33_ui07/run.py E:/godot/qa/mv33-ui07-final-navigation-01 navigation
```

`cases` 只构造视图数据，覆盖未全通、异常目录、重试保存、重玩与焦点边界。`previous` 和 `navigation` 运行前两批菜单回归。三个模式均为 headless。

`campaign` 在从未切换到前台的隔离桌面运行三个独立的 Forward+ 进程。使用临时用户目录和专用存档，从空进度开始，实际触发 Goal，冷启动核对落盘摘要和进度，再用引擎内键鼠事件检查回看、重玩末关及旧关、返回主菜单。覆盖 900×700、960×720、1280×720 和 1920×1080，包含结算后动态缩放。重点图为 `continue/goal.png`、`cold/replay_goal.png`、`cold/review.png` 和 `cold/older_replay.png`。

各阶段的 `process.json` 记录源码提交、命令、退出码和日志扫描结果，`report.json` 记录断言及相关截图摘要。独立 stderr 未单独采集。自动化测试只覆盖源码工作树，成包回归与人工验收留给集成阶段。

## 集成复查

结算时底层关卡已暂停。小窗口的场景提示可能被左栏遮住，暂停后调宽窗口时底图也可能保留原尺寸。请 00 在集成版复查场景层随窗口重排的行为。此处没有改动场景、HUD 或暂停逻辑。
