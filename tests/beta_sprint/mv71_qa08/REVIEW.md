# MV71 · 08 换界长帧分解 · P2 保持 OPEN

基线 `9481b073054c69a2ea6638a6dea07cee261965a7`，Godot 4.7.2，RTX 5060 Ti，960×720。隔离桌面，四个独立进程使用同一份测试副本、不同临时槽。复用 MV70、spatial_formal 与正式关卡动作。图形组在内存开放目录，实际通关并重玩。无固定帧率、无垂直同步，Dummy 音频。Human QA NOT_RUN。证据 `E:/godot/qa/mv71-qa08-1798667603343` 分进程保存 report.json（微秒）、process.json、run.log，capture 含 12 张切换前后图。

## 结论与建议

1. 01 / Foundation 优先测同一候选状态内复用已验证几何快照。`puzzle_rule_kernel.gd::_finish_candidate` 遍历所有可走面，`Derived.light` 对每个面重建并验证完整 snapshot。S05 九面独立重测 58.13 / 63.67 ms，测试中一次 snapshot 后逐面 Lighting.query 仅 7.95 / 7.38 ms，三关两轮所有结果字典一致。这是单项实验，未测生产修复收益。保持逐面校验、失败路径、顺序、票据重放与安全检查，勿跨提交缓存或跳过校验。
2. `transition_permission.gd::_replay` 在完成时再次执行 idle 判定。S05 无头 RuntimeSession.finish_global 161.92 / 194.47 ms，独立重复 idle 133.15 / 168.19 ms，含上述逐面工作。规则侧已能产生明显同步阻塞。各微基准另行调用、相互嵌套，不能相加或从实景直接相减。
3. 00 / 空间呈现检查 committed 监听链中 Goal.is_goal 重复求值（Host、SpatialLevel、MechanismAccents），另查 S03 进入结算的同步收尾。先加分段计时，再评估同次提交共享结果，保留回调时序和作用域。

## 终帧墙钟间隔，毫秒（首次 / 重玩）

|关卡|GL 无截图|GL 前后截图|D3D12 Forward+ 无截图|
|---|---|---|---|
|S01|177.69 / 169.11|158.69 / 165.18|166.76 / 174.35|
|S03|245.35 / 249.32|267.71 / 249.69|224.80 / 249.27|
|S05|413.46 / 373.27|392.65 / 384.90|402.75 / 364.61|

- 从上一帧 post_draw 到末尾 committed 观察器，S05 无截图 GL 占 405.84 / 370.58 ms。观察器之后到 pre_draw 仅 5.47 / 1.55 ms，绘制信号区间 2.15 / 1.15 ms。S03 换界即通关，观察器后到绘制前另有 50–54 ms。请求阶段也有同步成本，S05 GL 237.75 / 242.34 ms，独立于终帧。
- 截图读取、PNG 保存和摘要单次 81–124 ms，均在计时外。跨后端无截图仍复现。上述时间包含线程调度，未取 GPU 时间戳或驱动栈，无法排除提交前的驱动同步。
- S05 几何材质链 19→13 个引用，跨界无相同实例 ID。独立复制目标侧十个材质约 0.56–1.31 ms，不含绑定、绘制、编译或整棵场景重建。监控资源计数净差均为零，无法证明零瞬时加载。无头组预先烘焙、加载后直接对内存数据求值，无场景、材质和渲染仍有长阻塞。优先查 CPU 路径，暂不建议以删减材质作为修复。
- 每组仅两轮，开发环境负载波动明显，尤其 S03 第二次独立微基准。实图见 capture/S05_0_before.png、S05_0_after.png 与 S03_1_after.png，切换和通关状态符合路线。四进程退出 0，未见引擎日志错误或警告。

复跑需匹配的 mv31-integration 导入缓存及新目录。

```powershell
python -B tests/beta_sprint/mv71_qa08/run.py E:/godot/qa/mv71-qa08-NEW
python -B tests/beta_sprint/mv71_qa08/summary.py E:/godot/qa/mv71-qa08-NEW
```
