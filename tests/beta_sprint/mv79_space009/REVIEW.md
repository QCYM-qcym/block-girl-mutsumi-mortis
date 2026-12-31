# MV79 / 空间章 S01–S05 呈现审查

Owner 009；基线 `23b01104e83390283e41f811c5e4eae8397e319f`；分支 `feat/mv79-space009`。
本提交只包含测试、对照工具及报告，没有生产改动。结论面向 00 接线评审，不是正式版本验收。

## 结论

已抽查的真实四视角画面没有复现“转换完成后，道路或终点完全困在遮挡后面”。S01 的角色会遮住部分终点顶面；S03 到达终点时角色占据顶面，但绿色立面及终点文字仍然可见。S04/S05 分离的平台、黄色落点及绿色终点在所查视角仍能辨认，因此不建议为这批证据移动平台、削弱遮光体或改变正交镜头。

本轮最明确、成本最小的问题是 **S03/S05 表世界的“转换点”文字归属歧义**：原文字贴近上方的 `NON_WALKABLE_OCCLUDER`，而实际转换平台在玩家下方。画面会使上方暗色立方体看起来像转换目标。这是标签锚点与既有避让布局的组合问题，不是道路几何重叠。

仅在隔离测试中，将既有 `SHIFT_GATE` 的 Label3D 局部 y 从 **1.65 改为 0.45**，保留原标记父节点、文字、字体、颜色及现有避让器。S03/S05 东、西向最明显地把文字移回真实平台附近；北、南向仍被既有避让器推高，效果有限。**建议 00 优先评审这一项；未建议更换美术或移动摄像机。** 这不是完整的文字指向系统，不能据此宣称所有角度的归属歧义都已消除。

## 对照入口

- [基线 52 张原始截图图库](E:/godot/qa/mv79-space009-audit01/gallery.html)
- [Forward+：52 组前后原图](E:/godot/qa/mv79-space009-candidate-fp01/gallery.html)
- [Compatibility：52 组前后原图](E:/godot/qa/mv79-space009-candidate-gl01/gallery.html)

优先查看以下原图，图库按 S01→S05、spawn/shift/goal、北东南西排列。图片均为原生截图，未裁切、重绘或拼接。

| 实证 | Before | After | 判断 |
| --- | --- | --- | --- |
| S03 表世界东向 | [原图](E:/godot/qa/mv79-space009-candidate-fp01/face_lock_lab_spawn_w0_q1_before.png) | [对照](E:/godot/qa/mv79-space009-candidate-fp01/face_lock_lab_spawn_w0_q1_after.png) | 原文字贴近悬空暗块；对照移至真实转换平台左下方 |
| S03 表世界西向 | [原图](E:/godot/qa/mv79-space009-candidate-fp01/face_lock_lab_spawn_w0_q3_before.png) | [对照](E:/godot/qa/mv79-space009-candidate-fp01/face_lock_lab_spawn_w0_q3_after.png) | 对照文字靠近带转换标记的立面 |
| S05 表世界北向 | [原图](E:/godot/qa/mv79-space009-candidate-fp01/rubik_spatial_puzzle_01_spawn_w0_q0_before.png) | [对照](E:/godot/qa/mv79-space009-candidate-fp01/rubik_spatial_puzzle_01_spawn_w0_q0_after.png) | 降低但仍高于平台，明确保留局限 |
| S05 表世界西向 | [原图](E:/godot/qa/mv79-space009-candidate-fp01/rubik_spatial_puzzle_01_spawn_w0_q3_before.png) | [对照](E:/godot/qa/mv79-space009-candidate-fp01/rubik_spatial_puzzle_01_spawn_w0_q3_after.png) | 原归属歧义与 S03 同源；对照改善 |
| S03 里世界南向终帧 | [原图](E:/godot/qa/mv79-space009-candidate-fp01/face_lock_lab_shift_w1_q2_before.png) | [对照](E:/godot/qa/mv79-space009-candidate-fp01/face_lock_lab_shift_w1_q2_after.png) | 角色占顶面，绿色侧面仍清楚；锚点调整几乎不改变此视角 |

## 五关观察

| 关卡 | 实际取样 | 已看实图中的结果 |
| --- | --- | --- |
| S01 / world_shift_gate_lab | 表世界出生、首次进入里世界、终点；四视角 | 相邻转换台和终点可见；南、西向部分顶面受角色遮挡，但终点边缘、立面和文字可辨。降低标签不是几何遮挡修复。 |
| S02 / orientation_loop_lab | 表世界出生、终点；四视角 | 跨高度构图使北向平台显小，已查出生图中路径和终点分离可辨。无 SHIFT_GATE，是本候选的负对照。 |
| S03 / face_lock_lab | 表世界出生、首次进入里世界、终点；四视角 | 上方遮挡块与下方转换平台没有实体相交；出生图标签容易误指。里世界站在终点时可凭立面识别目标。 |
| S04 / perspective_fork_lab | 表世界出生、终点；四视角 | 三组平台分离，边缘引线与黄色落点仍可读；未见完整遮住目标的证据。无 SHIFT_GATE，是负对照。 |
| S05 / rubik_spatial_puzzle_01 | 表世界出生、首次进入里世界、终点；四视角 | 出生图复现 S03 标签归属问题；转换后的四视角可看到落点与目标平台，西向较靠近角色但可辨。 |

