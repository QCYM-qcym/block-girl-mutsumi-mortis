# MV75 · 音量设置与音频衔接回归

基线 `b0ed877b03f0a1ba531dd0eee77574791272eff0`。只增加测试。Windows 上用官方 Godot 4.7.2、独立桌面、临时存档、headless 和 Dummy。原项目音源、设置键、Shell 与 AudioDirector 均按基线复制。MV73 十关与 MV70 重玩测试仅替换临时证据和存档前缀，实际使用基线内的正式重玩接线。

## 复测

需要 Python 3.10+、NumPy 和 SciPy。仓库根目录下按顺序执行，每次使用新的字母数字标签。

```powershell
$d = 'tests/beta_sprint/mv75_audio11'
python -B "$d/run.py" ten02 duck
python -B "$d/run.py" vol02 lab
python -B "$d/run.py" edge02 replay
python -B "$d/analyze.py" E:/godot/qa/mv75-audio11-ten02 E:/godot/qa/mv75-audio11-edge02 E:/godot/qa/mv75-audio11-vol02
```

## 数据与限制

- ten01 沿用 MV73 的正式解法与断言。levels 记录出生至到达目标、Goal 标记后首秒的双声道 RMS 及结算采样峰值，单位 dBFS。octave 是透视断开前 250 ms 在 500 Hz 倍频程相对其余混音的能量差，单位 dB。以既有 PCM 和预期增益估算，仅作为掩蔽风险指标。
- vol01 进入 L01 后通过正式 play_ui 触发相隔 250 ms 的换界和透视断开。五轮打开正式设置页，检查暂停冻结、预览、四次保存及一次取消，重读临时存档并恢复游戏。另五轮通过 apply_settings 在未暂停的保持段变更总线值，在恢复段反转静音。检查实际 AudioServer 增益、静音标记、18 个声部及单播放器音量。最终恢复默认值后，从 Master 扣除音乐，将剩余信号投影到原 Shift PCM 验证恢复。未用前置效果采集值直接判断 Master 静音后的硬件输出。
- volume.settings_rows 依次为轮次、阶段、[Master %, Music %, SFX %, 静音]、Shift 和 Disconnect 播放器 dB、暂停标志、总线 dB、[Master, Ambience, SFX] 静音标志。35 条记录。
- edge01 复用 MV70，真实 L01 和临时解锁的 S05 各四次短停留重玩，一次播完重玩。master60、music60 记录按键至返回后 900 ms 内连续低于 −60 dBFS 的最长时间，以 10 ms 双声道 RMS 统计。Dummy 每块约 92.9 ms，测试未覆盖实体声卡和主观听感。

## 实测交接

原始证据 E:/godot/qa/mv75-audio11-ten01、mv75-audio11-vol01、mv75-audio11-edge01。三次运行 AudioDirector 哈希一致，正常退出，无运行诊断。未发现需要修改生产代码的回归。

- 十关 235 项通过。探索音乐 −44.59 至 −43.29 dBFS，结算首秒音乐 −39.65 至 −39.25 dBFS，结算首秒 Master 峰值均 −21.56 dBFS，十关最高峰 −17.54 dBFS。仅 L01、L04、L05 出现目标压低，三处 octave 依次 +1.78、+0.38、+1.75 dB。S03 保留 Goal 优先。
- LAB_PASS。设置页与直接调用共十组，覆盖 Master、音乐、SFX 归零、部分音量和静音切换。十组 Shift 均从 −8 dB 回到 −2 dB，断开声保持 −2 dB。最后恢复默认值时，Shift 对原标定增益的偏差为 0.000 dB。
- 重玩 264 项通过。八次短停留为 1114–2508 ms，Master 与音乐低于 −60 dBFS 的最长窗口均 0 ms。L01 原完成曲最后活跃观测为 421–450 ms。S05 每次恢复原双轨。两次自然播完均未因重玩再次触发完成曲。
