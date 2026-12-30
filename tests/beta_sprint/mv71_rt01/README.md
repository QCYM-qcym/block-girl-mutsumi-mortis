# MV71 · 01 Runtime 向 00 交接空间换界耗时

**换界的最后一帧在无图形输出时仍会停顿。** S05 的 12 次换界中，原生 Tween 结束到主机通知完成用了 255–292 ms，重置后中位数仍为 263 ms。相同关卡、相同输入、无场景监听的正式 Runtime 独立完成一次需 152 ms。优先排查完成时的规则复核和同步监听器内重复构建的空间快照。每帧读取提示只需约 0.006 ms。

基线 `9481b073054c69a2ea6638a6dea07cee261965a7`。改动仅在 `tests/beta_sprint/mv71_rt01/`，没有改生产脚本、关卡、规则、素材、项目设置或正式存档。Owner Local PASS，待 00 集成复验。

## 现场时序

两次独立进程按 S01→S03→S05 和逆序各测一轮。每轮各关 1 次进入后换界、5 次重置后换界。以下时间为各关全部 12 个样本的中位数，单位 ms。没有剔除慢帧。计时采用 `Time.get_ticks_usec()` 墙钟，固定模拟步长 1/60 秒，无帧率等待，不能据此推算显示帧率。

|真实 Shell 路径|S01|S03|S05|
|---|---:|---:|---:|
|请求返回，含准入、事件和 Tween 创建|67.68|86.15|174.33|
|Tween 中段帧间隔，先按次取中位|0.41|0.49|0.67|
|最后一次 process_frame 间隔|103.59|173.38|264.90|
|其中原生完成回调 finish|102.75|133.19|263.44|
|重置后 10 次的 finish|105.12|133.19|263.44|
|完成后同一帧的关卡结算|—|35.11|—|

请求发生在 Tween 播放前。末帧从前一个 `process_frame` 量到 Runtime 回到 IDLE 后的第一个 `process_frame`。在唯一的 Tween 步骤发出 `step_finished` 后，`spatial_lab.gd:230–237` 通过自然 `finished` 调用 `_finish_shift`，结束点是 `native_motion_completed`。下表把这段 finish 按实际同步信号顺序分开，各列中位数独立计算。

|finish 内连续区间|S01|S03|S05|
|---|---:|---:|---:|
|Runtime 完成与第一个 Host 监听器合计|77.84|99.50|191.95|
|空间音频桥|0.07|0.08|0.09|
|章节回调，含引导、HUD、取景、标记与 Goal|16.47|22.72|53.16|
|落脚、编号、氛围监听合计|0.07|0.07|0.08|
|机关标记重建 mechanism_accents|9.02|10.82|18.06|
|余下返回路径|0.06|0.07|0.07|

S03 从 `source` 直接到 `goal`。引擎延后发送 `level.completed`，`game/shell/game_shell.gd:155–169` 先暂停、更新进度并保存临时槽，再切换状态和展示结果。按 `state_changed(LEVEL_COMPLETE)` 分界，两段中位数分别为 13.14 和 21.72 ms。逆序轮首次 S03 出现 485.90 ms 的末帧，含 227.02 ms 完成和 256.19 ms 结算，其中前段 209.66 ms。采样覆盖暂停和进度处理，无法单独归因于磁盘。

## 独立复测与原因

下列计时来自相同前后状态的独立调用。它们与上表及彼此存在包含关系，不能累加为帧时间，也不能直接相减当作 Host 独占耗时。

|单独测量，ms|S01|S03|S05|
|---|---:|---:|---:|
|无场景订阅的 RuntimeFacade.finish_transition|57.54|75.28|152.44|
|Kernel.complete_global|57.71|73.94|152.27|
|Derived.snapshot|2.79|3.39|5.68|
|Safety.validate_state 换界前 / 后|2.73 / 2.76|3.46 / 3.33|5.69 / 5.74|
|Safety.validate_motion 换界|6.67|7.61|13.40|
|Kernel 内直接 Safety 调用估算|15.02|18.18|30.48|
|Goal.is_goal|6.47|7.63|13.18|
|章节 _refresh_guidance|6.36|10.41|35.80|
|其中 ContextGuide.describe 独测|6.41|7.85|13.13|
|F 边缘资格 / 其中落点轨迹 Safety|—|—|17.37 / 11.70|
|常态 get_hint_presentation / HUD.sync|0.005 / 0.009|0.005 / 0.010|0.006 / 0.010|
|H 展开处理 / 首次同步 HUD|6.37 / 0.49|已结算|13.93 / 0.57|

