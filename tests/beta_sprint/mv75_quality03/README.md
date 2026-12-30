# MV75 集成端几何读取对照

从仓库根目录使用 Windows、Python 3.11+、官方 4.7.2 D3D12。复用 MV72 副本、MV30 独立桌面、spatial_formal 真实路线和 MV39 错视实验按键。仅新建隔离证据与临时存档。

~~~powershell
$d = "tests/beta_sprint/mv75_quality03"
$o = "E:/godot/qa/mv75-quality03-$(Get-Date -Format yyyyMMdd-HHmmss)"
python -B "$d/run.py" $o
if ($LASTEXITCODE) { throw "paired capture failed" }
python -B "$d/audit.py" $o
~~~

run.py 从 Git 分别归档 c4c987a187aa824f3184b7b7bcb4b195d192a503 和 b0ed877b03f0a1ba531dd0eee77574791272eff0 的运行文件，引入同一 sample.gd。保留两个提交的其他音频、菜单和界面差异。错视地图工厂直接依赖 tests/foundation/level/baker_fixture.gd，随对应版本归档。无生产代码插桩。manifest.json 记录版本与文件散列。

两次从新游戏通关经典章后进入空间章。S02 走闭环、A 和 B，S04/S05 各走东南两路。五关分别在动作中取消，另在 S01 换界和 S04 坠落中取消。重置、重玩、退回主菜单、重新选关，观察运行代次、缓存及卸载。错视实验直接调用正式 Shell 的 launch_lab，F 坠落、D 翻滚、重置、离开。

每点记录完整 StateKey、状态、Goal、投影姿态、支撑面、相机和几何快照。对照时按首次出现顺序映射随机会话标识，保留代次，排除截图哈希。新版另以正式 Geometry.snapshot 检查当前和历史读取、无效输入、深拷贝及目标姿态查询；stats 包含测试探针调用，不用于性能评估。differences.json 为空且 audit.py 成功才通过。未测试导出包、其他后端及逐帧动画一致性。
