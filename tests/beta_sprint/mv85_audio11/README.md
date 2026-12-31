# MV85 菜单连续输入与静音跨关

基线 `718a34bd21325f17c3cf6d8c36d345976ec8a2ea`。复用 MV84 菜单、MV80 关卡及其隔离桌面和临时存档流程。运行器只调整测试脚本与证据前缀，移除旧候选补丁。菜单分析逐字节核验正式视图、背景、Host 和 AudioDirector。

## 运行

在 Windows 工作树根目录运行，每次换新标签。使用指定 Godot 4.7.2，Python、NumPy、SciPy。菜单使用 Forward+，关卡使用 headless，均使用 Dummy。

```powershell
python -B tests/beta_sprint/mv85_audio11/run.py menuNew menu
python -B tests/beta_sprint/mv85_audio11/analyze.py menuNew
python -B tests/beta_sprint/mv85_audio11/run.py levelsNew levels
python -B tests/beta_sprint/mv80_audio11/analyze.py E:/godot/qa/mv85-audio11-levelsNew
python -B tests/beta_sprint/mv85_audio11/run.py rapidNew rapid
python -B tests/beta_sprint/mv80_audio11/analyze.py E:/godot/qa/mv85-audio11-rapidNew
```

## 新覆盖

- 原 30 次单击和键盘激活之外，用鼠标、Enter、Space 连续操作里、转、倾、表。每组 12 次，含两次重复选中和按键 echo。分别验证静音、SFX 零、半量和恢复。记录实际释放时间、事件次数、单声部限制、音乐实例、尾音释放和总线残差。快速重触发可截短前音，请求次数不等于完整短音数。
- rapid 通过暂停设置静音，通关 L01，进入 L02 后立即暂停返回，验证原完成曲释放、静音保持、解除静音时菜单实例连续。
- Master 采集在推子前。静音依据 AudioServer 标志，未监听实体设备。-200 dBFS 表示分析下限。

## 证据与限制

目录前缀为 `E:/godot/qa/mv85-audio11-`。

- menu01/verified.json 记录 414 项检查。单次操作 25/30 有效，连续操作 40/48 有效，各触发一次，其余保持安静。连续释放间隔 5.6–102.1 ms，SFX 零时 Master 中无可测 UI 分量，半量与恢复的 UI 峰值为 −41.26、−35.24 dBFS。菜单音乐无完整 10 ms RMS 低于 −80 dBFS 的窗口。保留四条 RGB8 转 RGBA8 图形警告。
- rapid01/analysis.json 记录 42 项检查通过，静音跨关、快返及恢复后退出无诊断。
- levels01/metrics.json 与 levels02/analysis.json 各含 10 次交接。每轮 257 项运行检查通过，窗口内音乐与 Master 均无完整 10 ms RMS 低于 −60 dBFS 的窗口，无同名双播，峰值最高 −23.86 dBFS。
- 首轮与菜单测试运行时间有重叠，MV80 离线释放阈值检查失败。用 MV79 分析 L05 → S01 的动作返回耗时 1228 ms，原完成曲弱引用在点击后 1762 ms 释放，超过 1400 ms。串行重跑对应 354、718 ms，所有交接均通过 MV80。释放时刻包含同步加载、混音和采样，不等同淡出时长。未确定首轮加载偏慢的原因，保留原阈值和失败记录。
