# 暂停按钮换界检查

基线 9481b073054c69a2ea6638a6dea07cee261965a7。使用 Windows、官方 Godot 4.7.2、mv31-integration 匹配的导入缓存。下列输出路径必须尚不存在。

```powershell
python -B tests/beta_sprint/mv71_inter001/run.py E:/godot/qa/mv71-inter001-retest
python -B tests/beta_sprint/mv71_inter001/analyze.py E:/godot/qa/mv71-inter001-retest
```

在隔离桌面用引擎内事件与全解锁临时档操作。普通 960×720，减少动态 900×700（设置页应用后回读）。固定 60 FPS，仅验证帧序，不比较性能或推断尺寸影响。未做人工输入测试。

基线实测目录 E:/godot/qa/mv71-inter001-c。run.py 两组通过，共 595 项检查、56 张图。包括表世界 Esc 暂停与鼠标恢复、里世界悬停点击暂停与键盘恢复、焦点往返、实验场暂停返回菜单后继续 S01、存档哈希不变。

analyze.py 在基线退出 1。8 次换界各 46 个连续绘制帧，左上世界文字与状态全部同步。L01 双向均在 tick 16 同步。S01 双向均在提交帧出现一次右上旧色，普通 tick 20、减少动态 tick 8，下一帧恢复。见 reduced/S01_0_8.png 与 S01_0_9.png。检查同时依赖 view 层、强调色与按钮底色采样（宽度减 89，y=28）。改主题或布局需重新校准，当前表世界蓝减绿为 6 至 9，里世界为 25 至 28。
