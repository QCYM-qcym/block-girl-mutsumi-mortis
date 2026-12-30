# 菜单角色衔接实测

基线 66ea92a06629d73e5fa1f3160a8de25e53ef6562，证据 E:/godot/qa/mv72-inter001-b。Windows 4.7.2 Forward+、隔离桌面、临时存档、引擎内部鼠标事件。复用 mv71_inter001 的启动器与 mv31-integration 匹配缓存。第二步依赖 NumPy，输出诊断统计，进程成功只表示采集和基本状态检查通过。

```powershell
python -B tests/beta_sprint/mv72_inter001/run.py E:/godot/qa/mv72-inter001-new
python -B tests/beta_sprint/mv72_inter001/analyze.py E:/godot/qa/mv72-inter001-new
```

输出目录需未使用。900×700 普通、减少动态与 1280×720 普通，分别采集 1101、711、711 连续绘制帧，含 127 张原尺寸截图。每帧另存 224×144 RGB 用于脸部和上方背景取样。固定 60 FPS 且同步读回，无法据此判断实际设备帧耗时或人工观感。

- 普通模式表侧倾、里侧倾与转身动作幅度超过 0.01 弧度时，两尺寸合计 254 对相邻脸部取样无完全重复。待机相位连续，动作自然结束后手势归零。减少动态模式同世界内取样区域 RGB 恒定，角色角度及相位不动。环境与模型在同一次绘制切换，未发现空白帧。
- P3。静止换界见 standard/inner1.png 与 inner2.png。里世界点击倾，约 26 帧后点击表，见 standard/surface1.png 与 surface2.png。侧倾单帧回正 7.78°，宽屏 7.85°，同世界最大分别 0.81°、0.75°。character_backdrop.gd 的 _load_model 调用 _reset_motion，符合 mv67_inter001/pointer.gd 的清零约定。若希望柔化，可仅在主动换装时保留角度并进入已有回正过程，清除目标和预备时间，重新计算新模型接地点。先更新旧断言，减少动态和退场仍直接清零。
- 900×700 见 standard/turn37.png、lean25.png。错视实验覆盖底座右下，左下提示贴底座，文字仍可读，未遮脸。可选窄窗下给底座多留空间，无需更改控件热区。宽屏对照 wide/tilt25.png。未进行人工输入验收。
