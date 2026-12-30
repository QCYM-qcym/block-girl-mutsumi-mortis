# MV71 / Owner009：S03、S05 转换终帧展示层成本

基线 `9481b073054c69a2ea6638a6dea07cee261965a7`；分支 `feat/mv71-space009`。本轮仅增加本测试目录，生产文件零修改。目标是交给 00 定向建议，不实施优化。

## 方法与边界

官方 Godot 4.7.2，960×720，在从指定工作树复制的新项目、临时 profile 和从未切换到前台的 Win32 桌面运行，不发 OS 输入。两个渲染后端顺序运行，避免本探针自身并发争抢 GPU。仍无法排除机器上其他任务负载。

使用正式 SpatialLevel、Runtime、Maps 首条 solution witness，走到 S03 / S05 第一次 SHIFT_WORLD，等待原生 Tween.finished 提交，再记录 40 帧。S03 此次转换也达成 Goal；S05 此次转换进入后续谜题。没有 Shell 主菜单、存档或结算层，因此不能将数字当作完整 Shell 的终帧总成本。

每关每后端：完整展示 baseline、仅关停 path_finish、NumberedActor、marker_layout、world_atmosphere、mechanism_accents，共六组；每组三次，第二轮倒序、第三轮轮转顺序。每次新建正式关卡实例，等待前置动作完成和 48 帧稳定后测量。引擎进程和导入缓存复用；这不是冷启动磁盘 I/O 测试。禁用 VSync 与帧率上限仅作用于隔离进程。

`instrument.py` 只重写证据目录中的副本，给指定展示方法添加同步耗时 wrapper，记录 Engine process frame 和微秒。保留原方法体，runtime/规则源码无插桩。由于父类与子类都有 _build_geometry，wrapper 和计时常量按文件名区分，避免动态派发递归。所有插桩 SHA 记录在 patches.json，源文件 SHA 在 sources.json；执行前后核验源树与副本。

时间是 **inclusive CPU 墙钟时间**，含被调用方法；不能把 `_finish_shift`、Host `_on_committed`、`_build_geometry`、子方法相加。插桩与采样自身有开销。RenderingServer viewport timer 单独记录 CPU/GPU，GPU 时间可能滞后；分析同时保留提交帧前 2 帧至后 3 帧的窗口最大值和提交后 15 帧以后的稳态中位数。帧间 wall_ms 包括调度与等待，不等于 GPU 时间。三次样本只能支持本机的定位线索，不能宣称普适性能提升。

关停策略：path 跳过 `_refresh`，marker 跳过 `layout_markers`；actor、atmosphere、accents 跳过各自 bind，保留原模块对象和其他层。这是诊断性减法：actor 回退为 Host 原方块，marker 保留原生标签，特殊平台原判定不变。所有资源仍随脚本预加载，故不能用 actor 对照证明 GLB 的加载耗时。关停图不作为设计方案。

每次断言：正式动作接受、原生完成与 committed 同帧、进入里世界、角色模型与背景平面实例在转换前后保持（被关停时均为空）、Host 无 issue。分析另验证所有 variant 的前后正式状态逐值一致。报告记录几何实例更换、初始化调用次数、提交帧方法次数与耗时、机关 SVG 缓存缺失次数、路面 pass 创建次数。截图在测量结束后捕获，避免读回 GPU 污染终帧时间；它们是稳定终态图，不冒充逐帧截图。

## 重现

```powershell
python -B -X utf8 tests/beta_sprint/mv71_space009/run.py E:/godot/qa/mv71-space009-recheck-fp01 forward_plus
python -B -X utf8 tests/beta_sprint/mv71_space009/run.py E:/godot/qa/mv71-space009-recheck-gl01 gl_compatibility
python -B -X utf8 tests/beta_sprint/mv71_space009/analyze.py E:/godot/qa/mv71-space009-recheck-fp01 E:/godot/qa/mv71-space009-recheck-gl01
```

目录必须全新；两个 runner 顺序执行。`report.json` 为原始逐帧/逐调用数据；`analysis.json` 为聚合；`process.json` 为执行与源漂移核验。截图原图未经后处理。首次 fp01 插桩导入因父类重复常量失败，保留日志；修正测试插桩后新建 fp02，不把失败目录计为通过。

Human QA / 全路线回归 / 跨 GPU 验证 / 正式发布验收：NOT_RUN。Integration：PENDING_00；本提交不需要生产接线。

## 交付结果

详见 [FINDINGS.md](FINDINGS.md) 的实测表、资源生命周期结论和给 00 的建议顺序。最终纳入 RESULTS.json：主对照 fp02/gl01 各 36 trials / 409 checks，加查询细分 detail-fp03/detail-gl02 各 6 trials / 69 checks，总计 84 trials / 956 checks / PASS。运行时无诊断或源漂移；主 fp02 的既有 icons_source.svg 导入错误单列保留，不掩盖为无导入错误。

细分工具 `run_detail.py` 复用相同隔离和状态核验，`detail_instrument.py` 仅在展示层调用点计时 Goal、Geometry 与 Gate/FallPermission 查询，没有改规则实现。新增 ContextGuide 的第五个 Goal 调用被实际计数。最终报告区分“方法 inclusive 总时长”和“互不嵌套的五次 Goal 调用求和”。

```powershell
python -B -X utf8 tests/beta_sprint/mv71_space009/run_detail.py E:/godot/qa/mv71-space009-recheck-detail-fp01 forward_plus
python -B -X utf8 tests/beta_sprint/mv71_space009/run_detail.py E:/godot/qa/mv71-space009-recheck-detail-gl01 gl_compatibility
```

把两个细分目录追加到 analyze.py 参数可生成完整 RESULTS.json。gallery.py 接收一个主对照目录，展示十对原始完整/关停图。分析器核验截图 SHA、源文件 SHA 与实际插桩副本 SHA，逐值比较各组正式前后状态。
