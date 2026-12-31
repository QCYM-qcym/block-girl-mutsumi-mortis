# MV72 · 两章音乐与短音复核

基线 `66ea92a06629d73e5fa1f3160a8de25e53ef6562`，只增加测试。官方 Godot 4.7.2，隔离桌面和用户目录，Dummy 44100 Hz。沿用 mv62 三总线采集、正式 Shell 和解法。所有操作通过游戏 API，无 OS 输入。GPU 专项只在临时进度开放 S05，Forward+ / D3D12。无画面或音源改动。

## 复测

Windows、Python 3.10+、NumPy 和 SciPy。按顺序执行并替换为未使用的字母数字标签。输出为 E:/godot/qa/mv72-audio11-<标签>。

```powershell
$d = 'tests/beta_sprint/mv72_audio11'
python -B "$d/run.py" full04
python -B "$d/run.py" render04 gpu
python -B "$d/analyze.py" E:/godot/qa/mv72-audio11-full04 E:/godot/qa/mv72-audio11-render04
```

- process.json 记录引擎退出、告警与检查结果。frames.json 记录主线程帧、动作、事件、混音累计采样帧。meter.json、audit.json、三条 f32 保留在证据目录。首轮 campaign01 因测试继承路径错误未产生数据，已修正。gpu01 运行正常但初版 runner 因四条 RGB8 转 RGBA8 警告返回 1。gpu02 仍保留四条相同警告，仅图形专项允许这一条具体转换提示。两次专项均无其他诊断。
- 仅分析游戏内混音，无法检测实际声卡欠载或替代主观听辨。10 ms 双声道 RMS 低于 −80 dBFS 记作近静音。Dummy 主线程读取的块长为 4096 帧，约 92.9 ms，不用其推算真实声卡延迟。
- 先以实际总线增益校正采集，再检查 Master 与 Ambience + SFX 残差。用授权原 PCM 在观测到的 66 帧偏移及随后的块边界匹配短音。只计入投影增益偏差 ≤1 dB 且相关度 ≥0.25 的样本。未匹配可能由同音重触发、截短或重叠导致，不能直接判为漏播。
- summary 内三元组依次为最小值、中位数、最大值，单位 dB。above_music 对比音乐，above_rest 对比从总输出减掉目标短音后的其余声音，octave_margin 仅比较短音最强倍频程的能量。Goal、Shift 分析前 32000 帧，其余取前 250 ms 或更短的实际时长。attack、strongest 为首 100 ms 和最强完整 100 ms 对其余混音的差值。属于掩蔽风险指标，不能证明听者可辨性。rows 仅列通关和切换，level 从 1 起按 levels 排序。
- S05 按原表里音乐的同一连续采样位置，每 512 帧分别拟合两轨线性增益，左右声道共用参数。blocks 为相对 Shift 标记的采样帧、两路块中增益、最差子块残差峰值。waveform 比较 Shift 原音至下一音效前的 SFX 输出。长帧统计含前后各一块保护区。

## 给 00 的结论

证据目录后缀 campaign02、campaign03、gpu01、gpu02。两轮十关各 235 项通过，GPU 专项各 32 项通过，均正常退出。campaign03 增加结算暂停快照和 S05 事件时间戳。四轮采集均无丢帧报告。全程最高采样峰值 −16.61 dBFS。

### S05

| Forward+ | 同步 request_action | 最长切换帧 | 期间推进采样帧 | Shift / committed 尾部 / native_end 距请求 | 音乐开始转入里层距音效标记 |
| --- | ---: | ---: | ---: | --- | ---: |
| gpu01 | 198 ms | 507 ms | 20480 | 583 / 729 / 729 ms | 3 块 |
| gpu02 | 150 ms | 425 ms | 16384 | 458 / 579 / 580 ms | 2 块 |

长帧横跨原生动作提交和完成回调。两轮无渲染最长切换帧也有明显停顿。spatial_audio_bridge._on_committed 在校验提交后先 play_ui 再更新音乐，AudioDirector._process 在主线程恢复后逐帧推进淡化。长帧期间混音继续，表世界增益暂时保持，音效先起，里层随后进入。时间戳支持此时序，不能把全部耗时归给某个回调。

两次图形专项的长帧窗口 Master 与音乐均无近静音，最大相邻样本跳变 −46.14 / −48.35 dBFS。四轮连续双轨拟合最差残差峰值 −166.78 dBFS。扣除按 −8 dB 播放的原 Shift 后，下一短音前 SFX 残差峰值均 −114.84 dBFS，最大相邻跳变与原音一致。未见丢样、播放头跳跃、削波或额外爆音。建议优先排查 request_action 与原生提交期间的主线程工作，保留当前音源与增益；本轮未测实体音频驱动。

### 两章平衡

- 20 次 Goal 全匹配，相对音乐中位 +7.28 / +7.27 dB。26 次 Shift 中 24 次匹配，中位 +9.28 / +9.46 dB。两轮 S02 结算及 gpu02 的 S05 结算各有 10 ms Master 近静音，时点在结算，未与 S05 换世界长帧重合。
- 两次例外均为 S03 最后一步切世界即通关。campaign02 同块触发，SFX 减去 Goal 后首秒峰值 −113.67 dBFS。campaign03 提前一块，首块确认 Shift 原音，峰值仅 −48.85 dBFS，结算后一块以外残差峰值 −113.67 dBFS。结算快照确认空间导演和 Shift 播放器暂停。game_shell._on_completed 先 adapter.suspend(true)，再发 Shell 完成音，沿 set_level_paused → set_lab_paused 暂停空间导演。故 Shift 尚未到强段便被暂停。建议 00 明确终步以 Goal 为主，若要保留切换辨识度，应单独设计终步交接，勿整体提高 Shift。
- 透视断开 8/8 匹配，高于音乐中位 8.66 / 8.30 dB，但相对其余声音最强倍频程中位 −1.63 / −1.81 dB，提示其他短音同时发声的掩蔽风险。Contact 126/134 匹配，该指标中位仍 +9.43 / +9.46 dB。落地 6/6 匹配，较音乐中位 +10.92 / +10.74 dB。优先试听透视断开与同帧反馈，不建议整体推高 SFX。低相关重叠声部未纳入电平结论。
