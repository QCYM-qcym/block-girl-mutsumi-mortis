# MV69 音频重玩边界

基线 `89d0b70d97cd21121610ab74cb2f4fea4ff1b22b`。仅测试，未改生产、音源和项目设置。Windows 上用 Python 3.10+、NumPy 和 run.py 校验的官方 Godot 4.7.2。从仓库根目录逐条运行，每次换用未使用过的字母数字标签。输出写入 `E:/godot/qa/mv69-audio11-<标签>`。隔离桌面、临时用户目录、headless、Dummy，无外部输入。

```powershell
$d = 'tests/beta_sprint/mv69_audio11'
python -B "$d/run.py" forward02
python -B "$d/run.py" reverse02 reverse
python -B "$d/run.py" lab03 lab
python -B "$d/analyze.py" E:/godot/qa/mv69-audio11-forward02 E:/godot/qa/mv69-audio11-reverse02 E:/godot/qa/mv69-audio11-lab03
```

- replay.gd 继承 mv67 的真实 Shell 路线和 mv62 的三总线采集。L01 新游戏起步。回菜单后仅在临时进度解锁 S05 并通过选关进入。每关四次在完成曲仍播放时重玩，另一次等待自然结束再回菜单。正序、逆序仅交换四个停留时长的顺序。
- lab.gd 单独实例化正式 AudioDirector，在完成曲第 14、18、25、28 个 4096 帧块附近分别测试直接清理与仅保留完成曲淡出 450 ms。两组立即停止 Goal 音效，立即启动表世界，沿用原 600 ms 入场。此对照不含 Shell 重置和 UI 点击声。
- results.json 的 dwell 为 Goal 至重玩标记间隔，head_ms 为完成曲播放位置，reused 为恢复的原暂停播放实例数，released 为弱引用首次失效的观察时间。时间单位 ms。Dummy 标记粒度约 92.9 ms，勿将窗口量化为设备延迟。
- Ambience 承载音乐。按采集增益还原并核对 Master 与 Ambience + SFX 残差。master80 / music80、master60 / music60 为按键前标记至动作返回后 900 ms 内连续低于 −80、−60 dBFS 的最长区间，使用 mv67 同一 10 ms 双声道 RMS 网格。实验组以触发点为起止标记。
- before / early / late 分别为标记前 200 ms、后 0–300 和 700–1000 ms 的音乐 RMS。low / high 为标记后 900 ms 内九个 100 ms 音乐窗口的极值。peak 为前 200 ms 至返回后 900 ms 的 Master 采样峰值。单位 dBFS，非 LUFS 或硬件试听。

## 串行实测

证据为 forward01、reverse01、lab02。lab01 因测试脚本 label 类型推断失败未进入测量，显式指定 String 后换新目录重跑。两轮 Shell 各 246 项检查，均正常退出，无告警、丢帧或资源泄漏报告。

| 关卡 | 重玩次数 | Goal 到重玩 | Master / 音乐低于 −80 dBFS | 音乐低于 −60 dBFS | 前 300 ms 相对切换前的音乐降幅 |
| --- | ---: | ---: | --- | --- | --- |
| S05 | 8 | 1114–2415 ms | 均 0 | 均 0 | 0.9–5.2 dB |
| L01 | 8 | 1207–2601 ms | 3 次 80 ms，另 5 次 0 | 80–170 ms | 8.6–16.4 dB |

S05 每次恢复两个原播放实例，音乐强弱随播放位置变化。L01 每次由 Shell 重新启动探索双轨，入场后 700–1000 ms 音乐约 −46.2 dBFS。相同 1672 ms 停留也分别出现 80 和 0 ms，说明深缺口并非固定时长。−60 dBFS 以下的低谷则每次可测。

## 交给 00 的候选接线

四对播放头逐一匹配（1303、1675、2325、2604 ms）。立即清理组每次有 80 ms 音乐低于 −60 dBFS，未重现 −80 dBFS 深缺口。450 ms 淡出组两种阈值均为 0 ms。前 300 ms 音乐提高 5.63–10.03 dB，最强 100 ms 相对切换前最多提高 0.46 dB。各对 Master 峰值相同，最高 −26.02 dBFS。700–1000 ms 组间偏差 ≤0.01 dB。仅验证混音可行性，尚未在 Shell 接线验证。

建议仅在经典关完成后重玩且完成曲仍活跃时，贯穿 game_feel_shell.reset_current → game_feel_host.prepare_reset 和 game_feel_shell._set_state 两处清理边界，允许 music_complete 在恢复探索时开始一次有界淡出。AudioDirector.clear 当前会停止所有播放器、将 _bed 归零，单独延后首次 clear 仍有第二次清理和 600 ms 冷启动。保持 Goal 音效及旧事件清理，复用原播放器，完成后停止并恢复原增益。暂停冻结，退出、切关、取消或新结算立即收尾，已播完不重启。保留 S05 原路径。接线后仍需串行复测和实际设备试听。
