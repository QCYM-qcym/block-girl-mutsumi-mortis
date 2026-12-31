# 旅程完成纪念章

基线 4079e7833f0239fb4df04bc45f80dcad473f3afc。仅改 journey_seal.gd，沿用 menu_view 的最终关和保存判断。左右各五枚刻度展开，方块三面收拢，星光收束。0.48 秒后关闭处理。减少动态直接定格。无新素材或接线。

在 Windows 仓库根目录运行 Python 3.11+，使用全新目录。沿用 mv47_art05、mv47_quality03 和 mv30_space009 的检查与隔离桌面启动器。

    python tests/beta_sprint/mv62_inter001/run.py E:/godot/qa/mv62-inter001-repeat
    python tests/beta_sprint/mv62_inter001/settlement.py E:/godot/qa/mv62-inter001-retry

官方 Godot 4.7.2 D3D12 Forward+，固定 60 帧模拟，隔离桌面及临时存档。实测证据均在 E:/godot/qa/ 下。

- mv62-inter001-before 和 mv62-inter001-a 为视图夹具前后对照，900×700、960×720、1280×900、1920×1080 各测表里和减少动态。验证 48×48 范围、焦点、字幕避让、进度单调、定格后重复配置、减少动态首帧等于普通终帧、离页释放。每组另存六张原尺寸局部截图。
- mv62-inter001-route02 为正式 Shell 全程，396 项通过，13 次真实 Goal，4 次锁定临时主档，12 张结算图，冷启动另 7 项通过。S05 首通及重玩在失败与受阻时无章，保存后可见且已停止刷新。S04 即使已有 10/10 也不显示。对照 2_failed.png、2_saved.png 与 4_saved.png。report.json SHA256 为 ad8841c555183660d6c003fce7147855bd0411c2b9970b2fd7ad711675c4ca74。
- 未测其他渲染器或人工试玩。进度合法性由原 Shell 负责，未增加对人为篡改存档的检查。
