# MV78 · 实验场入口与取消设置的 UI 短音

基线 `a04f336068c2d997f16ed5c60e5f16562d8b609a`。仅提交测试。run.py 只对 candidate 新证据目录中的 Shell 副本作替换。原有 AudioDirector、音源和总线保持原样。两次使用官方 Godot 4.7.2、隔离桌面、独立临时用户目录、headless、Dummy。未操作实体声卡或用户窗口。

## 建议 00 的最小接线

1. game_feel_host.gd 将 lab_entry.pressed 原连接替换为单个回调。仅在主菜单且设置未打开时执行，先 launch_lab("a")，返回后调用一次 _ui_cue("select")。入口内部目前是同步 adapter.enter 后 audio.clear，再路由探索曲。此顺序确保新音效不被清理。其他程序化加载不触发入口声。
2. 在同文件 _cancel 末尾恢复原设置及 shell_state_changed 之后，仅在 MAIN_MENU 或 LEVEL_SELECT 调用一次 _ui_cue("back")。按钮和 Escape 共用这里，不要再绑定第二次。暂停中不要唤醒音频。使用现有序号与事件去重。
3. game_feel_shell.gd 的 request_quit 会在 _quit_requested 赋值前调用 cancel_settings。副本使用局部生命周期标志 _closing_settings_for_quit 包住该调用，由 _cancel 排除退出清理。精确候选变更见 run.py。未改原退出流程或存档逻辑。

## 实测

证据 E:/godot/qa/mv78-audio11-baseline01 与 E:/godot/qa/mv78-audio11-candidate01。每轮 188 项检查，均正常退出，无运行告警或泄漏报告。

- 每轮五次实验场入口、五次按钮取消、五次反向预览取消、五次 Escape 取消、一次选关页取消。基线 21 次均无目标 cue，副本 21 次各一次。重复按取消信号、设置遮挡下尝试进实验场、带设置退出均未追加 cue。未覆盖暂停页的可听返回声。
- 候选每个 SFX 窗口与单次完整 PCM 的最大残差峰值 ≤ −119.57 dBFS，播放结束弱引用释放。全量 Select / Back 分别 −35.24 / −36.79 dBFS，50% 分别 −41.26 / −42.81 dBFS。恢复 100% 回原值。SFX 归零时 Master 扣除音乐后无短音。Master 静音时仍有前置 SFX 信号，实测 mute 标志为真，按该状态折算输出为零，未直接录制设备输出。
- 取消设置保留菜单播放实例、恢复已保存音量，未改写进度。进入实验场后进入探索曲，返回菜单清理双轨。候选 Select 在加载后播放，入口回调耗时 153–308 ms。首次进入基线和候选各测得 80 ms 近静音，不能认定点击声消除切场空白。需要即时按压反馈时需另评估清理时机。
- results.json 内 press_to_mark_frames 是操作到回调返回间推进的混音帧数。mix_quiet_ms、music_quiet_ms 是操作起至观测结束连续低于 −80 dBFS 的最长时间，按 10 ms 双声道 RMS 统计。Dummy 块约 92.9 ms，未作硬件延迟或主观听感判断。−200 dBFS 为分析下限。

## 复测

Windows、Python 3.10+、NumPy 和 SciPy。从仓库根目录串行运行，换用未使用的标签。

```powershell
$d = 'tests/beta_sprint/mv78_audio11'
python -B "$d/run.py" baseline02 baseline
python -B "$d/run.py" candidate02 candidate
python -B "$d/analyze.py" E:/godot/qa/mv78-audio11-baseline02 E:/godot/qa/mv78-audio11-candidate02
```