1. **规则复核。** `foundation/runtime/runtime_session.gd:119–132` 在提交前经 KernelPort 调用 `puzzle_rule_kernel.gd:42–56`。即使本次没有并发 MOVE，`transition_permission.gd:36–58` 仍从票据基态重放准入并核对 StateKey。按本次成功路径静态展开，外层和重放各执行一次 `_current`，目标执行一次状态检查和一次运动检查。每个样本用两倍起点 Safety 加终点 Safety 和运动 Safety 估算直接调用成本，不含 Goal 和提示中另做的 Safety。`safety_queries.gd:20–49,92` 对两端各建上下文，换界只核对跨层及几何一致性，未走翻滚或曲线扫掠。
2. **重复快照。** `puzzle_rule_kernel.gd:128–155,229–251` 校验映射、起点阴影和目标，随后遍历所有可走面。`derived_state_resolver.gd:39–63` 每次查光都执行一次完整 snapshot。`surface_geometry.gd:92–123` 重做关卡和状态校验，并解析所有立方体与锚点，状态校验还在 `contract_validation.gd:99–100` 调用关卡校验。按上述成功路径静态计数，单次完成至少涉及 11 + 可走面数次几何快照，两轮 _current 占 4 次，映射、起点光照及目标定位各 1 次，候选快照与 Safety 占 4 次。未将此计数当作引擎采样值。
3. **提交监听器。** 同一状态有五处 Goal 查询。主机的 `core_lab.gd:210–219` 触发 `spatial_lab.gd:320` 状态文案，主机再于第 262 行判定达标。章节的 `contextual_guide.gd:10` 和 `spatial_level.gd:100` 各查一次，最后 `mechanism_accents.gd:138` 再查。`goal_evaluator.gd:9–19` 每次都带快照和 Safety。隐藏的 status 仍由 `spatial_level.gd:235–237` 提取反馈，不能简单跳过更新。
4. **提示。** S05 换界后落在 `inner_source`，正式 `show_edge_key` 为真。`spatial_level.gd:191–217` 除一般引导外，还用 `FallPermission.evaluate` 验证 F 的 axis 2 以及安全轨迹，随后投影接触面。该资格检查发生在刷新时。常态读取和 HUD 同步各测 50 次取均值。默认提示强度下另调真实 `toggle_hint()` 开合并恢复，H 路径同样调用状态栏的 Goal。S03 已结算，未用 H，也未向系统发送按键。

### 同一落点的光照对照

用同一组已排序的可走面，交替先执行 A 或 B。A 逐面调用正式 `Derived.light`。B 只在测试中建一次正式 `Derived.snapshot`，定位各锚点和天体槽，仍调用同一 `LogicalLighting.query` 并深拷贝结果。每次比较所有字段和成功标志，36/36 完全一致。B 包含建快照和查找开销。

|关卡|可走面|A，ms|B，ms|同次 A−B 的中位数，ms|
|---|---:|---:|---:|---:|
|S01|4|11.51|2.96|8.24|
|S03|5|17.56|3.52|13.72|
|S05|9|52.72|6.36|45.78|

**给 00 的优先顺序**

- 先让 Runtime Owner 评估在一次候选校验内复用已验证的只读快照。保持原始遍历顺序、无效输入诊断、逐面照明结论、授权重放、并发和 Safety。上述差值只覆盖三个合法落点的查询对照，不能作为优化后整帧收益。
- 再核对同一次提交的 Goal 能否供引导和视觉共同读取。隔离 session、run、generation 和 commit，重置、卸载、重入全部失效。保留主机反馈、目标通知顺序和 S05 的真实 F 资格。不要用旧结果预测下一步。
- 复验先跑同脚本对比 `finish`、`chapter`、`bare_finish`、StateKey 和提交计数。若接线变化，先复核脚本的监听器顺序断言。再由 00/08 重跑 [MV70 图形测量](../mv70_qa08/REVIEW.md)。该报告基线和取样点不同，不宜相减推算 GPU 开销。当前只验证 headless，不判断材质、驱动或正式音频性能。

## 复现与证据

Windows，官方 Godot 4.7.2，独立桌面、临时工程与临时存档，Dummy 音频。复用仓库 mv65_rt01、mv30_quality03 和 mv30_space009 的启动及校验工具。只在测试进程开放所需目录条目，按正式地图 witness 前缀到首次 SHIFT_WORLD，S01 从 gate 换至 inner_gate，S03/S05 换界前 contact_lock 均已锁存，视角均为东。正式 Shell 由实际 Tween 完成，独立 Facade 对照使用自身的 transition_started 身份直接完成以隔离规则成本。两条路径比对前后状态与完整结果，检查无提前提交、仅一次提交、无提示回写。正逆序逐关核对内容哈希、StateKey 和观察点顺序。

在仓库根目录执行，每次为两个进程选取未使用过的新目录。以下为实跑命令。

```powershell
python -B -X utf8 tests/beta_sprint/mv71_rt01/run.py E:/godot/qa/mv71-rt01-final02 6
python -B -X utf8 tests/beta_sprint/mv71_rt01/run.py E:/godot/qa/mv71-rt01-final03 6 reverse
python -B -X utf8 tests/beta_sprint/mv71_rt01/summarize.py E:/godot/qa/mv71-rt01-final02 E:/godot/qa/mv71-rt01-final03
```

- 首组默认正序。两组各 799 checks，合计 1598/1598，导入和测试均 exit 0，Godot 日志无错误或警告。未单独抓取 stderr。Human QA 和图形复测均 NOT_RUN。无生产算法替身。
- [evidence.json](evidence.json) 含 SHA-256、范围、每次末帧耗时和各项中位数。两目录的 `report.json` 保留每个样本的微秒计时、原始时标、token、generation、commit 差和完整 StateKey。`receipt.json`、`sources.json`、`bench.log`、`import.log` 留在隔离目录。
- 首次正式目录 `mv71-rt01-final01` 的冷导入因 ThorVG 载入既有 `icons_source.svg` 报错而停止，未进入测量。保留原记录，换新目录重跑相同源码。调试期 pilot01、02 的测试探针曾因重复信号订阅及顺序断言失败，修正后 pilot03、04 分别通过 244 和 257 项。试跑全部排除在正式统计外。
