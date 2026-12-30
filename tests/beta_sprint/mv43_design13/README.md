# 正式十关加强提示候选

基线 `a438a1d100994095c0b818b2bfc3b7562c23bb70`。仅供 00 选择接入。十句各 12–16 字（含标点），每关一处。没有新增按键、路线、解锁条件或计时器。

## 数据约定

`extra_zh.json` 是 UTF-8 对象。键与 spatial_chapter/guidance/guide_zh.json 完全一致。第一章取 content.level_id，第二章取 map_id。若从正式目录查找，第二章 entry.id 多一个 spatial_ 前缀。每项的 when 各字段必须全部相等才返回 text。键缺失或没有匹配时返回空串。不要用中文目标或 H 文案作查找键。

建议在正式 HUD 已经决定显示提示之后再取补充句。只用于加强档、可操作的稳定状态、无拒绝反馈且原提示可见时。第一章沿用自动提示的可见性，第二章沿用 H 的开关。原提示关闭、动作开始、暂停、重置或结算时撤下，落定后重新匹配。目标、按键栏和原提示保留。若没有足够的第二行空间就省略补充句。不要把 tests 目录变成正式依赖。

| 字段 | 由现有只读状态提供 |
|---|---|
| world | 第一章 mover.world，第二章 state.player.location.layer。0 表世界，1 里世界 |
| cue | 第一章 hints.text 原始值，Space 是内部提示值，不是追加文案 |
| entrance | content.link_enabled 且 mover.cell 等于 content.link_a |
| active | graph.link.active，直接读已提交值 |
| cube | 第二章 state.player.location.cube_id 的字符串 |
| lock | 第二章 state.mechanism_states 中 contact_lock 的字符串，缺失不匹配 |

## 节点选择

| 关卡 | 观察时机 | 补充的区别 |
|---|---|---|
| L01 | 表世界出现转换提示 | 切换和移动的区别 |
| L02 | 里世界再次出现转换提示 | 当前格有支撑不代表邻格道路也一样 |
| L03 | 表世界入口尚未连接 | 视觉重叠与正式标记的区别 |
| L04 | 里世界入口尚未连接 | 解释 endpoint_pair.gd 绘制的两个半环，连接后原提示会收起 |
| L05 | 入口出现转换提示 | 区分世界条件与视角条件 |
| S01 | 站在表世界转换标记上 | 标记作用的范围 |
| S02 | 环路转角 | 解释翻滚次序与姿态的关系，不暗示姿态是通关条件 |
| S03 | 感应台未激活 | 解释反向重走为何恢复姿态，激活后撤下 |
| S04 | 到达折返支路 | 回顾出发视角对落点的影响，不推荐方向 |
| S05 | 感应台已激活并回到转换点 | 区分激活时的面号与当前朝下面号，切换后撤下 |

已对照第一章 content_hints.gd、context_controls.gd、levels_3d/endpoint_pair.gd，第二章 guide_zh.json、contextual_guide.gd、spatial_level.gd 和两章共用的 play_hud.gd。S05 复核了原提示中的激活面号与 HUD 当前朝下面号，文案不写固定数字。

## 复验

仓库根目录执行以下命令，使用未占用的证据目录。

```powershell
python -B -X utf8 tests/beta_sprint/mv43_design13/run.py E:/godot/qa/mv43-design13-recheck01
```

复用 mv30_space009 的私有桌面启动器和 mv33_rt01 的真实按键探针。以 Godot 4.7.2 在独立项目副本和临时解锁存档中运行，调用正式设置路由选中加强档，使用引擎内输入，未向用户窗口发送按键。截图仅含原 HUD。report.json 的 frames[].context 与 candidate 记录当时的条件和旁路匹配结果。报告与截图留在 QA 目录，不用于玩家界面。

覆盖每关至少一处正例、出生点无补充、缺字段返回空串、非加强档及隐藏状态的匹配函数负例。检查实际目标、提示条和静态提示没有完整包含补充句。语义和剧透边界由文案审查把关。未接入生产，未验证接线后排版、完整通关或玩家理解度。

## 隔离实测记录

证据根目录 E:/godot/qa/mv43-design13- 加以下轮次编号。此前失败记录全部保留。

- 01 FAIL。L04 连接成立时原提示条已隐藏，改在观察入口时解释标记。
- 02 FAIL。过滤拒绝反馈后 S02 未命中，改在成功抵达时采样。
- 03 FAIL。调整 S02 时漏掉 L04 入口采样。02、03 的运行期间工作树测试脚本有改动，均不计入验收。
- 04 Owner Local PASS。十关共 166 条操作记录，1396 项检查，11 次候选匹配覆盖十句，S02 两次到达。无失败、运行诊断或源文件漂移。仅验收数据与上下文匹配。
