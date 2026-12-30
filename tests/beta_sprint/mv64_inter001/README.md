# 菜单底部工具与错视实验

基线 10b7c11c4969c82e5d2228ad8b86e771743536ef。唯一生产文件为 game/shell/visual_02/menu_view.gd。保留 Button 的原始文字、提示、信号、焦点环和尺寸。新增的 PreviewMark 为不接收鼠标、不可聚焦的子控件。实验入口沿用现有 FLOATING_SHORTCUT 组与同一 Shell 的范围限制。日、月、转向、倾斜图标和入口箭头在悬停或聚焦时以 0.16 秒过渡，减少动态时即时绘制。未修改输入拦截和确认逻辑。无需接线或新资源。

复用 mv62_qa08 隔离启动器、mv37_ui07 控件测试和真实 L01 路线。Windows Python 3.11+，需现有 mv31-integration 导入缓存，启动器核对导入源与引擎摘要。使用新证据目录。

    python -B tests/beta_sprint/mv64_inter001/run.py E:/godot/qa/mv64-inter001-repeat

官方 Godot 4.7.2 D3D12 Forward+，私有桌面与独立临时存档。对照图位于 E:/godot/qa/mv64-inter001-base，终版位于 E:/godot/qa/mv64-inter001-final。900×700、960×720、1280×720 各 123 项检查与 15 张截图，退出码均为 0，无引擎警告和错误。检查 48×48 按钮位置、220×56 实验入口、表里切换、转身侧倾、方向键到实验、键鼠进入及暂停返回、设置遮挡、减少动态静止。实图见各宽度下 surface.png、inner.png、lab_focus.png、reduced_lab.png。

每组实际完成 L01，间隔 130 ms 原位双击新游戏，仅触发一次 new，保留 L01 完成状态与存档 SHA。三种尺寸下源按钮中心均未与确认按钮重叠，此测试不覆盖重叠热区。仅用引擎内事件，人工试玩和其他渲染器未测。
