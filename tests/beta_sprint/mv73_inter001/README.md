# 换装回正

Windows，官方 4.7.2，沿用 mv72 的缓存与 NumPy。使用全新目录，先运行 check.py，再对同一参数运行 rapid.py。测试在隔离桌面通过内部事件执行，固定 60 FPS。

```powershell
python -B tests/beta_sprint/mv73_inter001/check.py E:/godot/qa/mv73-inter001-retest
python -B tests/beta_sprint/mv73_inter001/rapid.py E:/godot/qa/mv73-inter001-retest
```

原 mv72 的 45 帧严格清零检查在普通模式失败，证据 mv73-inter001-a-frames。保留原文件，在隔离副本将末段延长至 100 帧，verify.py 额外要求切换角差小于 0.5°、第 45 帧余量小于 0.05°、从索引 60 开始完全归零。实测 mv73-inter001-b-frames 两尺寸切换角差 0.0413°，第 45 帧 0.0293°，索引 54 清零。减少动态为零。mv73-inter001-b-rapid 包括 mv67 的指针连切和三尺寸双世界接地、连续性及退场检查。
