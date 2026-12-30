# 里世界菜单服饰

基线 0db43bf0089734865a52a9d3d8cf25e537ee2409。唯一生产变动为 character_backdrop.gd。仅里世界菜单实例的 28 个单表面网格使用局部材质。帽冠用低饱和靛黑，帽带压暗并加窄边，缎带和衣褶沿网格局部方向分层，保留原画眼部已有的高光。未改 GLB、镜头、灯光、待机或玩法。无需接线。

复用 mv60_inter001 动作探针与 mv30_space009 私有桌面启动器。Windows Python 3.11+，图像对照需 Pillow 与 NumPy。使用新目录，基线数据为本机留存。

    python -B tests/beta_sprint/mv66_inter001/run.py E:/godot/qa/mv66-inter001-repeat
    python -B tests/beta_sprint/mv66_inter001/compare.py E:/godot/qa/mv66-inter001-base E:/godot/qa/mv66-inter001-repeat

实测 E:/godot/qa/mv66-inter001-base 和 E:/godot/qa/mv66-inter001-final。官方 4.7.2 D3D12 Forward+，临时存档、固定 60 帧模拟、正式菜单按钮 pressed 信号。960×720、1280×720、1920×1080 表里各 350 帧，检查转身、侧倾、连续触发、回正、取景、抽样顶点接地及减少动态。终版 270 项通过，36 张截图，report.json SHA256 为 044afb74a226cc8e2fc57b1fd3507f03dff1f316bc773e78258ba76c9a0679d5。

对照 960_1_idle.png，按 RGB 码值加权的局部均值，帽冠 75.1 → 83.9，帽带 64.5 → 52.4，帽结 64.8 → 80.4，领结垂带 77.2 → 106.9，衣褶区标准差 1.8 → 6.5。眼部矩形像素一致。另见 960_1_33.png 转身与 960_1_131.png 侧倾。

表世界无服装覆盖，六张 960 图完全相同。1280 和 1920 图各帧分别有 85–101 和 135–168 个像素差异，均低于 0.012%，原因未确认。比较器以 0.05% 为本地筛查线。材质匹配依赖当前模型命名及局部坐标，替换模型后需复验。未测其他渲染器和人工试玩。
