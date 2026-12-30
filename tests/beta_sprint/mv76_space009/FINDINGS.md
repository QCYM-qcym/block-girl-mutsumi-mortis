# MV76 给 00 的复测结论

正式接线仍具有局部计算收益；**不能把 S05 的整体换界停顿视为已稳定解决**。当前深拷贝和有效性检查不是主要几何计算热点，不建议为了节省少量时间放开返回值或跨 commit 复用预测状态。

这轮不是 MV74 测试 meter 的候选接线：读取指定基线内 Host 的实际 `_geometry_read`，只在副本中给 Host 加可切换的无缓存旁路。每个后端同一进程，六对 AB/BA 串行测量，保持现有 Goal 缓存和美术。Foundation 零修改。

## CPU 分项解读

reader 输入获取包括正式 Facade.get_level/get_state 的深拷贝。命中仍需要完整 scope、commit、关卡和状态校验，这些工作没有从测试中省掉。所有复制返回值隔离与实际 Reset/提交/Runtime 更换/卸载复核保持通过。

每次正式接线换界提交帧为一次 current compute、五次 hit；整板只重建一次。每次转换窗口另外有一次 projected compute，发生在提交之前，与原生 project_pose 预测目标位置一致，未进入当前状态缓存。预测并非“漏接线”，而是模块设计的非当前状态不缓存分支。

CPU 数字都是带插桩的同步墙钟微秒转换为 ms。hit_total 含 hit_copy；validation_and_store 含 store_copies；project_pose 含 reader；不能相加。reader.inputs 为六次调用的总和，hit_copy 为五次命中复制的总和，store_copies 为一次写入。

Forward+ 三类复制相关分项的六次试验中位数：S03 inputs 0.2885 ms、五次 hit_copy 共 0.1915 ms、一次 store_copies 0.092 ms；S05 为 0.6015 / 0.467 / 0.2065 ms。因此平均每次命中结果复制约 S03 0.0383 ms、S05 0.0934 ms（由固定五次总和折算，不是独立单次延迟分位数）。对照当前状态原 Geometry 计算中位数为 S03 3.211 ms、S05 6.462 ms，预测计算为 3.478 / 5.754 ms。

## 建议

1. 保留正式 reader 的隔离边界；局部缓存消除了五次重复计算，返回复制成本目前不足以支持牺牲隔离。
2. 不将预测态跨 commit 缓存作为本轮建议。预测每次一次、发生在提交前，既有行为正确；未来若要复用，必须另外设计并验收完整事务身份，不能只比状态字典。
3. S05 的剩余提交开销需要继续在现有展示提交链分项定位。此报告只证明当前接线的表现，没有修改或建议绕过 Foundation 判定；不将噪声较大的小样本比例升级为产品性能承诺。
4. 后续性能验收应保留 AB/BA 配对、机器负载记录和无插桩基准，覆盖正式 Shell 与多尺寸。此次仅 960×720 首个 witness 换界。

Human QA / Release Acceptance / 全路线动态画面 / 跨 GPU：NOT_RUN。本分支只有测试，无接线变更。

## 最终配对结果

ratio = 同 map、同 repeat、同进程的正式接线 `_finish_shift` / 无缓存旁路，低于 1 为更快。下表是六个比例的中位数及范围，而不是两组时间中位数相除。

| 后端/关卡 | 配对 ratio 中位数 | 最小–最大 | 正式接线更快 |
|---|---:|---:|---:|
| Forward+ S03 | 0.778 | 0.468–0.960 | 6/6 |
| Forward+ S05 | 0.965 | 0.619–1.191 | 4/6 |
| Compatibility S03 | 0.796 | 0.583–1.125 | 5/6 |
| Compatibility S05 | 0.821 | 0.789–1.324 | 5/6 |

Compatibility CPU 复制相关总量中位数 ms（inputs / 五次 hit_copy / 一次 store_copies）：S03 0.3555 / 0.2315 / 0.1105；S05 0.5645 / 0.4090 / 0.2195。对应当前状态原计算 3.724 / 6.7845 ms，提交前预测原计算 3.831 / 6.3675 ms。没有发现命中开销超过它避免的多次几何计算；但观察到的端到端比例范围很宽，不承诺固定收益或按此排名后端。

完整 project_pose 的提交前与提交帧分项、reader.key 比较、命中/未命中 inclusive 总量、后校验等全部见 RATIOS.json。复制成本并未从计时中扣除；测试插桩也存在开销。

## 正确性和证据

两个后端各 24 trials / 701 checks / PASS，合计 **48 次换界、1402 项检查**。源文件哈希、诊断副本哈希、原图哈希核验通过；无导入/运行诊断或源漂移。配对正式前后状态逐值一致，每个接线试次提交帧一次 current compute/五次 hit，窗口内恰好一次 projected compute 且早于提交。所有换界后的 Reset、新提交、返回值嵌套污染、第二 Runtime、真实 UNLOAD 测试通过。

两关 × 两后端四对稳定终态图均为 **0 / 691200 变化像素，最大通道差 0**。代理已实际查看 Forward+ S05、Compatibility S03 的两组原图。仅在截图前固定背景 phase，不参与性能计时，不代表动态全过程逐像素证明。

证据 `E:/godot/qa/mv76-space009-fp01/` 与 `E:/godot/qa/mv76-space009-gl01/`：report.json、analysis.json、process.json、sources.json、patches.json、gallery.html、PNG。方法和命令见 README.md。每个后端只有一次图形引擎启动并在内部完成所有 AB/BA 配对，两个后端顺序执行。

交接结论：继续保留既有正式接线；不要为减少小量 deep-copy 成本削弱隔离。将 S05 全局停顿继续列为未稳定消除，后续由 00 规划更严格的性能验收。本轮无生产变更，Integration PENDING_00（报告接收）。
