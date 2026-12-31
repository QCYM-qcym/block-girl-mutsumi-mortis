# MV80 / Compatibility 黑色侧面定位

Owner 009；基线 `756b9d4c25a79fb9d76fcc3a571afe70c58fdd5f`；分支 `feat/mv80-space009`。
仅测试副本诊断与建议，没有生产实现或接线改动。

## 结论与最小建议

**首要原因是空间章缺少显式 Environment，Compatibility 的无环境渲染受此前环境光状态影响。** 冷启动时背光侧面为纯黑；先创建并卸载第一章真实 Presenter 灯光后，同一空间关卡侧面不再黑。这个结果来自本机固定官方引擎构建的真实渲染，尚未定位或修改引擎 C++ 源码，不能泛化为所有驱动/版本的结论。

优先建议：由正式 SpatialLevel 持有一个 `WorldEnvironment` 子节点，资源使用 **`Environment.new()` 默认值**。使用已有 clear color `93bcbe` 作为背景环境光，不改 shader、贴图、颜色母版、主光角度、平台几何或 Runtime。不要用 unshaded、额外 emission 或修改道路色域常量来掩盖该问题。

单视角对照中，显式默认环境与手动 `BG_CLEAR_COLOR + AMBIENT_SOURCE_COLOR + Color("93bcbe") + energy=1` 的 PNG 完全相同；Forward+ 的原版与显式默认环境也完全相同。这比人为选 0.15/0.25/0.4 白色补光更直接保留当前 Forward+ 的色调合同。

原生 BoxMesh 隔离实验进一步重现：GL 两个背光侧面采样 RGB 均为 `(0,0,0)`；显式默认环境后均为 `(0.3373,0.4353,0.4431)`。该实验完全没有使用项目美术材质或自定义 shader，证明它们不是触发黑面的必要条件。Forward+ 原生立方体前后整图相同。

## 证据链

固定条件：960×720，S03/face_lock_lab，表世界出生，西向 q3，动态背景在各对照侧共同关闭并固定 phase=0。固定 ROI 为 `(475,490)` 起的 22×22 区域，位于普通 `east` 平台侧面，部分包含顶面边缘。RGB 各通道均低于 0.02 计为近黑；超过一半近黑判为失败。此 ROI 只适用于这个固定场景/视角，不用来判断其他截图。

| 单变量控制 | ROI 近黑像素 / 484 | 支持或排除 |
| --- | ---: | --- |
| 冷启动原版 GL | 410 | 重现原问题；健康命令 exit=1 |
| 普通 east 平台换为全白 StandardMaterial3D | 410 | 顶面变白，侧面仍黑；单纯提高 albedo 无效 |
| 阴影关闭 | 410，整图与原版相同 | 原主光本来 shadow_enabled=false，排除阴影贴图遮黑 |
| 主光绕 Y 反转 180° | 0 | 同一面能正常接受直射光，不支持面法线全面损坏 |
| 显式白色 ambient=0 | 410 | 复现缺少补光的结果 |
| 显式白色 ambient=0.15/0.25/0.4 | 各 0 | 补光恢复，作为诊断而非最终配色建议 |
| 显式默认 Environment | 0 | 恢复纹理/明暗，保留已有环境色来源 |
| 移除 Environment、仍保持 null | 0，画面保留上一档 | GL 空环境路径具有历史依赖，不能把设回 null 当作视觉恢复 |
| 显式 ambient=0 渲染后再设回 null | 410，整图与冷启动相同 | 干净复现基线；用于隔离矩阵的每一组 Before |
| 第一章真实 `_build_lighting()` 创建/释放后进入原版 S03 | 0 | 无 Environment 的画面会受前章灯光历史影响 |

正式空间 Host 的父类 `experiments/game_feel_01/host/core_lab.gd:55` 仅创建单盏方向光（-45°, -30°, 0°；energy=1.5；无阴影）。实机记录确认 World3D.environment 和 fallback_environment 均为 null。`world_atmosphere.gd` 明确不负责 Environment 或灯光。第一章 Presenter 则有明确环境光资源。

