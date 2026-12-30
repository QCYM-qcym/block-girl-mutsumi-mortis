# 角色动作复测

基线 3ee919ca55c9b11d29804cb3dffd3310a5bba07f。无需接线。使用 Python 3.11+ 从仓库根目录执行，指定全新目录。

    python tests/beta_sprint/mv40_inter001/run.py E:/godot/qa/mv40-inter001-repeat

实测 E:/godot/qa/mv40-inter001-b，官方 Godot 4.7.2 D3D12 Forward+，隔离桌面与临时存档。正式主场景菜单按钮信号触发，固定 60 帧模拟，无物理鼠标输入。表里世界各测 960×720、1280×720、1920×1080。48 项通过，无导入或运行诊断。报告 SHA256 为 bb6a465dfcd6a38c3092bd26c185b8a40489acbceb84038565037cce15e80b7b。

每组 350 帧检查全部网格包围盒投影、单帧转角，分别验证单次、重复、交替、回正和减少动态。最小视口余量 8.40 px，最大单帧变化 1.43°。每组第 0、33、131、238、349 帧截图并独立遍历原网格顶点，最大接地误差 1.2e-7。首轮反向转身在窄屏越界，已改为向另一侧转并调整窄屏站位。未测更窄比例或人工操作。

旧 tests/beta_sprint/ui_motion_native/test_backdrop.gd 无头回归 23/24。requested lean retains ground contact 按旋转后的网格包围盒空角检查，8° 时表里空角低于真实底面约 0.0116 和 0.0118。证据 E:/godot/qa/mv40-inter001-legacy/measure.log。按旧空角抬升会让真实模型悬空。建议 00 协调旧测试改用顶点最低值，未改共享测试。首次载入各模型需构建一次二维凸包，未做加载耗时基准。Human QA NOT_RUN。
