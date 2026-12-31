# MV82 / 正式 Camera Environment 接线复核

Owner 009；基线 `2489ea5664ead76d41a492a86d20102975ae09e7`；分支 `feat/mv82-space009`。本提交只增加测试和报告，没有修改生产接线。

**复核通过，建议保留 00 当前的相机作用域接线。** 在本轮 S03/S05、双后端、四视角及实际 Shell 生命周期中，GL 的冷/热入口表现保持一致；Forward+ 保留与移除接线的 48 组整图完全相同。资源限制在相机，没有向共享 World3D 写入环境。

## 本轮比较对象

对照生产文件 `game/levels/mutsumi/spatial_chapter/spatial_level.gd` 的这两行：

```gdscript
if host.camera.environment == null and get_world_3d().environment == null:
    host.camera.environment = Environment.new()
```

`current` 使用基线原文件；`removed` 只在新建的隔离副本中按原始字节精确删除以上两行，保留原换行和其他内容。不是运行后再把 camera.environment 设回 null，因此不会让对照版先受到候选环境的渲染历史影响。

| 来源 | SHA-256 |
| --- | --- |
| 两版本共用 check.gd | `c2331d1ba7aa5ebfeb24d0e5aa201ce99a90624d3ab57f854b30faa438519ec2` |
| 原版 spatial_level.gd | `963753fcd72b02d436245cccef7bd04bc5fbe32411a5522b0338651e0fc20abf` |
| 仅删除接线的副本 | `d5b0e5c445a072c5b5302cd6740b2fe37ea54389670231f2539af8ea9de87a61` |

每次脚本执行实际 `git rev-parse HEAD`，当前运行记录均为上述精确基线；并要求生产路径与基线无差异。`sources.json`、`effective_sources.json`、`process.json`、`ablation.diff` 分别记录输入、有效副本、实际 Git/引擎/脚本 SHA 和唯一删改。工作树中的生产文件从未被修改。

## 时间和姿态控制

本轮不使用 MV79/MV80 截图做像素比较。两个版本采用同一脚本、独立新进程、同一官方 4.7.2 引擎、同一渲染后端、960×720 和 `--fixed-fps 60`。空间背景在两侧共同固定为 phase=0；等待原生相机/换界/Presenter 全部 IDLE 后，再短暂停止节点处理以采集原生帧。

`compare.py` 在检查 PNG 前，强制核对每一对的：实际源码 SHA、测试脚本 SHA、引擎 SHA、**Engine 帧号完全相同**、完整 Runtime state、角色与镜头 Transform3D、正交 size、near/far、投影类型、viewport、IDLE 状态和背景相位。任何不匹配都会失败，不会跳过后继续宣称逐像素一致。

生命周期间的冷/热入口图来自不同帧号；那一组检查使用相同静止姿态和固定背景测试其稳定性。它与“同帧号的 current/removed 比较”是两种不同的验证，报告分别计数。

## 真实 Shell 路径

使用生产 `game_feel_shell.gd`、LevelAdapter、SaveStore 和正式场景；没有替换 Host、地图或规则。所有存档只写入新 QA profile 下的 `user://mv82/progress.json`。测试夹具预先解锁目标空间关和 L05，以便直接验证生命周期，不声称验证解锁流程。

| 场景 | 实际动作 |
| --- | --- |
| 冷进入 | 新进程加载临时 Continue 存档；Shell 初始化后、首个菜单渲染帧前调用真实 `continue_game()` |
| Reset | 实际 `pause_game()` → `reset_current()`；检查相机实例保留及环境仍有效 |
| 离场再进 | `show_main_menu()`；渲染菜单 60 帧；确认旧相机已释放，再 `start_level()` |
| L05 后进入 | 实际 `start_level("mutsumi_l05")`，渲染 120 帧并截图；确认生产 Presenter、own_world_3d SubViewport 和真实环境存在，再经 Shell `start_level()` 切入空间关 |

重点复核 S03 表世界、S05 表世界及原生 witness 的首次换界后里世界；每种情况均覆盖北/东/南/西四视角。S05 换界通过真实 Runtime 动作完成，不改 actor 或 Runtime 状态。这里的“L05 后”是**真实 L05 加载/渲染后的场景切换**，不是通关 L05 的 `start_next_level()` 流程。

## 结果

S03 已验证：正式 GL 接线四种生命周期的同姿态图片完全一致。删除接线后，冷进入与 Reset 的西向固定平台 ROI 有 410/484 像素近黑；经菜单或真实 L05 后变为 0，但颜色仍不同于当前接线。当前接线四种情况均为 0。GL 历史依赖由实际正式场景路径复现。

S03 的 Forward+ current/removed 16 组整图完全一致；对应菜单及 L05 证明图也完全一致。所有生命周期检查点的 World3D.environment 和 fallback_environment 均为 null，新增环境限定在正式相机；Reset 不替换相机，退出时旧相机释放。

S05 的 GL current/removed 32 组全部通过同源、同姿态、同帧号门槛。当前接线在表里世界的四视角均通过冷进入与 Reset/离场再进/L05 后进入的 24 组整图一致性检查。删除接线的冷进入里世界图再次出现黑色侧面；真实原图已查看。对应菜单/L05 证明图同样不受接线影响。

