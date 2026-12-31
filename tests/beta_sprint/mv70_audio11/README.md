# MV70 经典结算重玩淡出

基线 `75d43b7eeadb3cfe23de19d53af92740f0b323f1`。生产改动仅限 AudioDirector。Shell 接线由 00 负责。run.py 只改新建证据目录内的 Shell 副本，若已接入则直接运行。

## 00 接线

1. game_feel_shell.gd 的 reset_current 通过状态检查后，用成员变量记录本次同步重置是否为 `state == State.LEVEL_COMPLETE and adapter.kind == "p01"`。仅在 super.reset_current() 调用期间有效，返回即清零。不能只看目标关卡类型，下一关也会进入 PLAYING。
2. 传给 game_feel.prepare_reset 的 keep_result_music 值为上述标记或现有空间关条件，避免第一次清理提前停止完成曲。
3. _set_state 中 LEVEL_COMPLETE → PLAYING 的清理点仅在标记成立时调用 `game_feel.audio.clear_for_classic_replay()`，其余保持 `game_feel.audio.clear()`。随后同帧照常 shell_state_changed 路由探索音乐。空间章、暂停重置、换关和退出均无需改变。
4. API 沿用 clear 的事件、队列和其他声部清理。仅让活跃的完成曲继续使用原播放头，按未暂停的 _process 时间平滑淡出 450 ms。重复调用不延长，已结束不重播。普通 clear、菜单、none、新结算和退出立即收尾并恢复音量。无额外播放器、Tween 或延迟回调。

## 复测

Windows，Python 3.10+ 与 NumPy，官方 Godot 4.7.2。按顺序执行，每次使用新的字母数字标签，隔离桌面、临时存档、Dummy、headless。

```powershell
$d = 'tests/beta_sprint/mv70_audio11'
python -B "$d/run.py" fwd02
python -B "$d/run.py" life02 lifecycle
python -B "$d/run.py" rev02 reverse
python -B "$d/analyze.py" E:/godot/qa/mv70-audio11-fwd02 E:/godot/qa/mv70-audio11-rev02
```

沿用 mv69 的实测路线及窗口定义。每轮 L01、S05 各四次短停留重玩和一次完成曲播完后重玩，S05 只在临时进度解锁。后者已自然静音，不计入衔接缺口。音乐为 Ambience，master80 / music80 与 master60 / music60 为最长连续低于相应负 dBFS 阈值的毫秒数，按 10 ms 双声道 RMS 统计。before、early、late 分别为按键前 200 ms、后 300 ms、后 700–1000 ms 音乐 RMS。peak 为 Master 采样峰值。last_seen_ms 是约每 50 ms 观察一次的最后活跃时刻，released 为弱引用失效观察时刻。Dummy 的 4096 帧块约 92.9 ms，不能等同于实际声卡延迟或主观听感。

## 交付实测

- 证据目录后缀 forward01、life01、reverse01。两轮 Shell 各 264 项检查，20 次通关。均正常退出，无告警、采集丢帧或泄漏报告。三次均使用 results.json 中记录的同一 SHA-256 音频脚本。
- L01 八次短停留原播放实例单调淡出。按键后 439–467 ms 最后观察到活跃，500–567 ms 观察到弱引用释放。前 300 ms 音乐相对切换前下降 0.75–3.73 dB。MV69 原路径为 8.6–16.4 dB，两批停留时刻并非逐样本匹配。
- S05 八次短停留无结算曲延续，均复用原探索双轨。两关共 16 次短停留，Master 和音乐低于 −60 dBFS 的最长窗口均 0 ms，Master 最大采样峰值 −23.86 dBFS。另四次等待播完后重玩均未重启完成曲。
- life01 独立 AudioDirector 实测 LIFECYCLE_PASS，验证暂停与恢复、重复调用不延长、菜单与普通清理、新结算不受旧取消或淡出期限影响、同步回调使旧发声失效、暂停同帧清理及节点退出后释放。仅在副本验证 Shell 候选接线，正式集成需由 00 复测。
