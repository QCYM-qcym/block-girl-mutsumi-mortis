# MV84 主菜单展示工具栏音频

基线 `0fb1af6c3a20c7cb7da27a1c5f24ae6f241ea073`。仅测试，候选只改新建的 QA 副本。

## 接线建议

- 在 MenuView 新增 `preview_accepted`。表、里在写入前比较原层，仅实际改变时发出，保留原展示世界信号和按钮状态同步。
- 让 CharacterBackdrop.request_motion 返回是否实际接受动作。转、倾只在返回 true 时发出同一信号。减少动态、未激活或失焦时沿用原早退。
- GameFeelHost 初始化时一次连接到 `_ui_cue.bind("select")`。沿用现有身份去重、音量与播放器。无需为键盘另绑输入，也不切换探索音乐。具体差异在 run.py 的 candidate 分支。

## 复测

从工作树根目录运行，标签需未使用。需要 Windows、指定的 Godot 4.7.2、Python、NumPy、SciPy。

```powershell
python -B tests/beta_sprint/mv84_audio11/run.py baseNew baseline
python -B tests/beta_sprint/mv84_audio11/run.py wireNew candidate
python -B tests/beta_sprint/mv84_audio11/analyze.py baseNew wireNew
```

使用私有桌面、Forward+、Dummy、临时存档。通过 root.push_input 向真实 Shell 派发鼠标移入和按放，或对已聚焦按钮派发 Enter / Space（含 echo）。不发送系统输入。每组 30 次，检查 pressed 次数、展示层、动作目标、菜单播放实例、存档、总线和退出。25 次有效，另有 3 次重复选里、2 次减少动态下的转倾。每次留出短音播放时间，未测试极快连击。

## 结果

基线有效操作 0/25 发声请求，候选 25/25 各一次，5 次无效操作均无声。SFX 与现有 ui_select PCM 对齐后误差峰值低于 -90 dBFS。正常 UI 分量峰值 -35.24 dBFS，半音量 -41.26 dBFS，恢复后 -35.24 dBFS。SFX 为零时 Master 中无可测 UI 分量。Master 采集在推子前，静音验证使用实际总线 mute 标记推算，未监听物理设备。

两组均为同一菜单播放实例持续运行，无探索层播放。首个操作至结束，Ambience 无低于 -80 dBFS 的完整 10 ms RMS 窗。每组有 4 条 RGB8 转 RGBA8 图形警告，完整保留。初跑 base01 因此被外层脚本判失败，之后仅放行该精确图形提示并复跑。

证据目录为 `E:/godot/qa/mv84-audio11-base02` 与 `E:/godot/qa/mv84-audio11-wire01`。前者 comparison.json 含逐项测量，-200 表示分析下限。各目录含 run.log、process.json、audit.json、trials.json、meter.json 和三路 44.1 kHz 双声道 float32。
