# MV76 / Owner009：正式接线的串行配对复测

基线 `b73513ff793bdd1566a3caf46b15dcd70c02aec7`，仅 `tests/beta_sprint/mv76_space009/`。生产、Host、Foundation 和规则零修改；下述旁路与计时仅写入全新证据副本。

## 方法

核对正式接线：spatial Host 自持 `_geometry_read`，其 presentation_geometry 调用 reader；core project_pose/整板、action markers、framing、accents 都通过 Host 代理。基线已有 Goal 缓存，保持不变。

每个后端单独一个 Godot 进程，S03/S05 各六对 baseline（旁路 reader 直接原 Geometry.snapshot）/geometry（原正式接线）。顺序按 repeat 交替 AB、BA；同 map 同 repeat 配对计算 wired/bypass 比例，不用两个不同时间段整体中位数相除。每后端 24 次真实换界，结束之后运行继承 MV74 的污染、Reset、新提交、更换真实 Runtime、UNLOAD 测试。两个后端顺序运行，不能排除机器上其他 Owner 的负载。

官方 Godot 4.7.2、RTX 5060 Ti、960×720、临时 profile、独立从未切换的 Win32 桌面、无 OS 输入、Dummy 音频。源文件与副本哈希验证；Foundation 源码完全不插桩。

计时点：
- reader.inputs：scope、commit、get_level、get_state 获取；Facade 的后两者实际执行 deep duplicate，故这里含输入复制成本。
- reader.keys：owner/scope/commit/level 比较、失效与 weakref 设置。
- reader.hit_copy：只计 `_entry.result.duplicate(true)`。
- reader.current_compute / projected_compute：原 Geometry.snapshot；预测状态只计算，不进入当前状态缓存。
- reader.store_copies：scope、level、state、result 深拷贝写缓存。
- reader.validation_and_store：计算后核验及写入，包含 store_copies，不能重复相加。
- reader.hit_total / miss_total：整个原 snapshot inclusive 同步墙钟耗时，含上面子项、控制分支及探针开销。
- project_pose.total：所有真实 pose 调用，含其几何查询，不可与 reader 总时长叠加。

帧号将提交前预测计算与提交帧工作分离；ratios.py 同时记录预测窗口总时间与次数。原有 facade/getter 和 Geometry 算法没有更换；副本模块只插入计时，不增加缓存捷径。旁路保留相同 Host 入口，但确实不承担 reader guard/copy 开销。

原始 events/frames、paired ratio、min/max/CV 和 CPU 细项保留。同步计时是 inclusive 墙钟，并非线程 CPU cycle；三方负载或调度会影响比例。不能将有噪声的小样本称为无插桩产品性能基准。

## 重现与证据

```powershell
python -B -X utf8 tests/beta_sprint/mv76_space009/run.py E:/godot/qa/mv76-space009-recheck-fp01 forward_plus
python -B -X utf8 tests/beta_sprint/mv76_space009/run.py E:/godot/qa/mv76-space009-recheck-gl01 gl_compatibility
python -B -X utf8 tests/beta_sprint/mv76_space009/analyze.py E:/godot/qa/mv76-space009-recheck-fp01 E:/godot/qa/mv76-space009-recheck-gl01
python -B -X utf8 tests/beta_sprint/mv76_space009/ratios.py E:/godot/qa/mv76-space009-recheck-fp01 E:/godot/qa/mv76-space009-recheck-gl01
python -B -X utf8 tests/beta_sprint/mv76_space009/compare.py E:/godot/qa/mv76-space009-recheck-fp01 E:/godot/qa/mv76-space009-recheck-gl01
```

新目录必须不存在。截图在计时结束后等待装饰稳定、统一背景 phase，再保存原图；只核验稳定终态，不代表动态逐帧证明。report.json 为原始，RESULTS.json 为按方法聚合，RATIOS.json 为同进程配对与细分，COMPARISON.json 为图像比较。

范围不含完整 Shell、存档、全路线、其他尺寸视角、跨 GPU 或人工试玩。Human QA / Release NOT_RUN。此交付无生产接线，供 00 判断既有接线实际收益及下一步工作。
