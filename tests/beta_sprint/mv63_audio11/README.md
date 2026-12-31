# MV63 · Goal 单项平衡试听

基线 3692fa0d2254b20325430996685c74543228d964。仅在 AudioDirector 注册 sfx:goal 时叠加 −3 dB，实际播放器由 −2 改为 −5 dB。未调整源文件、导入配置、音乐、总线、事件或存档。

试听目录 E:/godot/qa/mv63-audio11-compare01。AB.wav 为实际 Master 采集，原版 5.2 秒，间隔 0.5 秒，候选 5.2 秒。A_original.wav 和 B_goal_minus3dB.wav 为同内容分轨对照。44.1 kHz 立体声 PCM16，无归一化、限幅或补偿。保持同一设备音量。原音授权见 production/experimental/game_feel_01/audio/LICENSE_PROVENANCE.md。文件仅保留在仓外供项目复核。

| Godot 实测 | 原版 | 候选 |
| --- | ---: | ---: |
| Goal SFX，0.4–1.9 秒 LUFS-I | −29.12 | −32.12 |
| 结算音乐，同窗 LUFS-I | −35.89 | −35.89 |
| 结算混音，同窗 LUFS-I | −28.41 | −30.75 |
| 结算混音，5.2 秒 LUFS-I | −29.78 | −32.38 |
| 结算混音，采样峰值 dBFS | −19.28 | −21.56 |

原版与候选使用相同 AudioDirector 调用、临时配置和引擎。以比较前的默认增益标定各总线的 AudioEffectCapture。Goal 的 RMS 实测下降 3.00000 dB，和线性预测间最大绝对误差 1.49e−8。12 个其他音效、5 段音乐在对齐窗口的最大差均为零。循环音取稳定段至多一秒，非循环音取源时长，完成曲随 Goal 测满 5.2 秒。静态对照未发现采样削波。未测设备真峰值，未做人工听感验收。

## 复跑

复用 MV62 测量与 MV30 私有桌面。官方 Godot 4.7.2、headless、Dummy，所有运行均在新目录和临时 profile。原版由 Git 读取基线 AudioDirector 覆盖隔离副本。候选由当前工作树复制，版本以 comparison.json 的 SHA256 区分。ten01 的 head 为开发时基线。十关使用默认设置自然通关，运行数据见 campaign.json。分析依赖 NumPy、SciPy、Christian Steinmetz 的 pyloudnorm 0.1.1 (MIT)，本次只读复用之前的分析环境。分析命令末尾可附依赖目录。

在当前测试目录运行，使用新后缀。原始目录位于 E:/godot/qa/mv63-audio11- 下列后缀对应的位置。

    python -B run.py original01 original
    python -B run.py candidate01 candidate
    python -B run.py ten01 campaign
    python -B compare.py E:/godot/qa/mv63-audio11-original01 E:/godot/qa/mv63-audio11-candidate01 E:/godot/qa/mv63-audio11-compare01
    python -B campaign.py E:/godot/qa/mv63-audio11-ten01 E:/godot/qa/mv63-audio11-compare01
