# 菜单角色发丝与待机

基线 b90cff71155519c512a0c83b149800dec9a4df35。仅在角色展示实例上替换发丝材质，继续采样原模型贴图，模型坐标驱动束状纹理和柔和亮带。表世界发梢偏青，里世界偏靛。降低主灯角直径，使用偏冷补光。待机约八秒一次短转和延迟侧倾，手动动作期间淡出。无需接线，无新增美术资源。

在 Windows 仓库根目录以 Python 3.11+ 执行，使用全新输出目录。复用 mv40_inter001 探针和 mv30_space009 私有桌面启动器。

    python tests/beta_sprint/mv60_inter001/run.py E:/godot/qa/mv60-inter001-repeat

官方 Godot 4.7.2 D3D12 Forward+，临时用户目录与存档，真实主场景菜单按钮信号，固定 60 帧模拟。E:/godot/qa/mv60-inter001-before 留存原图，E:/godot/qa/mv60-inter001-final 保存 40 张终版图及 report.json，SHA256 为 0f4e760eb89baac1a415a92968589b0fc961382020e39dc2caf7cc9cb6c1bb77。对照 before/960_0_idle.png 与 final/960_0_-479.png，另见 final/960_1_33.png。

表里各测 960×720、1280×720、1920×1080，188 项通过。每模型仅覆盖 22 个发丝表面。350 帧转身、侧倾、连点和回正，另测减少动态冻结。960 宽各加 480 帧待机，水平角跨度 3.72° 和 3.05°。逐帧投影最小边距 9.74 px，抽样网格顶点最大接地误差 1.2e-7。原 ui_motion_native/test_backdrop.gd 无头回归 24/24，详见 E:/godot/qa/mv60-inter001-lifecycle/run.log。

材质筛选依赖现有 GLB 材质名称和模型坐标，换模型后需复核。未测兼容渲染器、其他硬件或人工试玩。
