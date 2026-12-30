# MV71 给 00 的定向建议

**优先处理提交快照的重复只读查询；这批证据不支持以删减角色、路面或背景来解决转换终帧停顿。** 两关均未发现 NumberedActor 模型或 atmosphere 平面在转换时重新实例化。生产文件零修改。

## 实测结果

基线 `9481b073054c69a2ea6638a6dea07cee261965a7`，Godot 4.7.2，RTX 5060 Ti，960×720。两后端主对照共 72 次转换、818 项检查；最终细分共 12 次转换、138 项检查：**84 trials / 956 checks / PASS**，28 张稳定终态原图。正式前后状态在各关的所有关停组中逐值一致；无运行诊断、Host issue 或源文件漂移。

以下为主对照每组三次的 `_finish_shift` inclusive CPU 墙钟中位数（ms），不是 GPU 时间，也不是优化后的成品结果。

| 仅关停层 | S03 Forward+ | S03 Compatibility | S05 Forward+ | S05 Compatibility |
|---|---:|---:|---:|---:|
| 完整展示 | 201.811 | 132.901 | 338.722 | 266.084 |
| path_finish | 186.705 | 131.380 | 384.454 | 261.165 |
| NumberedActor | 181.914 | 130.940 | 408.359 | 263.418 |
| marker_layout | 209.232 | 131.094 | 379.957 | 261.429 |
| world_atmosphere | 204.269 | 131.682 | 398.553 | 264.689 |
| mechanism_accents | 186.752 | 123.756 | 363.362 | 239.115 |

同机后续细分中的完整展示中位数变为 S03 132.918 / 190.927、S05 325.041 / 371.907 ms，说明时段/负载波动很大，**不能据上表给渲染后端排序、宣称百分比提升或把单次差值当因果效应**。较可靠的是调用次数、对象身份和同一调用内部的耗时分解。两个后端顺序测量，未与本探针其他图形进程并跑，但无法控制其他 Owner 的机器负载。

最终细分中，提交窗口 GPU 计时最大值的三次中位数：S03 0.111 / 0.258 ms，S05 0.100 / 0.306 ms（Forward+ / Compatibility）。它只代表 viewport GPU timer 的测量区间，不是整帧或系统 GPU 总成本。结果结合较大的同步回调耗时，支持优先调查 CPU 提交链。

## 重复加载与重建核验

| 层 | 同一转换提交帧观察 | 结论 |
|---|---|---|
| NumberedActor | `_sync` 一次；skin 与两个 model 实例 ID 前后相同；没有再次 bind | GLB 常量预加载、关卡绑定时实例化两套；提交仅改可见性。未见转换重复模型构建。关停组仍会随脚本预加载资源，不能据此评估磁盘加载。 |
| atmosphere | `_on_committed` 一次；背景平面 ID 不变；`_sync_plane` 两次 | 更新世界参数、相机跟随与 phase；没有转换时新建背景网格/材质。 |
| path_finish | `_refresh` 两次；新 pass 数 S03=2、S05=3 | 由于 Host 整批替换平台，路面需重新附着材质。shader 是预加载常量；不是重复加载 shader 文件。 |
| Host 几何 | `_build_geometry` 一次；S03 的 6/6、S05 的 10/10 平台实例更换 | 每次提交全量重建，包含 action marker 节点。不是同一帧重复调用两次整板构建。 |
| marker_layout | `layout_markers` 两次，原实现已有 `_last_inputs` 固定点缓存 | 每帧入口加提交时布局，新标签对象会触发布局失效。没有发现字体每帧从磁盘重载；Tokens.font 本身有字典缓存。 |
| mechanism_accents | `_rebuild` 一次；S03/S05 `_symbol` 6/12 次；SVG cache miss 1/4 次 | 节点每次提交重建，材质和 mesh 字典保留。当前世界新出现的图案状态触发新 SVG 生成，不是每个 stamp 都重新生成贴图。缓存数量由 4→5、4→8。 |

上述次数在最终主对照的完整展示三轮、两个后端一致。原始事件与 before/after ID 在 report.json；不要将 `_symbol` 次数等同于贴图生成次数。

## 最值得先处理的查询

第二轮插桩只包住展示层调用点，没有改 Foundation 或 Runtime 源码。同一提交帧测得 **5 次展示层 Goal.is_goal**：

