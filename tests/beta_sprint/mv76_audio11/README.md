# MV76 · 主菜单循环、失焦与退出音频

基线 `b73513ff793bdd1566a3caf46b15dcd70c02aec7`。只新增测试。官方 Godot 4.7.2、Windows 隔离桌面、临时存档、headless 和 Dummy，未向操作系统发送输入，未操作用户窗口或声卡。通过 shell.notification 发送 Godot 窗口失焦及回焦通知，不代表实际 Windows 切窗或系统音频驱动测试。

## 复测

Python 3.10+、NumPy、SciPy。按顺序从仓库根目录运行，标签须未使用。证据写入 E:/godot/qa/mv76-audio11-<标签>。

```powershell
$d = 'tests/beta_sprint/mv76_audio11'
python -B "$d/run.py" loop03 long
python -B "$d/run.py" plain03 control
python -B "$d/analyze.py" E:/godot/qa/mv76-audio11-loop03 E:/godot/qa/mv76-audio11-plain03
```

- probe.gd 复用 MV67、MV62 和正式 Shell。主菜单失焦、回焦后停留两个完整循环，再按选关、返回、新游戏。L01 正向换界失焦后手动继续，反向换界失焦后由暂停页退出。临时解锁 S01，走正式 witness 到 Shift，重复失焦、继续、暂停和返回。检查播放实例、混音位置、弱引用释放与正常退出。quick01 为先导，S01 等待完全稳定后再失焦，进入 S01 前两个按键同一混音块。loop01、loop02 将 S01 失焦提前至淡化中，按键隔开 0.5 秒。
- plain.gd 仅使用单个 AudioStreamPlayer、原菜单 WAV 和相同的循环参数，不加载 Shell 和 AudioDirector。三条总线由 AudioEffectCapture 采集。原音 44100 Hz、1176000 帧，周期约 26.667 秒。播放起点按首秒相关残差最小的块位置和 66 帧偏移定位。跳过起音后一秒，逐样本比较相同增益的原音。偏差判定阈值为线性幅度 1e-5。结果中的 −200 dBFS 是分析下限。
- ui 各行依次为 ui_select 标记位置、其后两个块的 SFX 峰值、第三块峰值。pause.heads 记录相同实例的播放位置差（毫秒）。tail_ms 是失焦通知标记后最后一个超过阈值的采样位置，不能当作操作系统响应时间。Dummy 块时长约 92.9 ms。

## Shell 实测

quick01 50 项、loop01 和 loop02 各 49 项通过，进程正常退出，未发现丢帧、泄漏告警、持续残音或异常叠奏。以下两项由离线波形分析额外识别，未算作引擎断言。

1. 两次长测主菜单停留均保持同一实例，SFX 总线静音。第一次循环首帧 Master 和 Ambience 两声道同时为零，偏差峰值 −44.75 dBFS，约 0.023 ms，紧接的下一帧已与原波形对齐。第二次接缝偏差峰值 −123.78 dBFS。没有整块断音或重启。是否可听仍需实际设备确认。
2. 两次长测均记录五次 ui_select。进入选关、选关返回、再次进入选关的 SFX 峰值均为分析下限；新游戏和进入 S01 为 −35.24 dBFS，第三块已静音。选关往返后菜单播放实例变化。game_shell._on_action 先发 select，show_level_select / show_main_menu 随即 _leave_level，game_feel_host.leave_level 无条件 audio.clear()，可解释菜单间切换时点击声被截断和 BGM 从头播放。建议 00 评估仅在无活动关卡的菜单互跳时保留 Shell 音频，关卡退出仍按原路径彻底清理。当前没有修改接线。

失焦检查覆盖重复通知、回焦等待、手动继续、失焦后直接从暂停页返回。两轮长测的 L01、S01 均在表转里混音中暂停。恢复沿用表里双轨和 Shift 原实例。标记后约 11.6 ms 信号归零，暂停后段 Master 静音；恢复稳定后 SFX 静音；从暂停页返回的两关均仅菜单播放器活跃，旧播放实例弱引用全部释放。

## 独立对照

plain01 正常退出且 PLAIN_PASS。仅用单播放器也在首个接缝复现同一个零帧，第二个接缝正常。三次长采集从起音一秒后到待机结束均只有这一帧超过偏差阈值。此现象不依赖 Shell、焦点通知或 AudioDirector；尚不能区分 Godot WAV 播放、混音与采集环节。建议保留当前音源和循环设置。
