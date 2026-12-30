# MV73 · 05 → 00 经典章切换台复核

基线 690ba6c65994e369c66762d2739b9e9560769b2a。无需调整 gl_switch，保留已接入版本。本分支只有复测工具和交接。mv70-qa08-stage13 仅见 GL 目录，检查 L01_shift1、L05_start 后，在同一基线补跑两后端。

证据 E:/godot/qa/mv73-art05-1798669092449。Godot 4.7.2 官方版、RTX 5060 Ti、960×720，私有桌面和临时存档。L01–L05 正式根节点，出生点北向，GL Compatibility 与 D3D12 Forward+。每关双向各 34 帧，含切换前与稳定后，实际 shift_active 各 25 帧。20 次均回到目标稳定态，角色格位与姿态逐帧未变。GL 每关命中 5 个表面，Forward+ 为 0。导入及运行日志未发现 ERROR/WARNING。

两后端各 340 个局部帧。gl_compatibility.png 和 forward_plus.png 为逐帧板，1>1 表示第一关切至里世界，1>0 为反向。对应 *_levels.png 各行按关卡排列，列为表、切里第 12 帧、里、切表第 12 帧。CSV 的 near_white_pct 表示 RGB 三通道均不低于 250 的占比，dark_pct 为灰度低于 25。GL 峰值分别为 1.68% 与 2.12%，Forward+ 为 0.017% 与 2.06%。裁切含邻近环境，数据用于辅助看图，不作单独验收阈值。

GL 表世界双菱形较 Forward+ 分色更明显。门台装置未见大面积短时亮白或暗灭。中心小高光保留。L02–L04 路缘、桥面与出口抽查未见新增破口，表里结构差异及既有分割线仍可见。L01/L05 的普通门拱在切里中段短时偏白，见 gl_compatibility/L01_1_12_full.png。普通门使用独立过渡材质，未动。仅从出生点检查，未覆盖其它视角、通关、整包、性能或连续快速输入。

复用 MV72 Art05 运行器与 mv30_space009 隔离桌面。运行 python -B tests/beta_sprint/mv73_art05/run.py E:/godot/qa/mv73-art05-NEW，替换为未使用的后缀；review.py 同参数生成两套板及 CSV，需 Pillow。