1. `spatial_lab.gd:320`：Host 状态文字（正式 wrapper 隐藏了 status，原同步仍执行）。
2. `spatial_lab.gd:262`：Host goal 通知。
3. `contextual_guide.gd:10`：上下文目标/提示。
4. `spatial_level.gd:100`：正式关卡完成检查。
5. `mechanism_accents.gd:138`：终点装饰状态。

它们的独立调用耗时可求和（这些调用彼此不嵌套），三次总和的中位数：

| 项目 | S03 Forward+ | S03 Compatibility | S05 Forward+ | S05 Compatibility |
|---|---:|---:|---:|---:|
| 五次展示层 Goal 查询合计 ms | 40.080 | 55.896 | 78.858 | 77.206 |
| 提示行 FallPermission.evaluate ms | 无调用 | 无调用 | 24.174 | 25.469 |

`Goal.is_goal` 内含状态形状、Derived 和 Safety 验证；本测试只计展示层调用点，不能据此宣称测到了整个 Runtime 的所有查询。另测到直接 Geometry.snapshot 六次，分布于 project_pose 两次、整板、action marker、构图和机关装饰；不包括这些查询内部嵌套的 Geometry 调用。

同批细分中 path_finish 两次 refresh 合计约 0.17–0.40 ms，marker 两次约 0.31–0.66 ms，actor sync 约 0.06–0.10 ms，atmosphere commit 约 0.02–0.03 ms。机关 `_rebuild` 约 11–35 ms，但其内部包含 Goal/Geometry 查询，不能把该数再加到上表。`_finish_shift` 剩余未归因成本包含正式 Runtime、其他观察者与调度，属于本轮未深入的范围。

## 建议顺序与接线边界

1. **00 协调 Host/展示层 Owner，评估同一权威提交快照的查询结果复用。** 优先检查隐藏 status 的 Goal 查询和多个消费者的重复 Goal/Geometry。不能删除正式判定或只按 frame 缓存；复用键至少纳入完整 presentation scope、commit count 和实际状态/关卡身份，reset、reload、unload、generation 变化必须失效。需要独立 correctness 回归，本轮未实现该服务。
2. **保持机制图案，优化它的生命周期。** 可先评估按语义 key 提前准备当前关卡会用到的 SVG 状态，让首次里世界图案生成避开终帧；随后评估保留 inlay 节点并更新显示，而非 `_clear_root` 后全部重建。这属于机制装饰 Owner，不能把“关停 accents”当产品方案。
3. **全量几何重建交给 Host Owner 评估。** 当前每次提交替换 6/10 个平台并诱发材质重新附着。可以调查以 cube_id 复用显示节点、更新 transform/visibility 的可能性；必须保留所有实时状态颜色、遮光、落点、相机和动作语义，不能由本线直接改 Host。
4. **路面/标签只列为后续小项。** path 的每帧扫描可考虑依据明确几何 revision 失效，不能直接删掉每帧入口：既有代码专门处理 Tween 在 Node processing 后重建网格的顺序。marker 已有缓存，先保留。角色、背景不建议为此停顿降级。

接收方式：本分支仅测试与文档，00 查看证据并分派后续修改；无需在生产场景接线。没有性能优化实装，因此没有“修复后提升”结论。

## 证据与保留事项

- 主对照：`E:/godot/qa/mv71-space009-fp02/`、`E:/godot/qa/mv71-space009-gl01/`，各有 gallery.html、report.json、analysis.json、patches.json、sources.json、process.json。
- 最终查询分解：`E:/godot/qa/mv71-space009-detail-fp03/`、`E:/godot/qa/mv71-space009-detail-gl02/`。
- 早期补充 fp02/gl01 仅分解了四个直接 Goal 调用，之后发现 ContextGuide 中第五个，故补齐插桩并重测；早期数据保留，不混入上述最终细分。
- 主 fp02 导入时出现既有 `production/ui/beta_shell_01/icons_source.svg` 源图导入错误；runner 仅允许此明确条目，其余诊断阻断。实际运行无诊断、HUD/对照图已查看。Compatibility 和最终两个细分导入均无此错误。
- 首次基础 fp01 与首次 detail-fp01 因测试插桩的继承常量/返回值推断问题停止导入；只修测试工具，在新目录重跑，保留失败日志。
- 代理已查看 S03 完整展示/无角色、S05 完整展示/无机关装饰/无氛围原图；关停行为确实出现。图在稳态采集，不能作为转换期间无闪烁的验收。
- 未覆盖：完整 Shell 结算开销、其他转换路线/视角/尺寸、其他 GPU、无插桩绝对性能基准、人工试玩。Human QA / Release Acceptance：NOT_RUN。