自动采集覆盖全部 52 个状态/视角组合；视觉结论来自重点原图抽查，重点覆盖 S01/S03/S05 换界后的四视角、S03 出生四视角、S04 出生四视角及 S05 对照。并未把节点 `visible` 标记当作没有遮挡的证明，也未把自动通过计数当作人类试玩结论。

## 运行与隔离

官方 Godot 4.7.2，960×720，NVIDIA RTX 5060 Ti。每次运行独立复制项目、独立 APPDATA/LOCALAPPDATA/TEMP/TMP、私有且从不切换到前台的桌面、Dummy 音频，无 OS 输入。复用已有 `tests/beta_sprint/mv30_space009/run_isolated.py`，不接触旧包或用户存档。

`check.gd` 实例化正式 SpatialLevel，使用每关第一条正式 solution witness 和 Runtime 请求动作，逐个视角观察后还原，再通过正式 GoalEvaluator 校验目标。`candidate.gd` 在相同状态下先拍原版、再改一个标签高度拍对照；每次记录 Runtime/关卡字典、镜头变换/size、直接平台网格/材质引用/变换不变。背景仅在**两侧对照共同**关闭动态并固定 phase=0，以避免背景动画干扰；生产基线采集保持原行为。

运行命令（在本 worktree 根目录；输出目录必须未存在）：

```powershell
python -B -X utf8 tests/beta_sprint/mv79_space009/run.py E:/godot/qa/mv79-space009-audit01 forward_plus
python -B -X utf8 tests/beta_sprint/mv79_space009/run_candidate.py E:/godot/qa/mv79-space009-candidate-fp01 forward_plus
python -B -X utf8 tests/beta_sprint/mv79_space009/run_candidate.py E:/godot/qa/mv79-space009-candidate-gl01 gl_compatibility
python -B -X utf8 tests/beta_sprint/mv79_space009/analyze.py E:/godot/qa/mv79-space009-audit01 E:/godot/qa/mv79-space009-candidate-fp01 E:/godot/qa/mv79-space009-candidate-gl01
```

每个目录包含 sources.json、process.json、report.json、PNG 及日志；分析器校验完整矩阵与 PNG SHA-256，并生成只引用原图的 gallery.html。S02/S04 的 16 组无转换标签负对照要求每对 PNG **字节完全相同**。

## 验证结果与边界

| 运行 | 断言 | PNG | 结果 |
| --- | ---: | ---: | --- |
| 原版 Forward+ | 213 | 52 | PASS |
| 标签对照 Forward+ | 1,085 | 104 | PASS；16/16 负对照完全一致 |
| 标签对照 Compatibility | 1,085 | 104 | PASS；16/16 负对照完全一致；有以下既存画面风险与导入警告 |

合计 2,383 条断言、260 张原图。三次运行均 exit=0、运行期 diagnostics=[]、source_drift=[]；全部 PNG SHA 与预期采样矩阵通过验证。Compatibility 的 S03 东/西向前后图和 S05 里世界西向对照已实际查看，标签调整方向与 Forward+ 一致。

**交给 00 的附带风险，不在本轮扩写修复：** Compatibility 的 S03 西向、S05 里世界西向图中，若干平台/角色侧面呈纯黑，Before 与 After 均存在；不能把本轮标签对照 PASS 解释成双后端整体美术通过。原图见 GL 图库 `face_lock_lab_spawn_w0_q3_before/after.png` 和 `rubik_spatial_puzzle_01_shift_w1_q3_after.png`。本轮未定位黑面的根因，也未改灯光、shader 或材质。

Compatibility 导入日志另有一条 `ImageLoaderSVG` 超大画布缩放警告（1×741810176 超过 16384×16384），被复用 runner 的导入告警白名单允许，原文完整保留在 `import.log:586` 和 process.json。日志没有可靠标出对应 SVG，因此不把它归因给特定资源，也不声称与黑面有因果关系。其余两次导入无告警；三次图形运行无警告/错误。

未修改任何生产文件、规则、角色位置、平台几何、资产母版或项目设置。验证源文件在运行前后无漂移；没有新增第三方资源。只有测试文件纳入 Git，截图和隔离副本保留在 QA 目录。

范围限 **SpatialLevel 自带 HUD、960×720、每关第一条 witness、转换/镜头稳定后的终帧**。全 Shell 结算浮层、其他尺寸、切换中间帧、所有可达状态、人工操作均 NOT_RUN；Human QA = NOT_RUN。这里不证明大结算栏避让，也不证明过渡中不存在瞬时遮挡。

## 00 接线建议

本提交可作为测试工具和证据接收，生产候选未实装。若 00 认可原图，优先只在正式展示层的 `SHIFT_GATE` 标签创建/重建时应用局部 y=0.45，让既有 marker_layout 继续负责偏移；不要移动标记父节点或机关 face anchor。需覆盖重置、换界后重建和退出恢复，不能只在首次 bind 改旧实例。实验 Host 当前 1.65 的赋值是归因定位，不建议直接改共享实验 Host。

生产接线应再跑正式 Shell、小/中/大尺寸及重置后四视角，重点复核 S03/S05 东、西向文字归属和北向残余距离。若整合后的 HUD 或布局导致新碰撞，保留原版并将此方案拒绝，不扩大到相机或美术改动。
