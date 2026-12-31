# 角色动作的起势与回正

基线 a58acc916d265c47c7c1d8c7f4e0825114345929。唯一生产改动 character_backdrop.gd。沿用角度与角速度，静止时明确请求动作才增加 80 ms 反向预备，重复触发重定向，释放后用阻尼弹簧收势。不创建 Tween。切换世界、减少动态、退场清除手动动作，失焦暂停。原待机、接地、镜头与材质未改。无需接线。

Windows Python 3.11+，在仓库根目录运行。第二个脚本复用第一个脚本生成的隔离项目副本，输出目录须为新目录。

    python -B tests/beta_sprint/mv67_inter001/run.py E:/godot/qa/mv67-inter001-repeat
    python -B tests/beta_sprint/mv67_inter001/pointer.py E:/godot/qa/mv67-inter001-repeat E:/godot/qa/mv67-inter001-taps

沿用 mv66_inter001、mv37_ui07、mv30_space009 和 ui_motion_native。官方 Godot 4.7.2 D3D12 Forward+，固定 60 帧模拟，隔离桌面和临时用户目录。证据在 E:/godot/qa/ 下。

- mv67-inter001-base 为基线。mv67-inter001-a 终版 307 项通过，60 张截图。960×720、1280×720、1920×1080 各测表里，每组记录 350 帧手动角度，单帧最大变化 1.22°，最小边距 9.74 px。转身与侧倾的反向预备分别约 1.14°、0.55°，峰值 15.86°、7.73°，回正越过中位约 0.37°、0.18° 后归零。原目标角和计时不变，实际峰值比基线略低。另测动作中切换、隐藏重入和减少动态。报告 SHA256 为 354a57ae41e3b7d503779554856fb06960ee3ef37736354c0067707512cbffcd。
- mv67-inter001-input 运行原无头生命周期 24 项通过。900×700 引擎内鼠标事件 24 项通过，短按及连续点击、切换世界、进入 L01、暂停返回菜单、应用减少动态并复按。首组七次点击记录三转四倾，实图 rapid.png。未使用系统输入，未测人工试玩或其他帧率。