API 语义参考：[Godot 官方环境与后期处理文档](https://github.com/godotengine/godot-docs/blob/master/tutorials/3d/environment_and_post_processing.rst)：背景模式可以作为环境光来源，环境光独立于场景中的灯。文档仅解释 API 意图；上述版本差异、数值及恢复行为以本轮实测为准。

## 原图入口

- [GL 单变量诊断](E:/godot/qa/mv80-space009-diagnose-gl03/gallery.html)
- [Forward+ 单变量诊断](E:/godot/qa/mv80-space009-diagnose-fp02/gallery.html)
- [GL 五关 52 组前后对照](E:/godot/qa/mv80-space009-matrix-gl01/gallery.html)
- [Forward+ 五关 52 组前后对照](E:/godot/qa/mv80-space009-matrix-fp01/gallery.html)
- [GL 原生立方体隔离](E:/godot/qa/mv80-space009-minimal-gl03/gallery.html)
- [GL 生命周期](E:/godot/qa/mv80-space009-lifecycle-gl01/gallery.html) / [Forward+ 生命周期](E:/godot/qa/mv80-space009-lifecycle-fp02/gallery.html)

| 重点画面 | 原版 | 显式默认 Environment |
| --- | --- | --- |
| S03 表世界西向 | [Before](E:/godot/qa/mv80-space009-matrix-gl01/face_lock_lab_spawn_w0_q3_before.png) | [After](E:/godot/qa/mv80-space009-matrix-gl01/face_lock_lab_spawn_w0_q3_after.png) |
| S05 换界后西向 | [Before](E:/godot/qa/mv80-space009-matrix-gl01/rubik_spatial_puzzle_01_shift_w1_q3_before.png) | [After](E:/godot/qa/mv80-space009-matrix-gl01/rubik_spatial_puzzle_01_shift_w1_q3_after.png) |

上述重点原图已实际查看：S03 平台恢复砌缝和层次；S05 换界后的落点、返回平台和角色侧面不再呈纯黑；图标、道路轮廓和镜头位置不变。另查看 S01 里世界西向、S02 表世界西向、S04 表世界西向及 S05 里世界北向。图库只引用原始 PNG，没有重绘、裁剪或图像合成。

## 测试工具

- `probe.gd`：最小真实关卡复现，S03 西向一张图与固定 ROI。
- `diagnose.gd`：材质、阴影、主光、环境光强度、默认环境和空环境恢复的单变量控制。
- `minimal.gd`：原生 BoxMesh + StandardMaterial3D + 单方向光，不加载项目美术/Runtime/自定义 shader 的渲染隔离实验。
- `warmed.gd`：调用第一章生产 Presenter 的真实灯光构建方法后释放，再运行原版空间关卡；不是完整 Shell 过场。
- `matrix.gd`：每关第一条正式 solution witness；出生、首次换界、终点；四视角；同状态 Before/After。每组明确清除 GL 残留再拍 Before，避免测试自身污染。
- `lifecycle.gd`：实际 WorldEnvironment 子节点所有权，真实换界、Goal、Reset、释放以及上一章灯光经历后的重新进入。
- `health.py`：固定 ROI 的红/绿检查；`analyze.py`：源 PNG 哈希、矩阵对照、生命周期一致性及原图 HTML 索引。

全部复用官方 Godot 4.7.2，SHA-256 `ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424`。独立复制项目、临时 APPDATA/LOCALAPPDATA/TEMP/TMP、私有且不切换到前台的桌面、Dummy 音频，无 OS 输入。复用旧隔离 runner，不改旧证据。所有生产源文件在各次运行前后进行哈希核对。

```powershell
# 每个输出目录必须尚不存在；probe 可替换为 diagnose/matrix/lifecycle/warmed/minimal。
python -B -X utf8 tests/beta_sprint/mv80_space009/run.py E:/godot/qa/mv80-space009-repro-gl01 gl_compatibility probe
# 故障侧面应返回 1：
python -B -X utf8 tests/beta_sprint/mv80_space009/health.py E:/godot/qa/mv80-space009-repro-gl01
# 改善后应返回 0：
python -B -X utf8 tests/beta_sprint/mv80_space009/health.py E:/godot/qa/mv80-space009-diagnose-gl03 explicit_defaults.png
```

## 验证记录

| 最终证据目录（均在 E:/godot/qa/） | 断言 | PNG | 结果 |
| --- | ---: | ---: | --- |
| mv80-space009-diagnose-gl03 | 18 | 12 | PASS，包含故障和控制实验 |
| mv80-space009-diagnose-fp02 | 18 | 12 | PASS，默认环境与基线整图一致 |
| mv80-space009-matrix-gl01 | 1,099 | 104 | PASS，S03 固定 ROI 410→0；五关 52 组 |
| mv80-space009-matrix-fp01 | 1,099 | 104 | PASS，52/52 组 PNG 字节完全相同 |
| mv80-space009-lifecycle-gl01 | 25 | 4 | PASS，冷启动/Reset/经历第一章灯光后整图一致 |
| mv80-space009-lifecycle-fp02 | 25 | 4 | PASS，同上 |
| mv80-space009-minimal-gl03 | 6 | 2 | PASS，原生立方体复现与改善 |
| mv80-space009-minimal-fp01 | 6 | 2 | PASS，原生立方体前后整图一致 |

最终证据集共 **2,296 条断言、244 张 PNG**。所有最终运行 exit=0、运行期 diagnostics=[]、source_drift=[]；完整五关/阶段/世界/视角矩阵及截图 SHA-256 校验通过。原版故障检查 `health.py ...repro-gl01` 返回 1，候选 `health.py ...diagnose-gl03 explicit_defaults.png` 返回 0。这些是有目的的红/绿结果，不将原版故障标为已实装修复。

复现与入口历史对照另保留 `repro-gl01`、`warmed-gl01`（各 3 条断言/1 张图），不混入上述最终验证计数。三种截图一致性检查分别是：Forward+ Before/After、两后端各自 Reset 前后、两后端各自冷/暖入口；**不是 GL 与 Forward+ 的跨后端像素一致性声明**。

导入例外：最终 GL 矩阵导入出现一条 ImageLoaderSVG 超大画布缩放警告（1×7276797），沿用隔离 runner 的已知 SVG 告警白名单；最终其他七次导入没有告警/错误。早期 `lifecycle-fp01` 在 `icons_source.svg` 导入出现 ThorVG/加载错误并改变隔离副本的该 `.import`，图形测试通过，但仍保留导入异常记录。为隔离该风险，新目录 fp02 原样重跑，导入干净且结果通过。**未宣称 SVG 导入问题已修复**，也不将其与黑面建立因果关系；不依赖该资源的原生立方体已独立复现黑面。

保留早期失败：`mv80-space009-diagnose-gl01` 的“恢复后整图应相同”断言失败，发现 GL 设回 null 不清除环境光残留；原报告不覆盖、不改标。该次白材质实验错误选中了机制块 corner，画面未变，**不用于排除材质问题**。第二次修正为普通 east 平台，并用显式零环境恢复，结果记录于 `diagnose-gl02`；最终诊断扩展于 gl03/fp02。所有目录的脚本副本与 sources.json 保留了当时实际版本。

原生实验 `minimal-gl01` 有测试脚本 String 类型推断错误，修正后重跑。gl02 图像已复现，但 viewport stretch 使 unproject 采样坐标与截图不一致；gl03 显式关闭 stretch、重新校准两个侧面及顶面采样，最终只引用 gl03 的量化结果。早期目录均保留，没有作为最终 PASS 计数。

## 00 接线边界与风险

1. 只建议在正式 SpatialLevel 生命周期内创建一个拥有独立 Environment 的 WorldEnvironment 子节点。不要改共享实验 Host，也不要改全局项目默认设置；已有其他 Owner 的环境资源时先核实所有权，不能覆盖。
2. 在场景第一帧前建立显式环境；Reset/换界仅重建平台时保持它存活。场景释放时由父节点释放，避免留下跨关卡共享资源。
3. **离开空间章后的目标场景也应拥有自己的显式环境。** 本轮已证明 GL 对无环境的下一场景会保留上次状态；释放节点本身不保证恢复视觉默认值。不要把测试用“零环境渲染一帧”的清理步骤接进正式过场，它只是隔离诊断控制。
4. 若要照此接线，00 需补正式 Shell 的冷 Continue、L05→S01、返回菜单/选关、跨章再次进入和其他尺寸。当前测试覆盖原生关卡和真实灯光生命周期，未执行完整 Shell UI 流程。Human QA = NOT_RUN。
5. 当前对照都是稳定终帧，不覆盖切换中间帧、所有可达状态或其他 GPU/驱动。GL 顶面会得到环境补光，这是预期的亮度变化，不能宣传双后端逐像素相同；逐像素不变的要求仅用于 Forward+ 原版与候选。
6. 冻结美术、Runtime/Foundation、存档、几何和项目设置未改；没有第三方资源新增。本分支只交付测试和定向建议，生产实装验收为 PENDING_00。
