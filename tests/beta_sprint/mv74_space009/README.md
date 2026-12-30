# MV74 / Owner009：只读展示几何复用模块

基线 `c4c987a187aa824f3184b7b7bcb4b195d192a503`，分支 `feat/mv74-space009`。唯一生产新增文件：`game/levels/mutsumi/spatial_chapter/visuals/presentation_geometry_read.gd`。没有改 Host、Foundation、规则、项目设置或资产；模块尚未接线。

## API 与隔离约束

`Reader.new()` 创建一个 RefCounted。每个 Host 使用自己的实例；`snapshot(runtime, state)` 接收正式 Runtime Facade 和状态字典，返回原 `Geometry.snapshot` 结构。`clear()` 释放缓存与弱引用，`statistics()` 返回独立诊断字典，计数不会因 clear 重置。

命中必须同时满足：同 Runtime 对象（WeakRef 比较）、同完整 presentation scope、同 commit count、同完整关卡字典、请求状态等于 Runtime 当前状态且等于缓存状态。任何键不符都不能命中。投影/预测状态保持直接查询，不写缓存。只缓存成功结果，计算后再次核验 Runtime 的 scope/commit/关卡/状态。缓存键、缓存结果和命中返回均深拷贝；首次返回对象与存储对象分离。没有 Runtime 写入、信号监听、process 回调或静态共享缓存。

模块观察到未加载 Runtime 时清空并返回 `ok:false`；调用方仅传正式 Facade，不是任意 Object。建议 Host 在 reset/reload/unload/close 时主动 clear；即使遗漏 reset 钩子，下一次查询仍按 scope/commit 等键失效。模块不改变通行权限、不缓存 Goal 或动作结果。

## 给 00 的最小接线方案（本分支未实施）

Host 初始化一个 reader，提供 `presentation_geometry(state)` 只读代理，内部调用 `reader.snapshot(runtime,state)`。读者取得的是可独立修改的结果副本。复用点为 core Host 的 project_pose/整板、spatial Host 的 action markers、chapter_framing 和 mechanism_accents；将它们现有的 Geometry.snapshot 读取切到同一 Host 的代理。generic Host 可保留原函数 fallback，不在调用点新增另一套几何算法。初始化需早于 Host 的首次 load/pose 查询，关闭时 clear。

不要跨 Host 共享 reader，不传旧关卡搭配新 Runtime，不绕过模块自行取 `_entry`。正式接线由 00/Host Owner 审查，本轮只在隔离副本替换调用点。不同 commit 的目标 pose 不共享，因此比 MV73 原型保守。

## 验证方法

复用 MV73 的官方 Godot 4.7.2、独立 Windows 桌面、临时 profile、真实 SpatialLevel/Runtime 和首条 witness。S03/S05 第一次换界，960×720，两个后端顺序运行；baseline 与模块接线各三轮。完整展示保留，不关闭美术。每次计时结束后再做生命周期测试，避免污染换界测量。

每轮检查原生动作与提交、前后正式状态、角色/背景身份；Reader 对照原 Geometry.snapshot；修改首次返回和命中返回的嵌套 value 后重新读取；非当前投影状态不命中；真实 Host Reset 改 scope 后缓存失效；真实相机提交后失效；第二个真实 Facade 替换 owner 后失效；真实 UNLOAD 后清空；显式 clear 和 null 查询。副本接线使用 meter 持有每试次 reader，等价于同 Host 共享；生产模块原文件直接复制，未改算法。

计时是 inclusive 同步墙钟时间，父子方法不可相加；负载方差不等于优化因果。测试代码/引擎源码哈希、插桩副本哈希和截图哈希留存。截图在计时之后等待装饰稳定、统一背景 phase；用于终态像素对照，不证明整个动态过程无差异。

```powershell
python -B -X utf8 tests/beta_sprint/mv74_space009/run.py E:/godot/qa/mv74-space009-recheck-fp01 forward_plus
python -B -X utf8 tests/beta_sprint/mv74_space009/run.py E:/godot/qa/mv74-space009-recheck-gl01 gl_compatibility
python -B -X utf8 tests/beta_sprint/mv74_space009/analyze.py E:/godot/qa/mv74-space009-recheck-fp01 E:/godot/qa/mv74-space009-recheck-gl01
```

新目录限定 `E:/godot/qa/mv74-space009-*`；无 OS 输入，不切换用户桌面。没有写正式存档或旧包。首次 fp01 因 same_owner 的 GDScript 类型推断错误停止导入，改为显式 bool 后新建 fp02，保留原日志。

Human QA、全路线/四视角/多尺寸、完整 Shell、跨 GPU、资源压力与正式发布验收 NOT_RUN。此模块是否接入由实测结论和 00 集成回归决定。

## 最终结果与接收建议

**建议 00 受控试接此模块**，保留集成回归门槛。两后端各 12 trials / 353 checks / PASS，共 24 次原生换界与 706 项检查；每次换界后执行完整生命周期测试。返回值嵌套污染、非当前状态、真实 Reset、真实新提交、另一 Runtime、真实 UNLOAD、clear/null 都通过。正式前后状态按关卡逐值一致，源文件与插桩哈希一致，无导入或运行诊断。

| 换界 `_finish_shift` 中位数 ms（三次） | 基线 | 模块接线 |
|---|---:|---:|
| S03 Forward+ | 158.676 | 126.992 |
| S05 Forward+ | 292.054 | 274.579 |
| S03 Compatibility | 133.181 | 101.964 |
| S05 Compatibility | 289.655 | 265.582 |

所有模块接线试次的提交帧均为 **1 次计算、5 次复用**；整板与机关装饰仍各重建一次，SVG 缺失仍为 S03 一次/S05 四次，没有混入预热收益。严格 commit 隔离使转换开始时的目标 pose 不能在提交后命中，这是有意保留的边界。四组中位数方向一致，局部重复计算明确减少；只有三次且机器负载不可完全控制，不能保证任意设备的比例收益，也没有宣称整体卡顿消失。

两关 × 两后端的四对稳定终态图均 **0 / 691200 变化像素，最大通道差 0**。共八张原图。代理实际查看 Forward+ S05、Compatibility S03 的基线/模块对照。背景 phase 统一仅发生在计时结束之后；未进行全动态逐帧图像验收。

证据：`E:/godot/qa/mv74-space009-fp02/`、`E:/godot/qa/mv74-space009-gl01/`，含 gallery.html、report.json、analysis.json、process.json、sources.json、patches.json 与原始 PNG。本目录 RESULTS.json 为聚合、COMPARISON.json 为计数与像素比较。运行环境为 RTX 5060 Ti。首轮失败 fp01 保留，不纳入通过统计。

生产范围只有未接线 reader，新模块自写无第三方资源。交付状态 Owner Local PASS / Integration PENDING_00 / Human QA NOT_RUN；00 接线后还需在正式 Shell、完整关卡路线与取消/重新加载场景验证，不直接搬入测试 meter 静态持有方式。