S05 的 Forward+ 32 组同帧对照也全部整图一致。8 次独立运行全部 exit=0、failures=[]、运行期 diagnostics=[]、source_drift=[]。

| 后端 / 关卡 | 两版本 Godot 断言 | 同姿态同帧对照 | 其中 current/removed 整图一致 | 当前接线跨生命周期整图一致 |
| --- | ---: | ---: | ---: | ---: |
| GL / S03 | 150 | 16 | 0（预期的环境光差异） | 12 / 12 |
| Forward+ / S03 | 150 | 16 | 16 / 16 | 12 / 12 |
| GL / S05 | 306 | 32 | 0（预期的环境光差异） | 24 / 24 |
| Forward+ / S05 | 306 | 32 | 32 / 32 | 24 / 24 |
| 合计 | **912** | **96** | **Forward+ 48 / 48** | **72 / 72** |

共 **208 张原始 PNG**：192 张空间关对照图，以及 16 张菜单/L05 证明图。8 组菜单/L05 的 current/removed 证明图也逐字节一致。Godot 断言数不包含 Python 对来源、矩阵、姿态、帧号和 PNG 哈希的额外校验。

已实际查看两后端的 S03/S05 西向原图、S05 换界后原图以及真实 L05 图。GL 删除接线后的冷场景出现黑面；当前接线的路面层次和侧面保持可见。像素一致性是同一后端内的比较，不是跨 GL/Forward+ 的像素一致性声明。

唯一导入告警位于 `mv82-space009-fp-s03-current01/import.log`：ImageLoaderSVG 报告 1×1046791744 画布超限并缩放。复用 runner 的 SVG 导入白名单允许该已知类型告警，原文保留于 process.json；其余七次导入无告警，八次实际图形运行均无错误/警告。没有修改 SVG 或宣称其导入问题已修复。

S03 西向固定 ROI 的对照结果（22×22、484 像素，RGB 每通道均低于 0.02 计为近黑；此 ROI 不用于其他姿态）：

| 生命周期 | 当前接线 GL | 删除接线 GL | current/removed 帧号 |
| --- | ---: | ---: | ---: |
| 冷进入 | 0 | 410 | 264 / 264 |
| Reset | 0 | 410 | 575 / 575 |
| 离场再进 | 0 | 0 | 946 / 946 |
| L05 后进入 | 0 | 0 | 1377 / 1377 |

后两项即使没有近黑像素，删除接线的整图仍与当前接线不同；不能把“曾经变亮”当作不需要显式环境的证据。

| 对照入口 | 内容 |
| --- | --- |
| [S03 GL](E:/godot/qa/mv82-space009-gl-s03-current01/comparison.html) | 原生 current/removed 同帧对照 |
| [S03 Forward+](E:/godot/qa/mv82-space009-fp-s03-current01/comparison.html) | 原生同帧对照 |
| [S05 GL](E:/godot/qa/mv82-space009-gl-s05-current01/comparison.html) | 表里世界同帧对照 |
| [S05 Forward+](E:/godot/qa/mv82-space009-fp-s05-current01/comparison.html) | 表里世界同帧对照 |

图库仅引用原始 PNG，没有重绘、裁剪或拼接。各目录另有 `menu.png`、`L05.png` 证明真实界面和真实 L05 曾渲染；这些图片的 SHA 也由比较器核验。

## 重现

输出目录必须未存在。两个目标 map_id 分别为 `face_lock_lab` 和 `rubik_spatial_puzzle_01`；另一个后端为 `forward_plus`。

```powershell
python -B -X utf8 tests/beta_sprint/mv82_space009/run.py E:/godot/qa/mv82-space009-gl-s03-current01 gl_compatibility current face_lock_lab
python -B -X utf8 tests/beta_sprint/mv82_space009/run.py E:/godot/qa/mv82-space009-gl-s03-removed01 gl_compatibility removed face_lock_lab
python -B -X utf8 tests/beta_sprint/mv82_space009/compare.py E:/godot/qa/mv82-space009-gl-s03-current01 E:/godot/qa/mv82-space009-gl-s03-removed01
```

官方引擎 SHA-256：`ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424`。复用已交付的私有桌面 runner；APPDATA/LOCALAPPDATA/TEMP/TMP 均独立，无 OS 输入，不切换桌面或操作用户窗口。音频使用 Dummy；未动用户存档、旧包和原证据。

## 边界与交接

本轮结论限这两个曾复现黑面的空间关、960×720、静止终帧及上述真实 Shell 生命周期。S01/S02/S04、其他分辨率、过渡中间帧、真实键鼠手动操作、L05 通关下一关和其他 GPU/驱动未测。Human QA = NOT_RUN。

仅建议 00 根据本轮同源对照保留当前接线，不需要把 MV80 的 WorldEnvironment 试验方案再叠加到生产中。这里验证的是当前 camera.environment 方案；没有宣称解决引擎对所有“无环境场景”的历史依赖。正式发布验收与本测试分支交付分开记录。
