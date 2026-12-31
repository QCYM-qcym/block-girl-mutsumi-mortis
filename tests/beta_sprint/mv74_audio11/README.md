# MV74 · 透视断开时压低正在播放的换界音效

基线 `c4c987a187aa824f3184b7b7bcb4b195d192a503`。唯一生产改动在 game/feel/audio/audio_director.gd，既有事件入口自动生效，无需 Shell 接线。

- 透视断开起音时若已有 Shift，按原 trim 减 6 dB。保持 200 ms 后经 smoothstep 用 160 ms 回到原值。重复触发不累加。Shift 换新实例、任一方停止或取消、清理时恢复。暂停冻结，静音和独立音量由原总线管理。
- 不新增播放器、计时器或异步回调。既有音乐与经典结算重玩淡出独立。S03 终步仍由 Goal 主导。

## 复测

Windows、Python 3.10+、SciPy、NumPy。官方 Godot 4.7.2 校验 SHA-256 后在隔离桌面运行，headless、Dummy、临时用户目录。脚本只在临时副本改写 MV73 测试的存档与证据路径前缀，使用工作树原样生产脚本。每次使用新标签，从仓库根目录串行执行。

```powershell
$d = 'tests/beta_sprint/mv74_audio11'
python -B "$d/run.py" full02 duck
python -B "$d/run.py" lab02 lab
python -B "$d/analyze.py" E:/godot/qa/mv74-audio11-full02 E:/godot/qa/mv74-audio11-lab02
```

沿用 MV73 的测量方法和十关断言。octave 为透视断开前 250 ms 在 500 Hz 倍频程相对其余声音的能量差，attenuation 是对应时段 Shift 实际投影增益变化，recovered 为 522–635 ms 的恢复偏差。单位 dB。Dummy 每块 4096 帧约 92.9 ms，混音平滑和块相位会影响短窗数值。设置项通过真实 AudioServer 状态和播放器增益核对，未进行实体设备试听。

## 本轮实测

证据 E:/godot/qa/mv74-audio11-full01 和 E:/godot/qa/mv74-audio11-lab01。两次正常退出，无运行告警或错误，脚本 SHA-256 与工作树一致。

- 十关 235 项通过。只有 L01、L04、L05 重叠时 Shift 从 −2 到 −8 dB，断开音维持 −2 dB。三处 octave 分别为 +0.38、+0.90、+1.71 dB，宽带仍为 −1.08、−1.08、−0.20 dB。L03 无重叠。Master 最大采样峰值 −17.69 dBFS。S03 终步 Shift 比 Goal 早一块，Goal 开始一块后扣除原 Goal 的 SFX 残差峰值 −113.67 dBFS。
- 三组实验室恢复偏差均为 0.00 dB（保留两位小数）。LAB_PASS 覆盖暂停冻结、取消双方、替换后旧取消、经典重置、暂停清理、静音及独立总线音量、SFX 归零、与 450 ms 重玩淡出并行、退出及 18 个播放器数量。
