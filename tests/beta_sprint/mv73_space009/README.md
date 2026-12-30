# MV73 / Owner009：同提交几何计算与机关资源生命周期

指定基线 `690ba6c65994e369c66762d2739b9e9560769b2a`，分支 `feat/mv73-space009`。仅测试目录；生产树、Foundation、Runtime、项目设置和用户存档零修改。候选只作用于全新隔离副本，不是可直接接线的生产优化。

复用 MV71 隔离桌面启动器、真实 SpatialLevel、Maps witness 和计时采样。S03/S05 首次真实换界，960×720、Forward+/D3D12 与 Compatibility/OpenGL3 顺序运行。每后端四组各三次：baseline、geometry、prewarm、combined；第二轮倒序，第三轮轮换。实际模型与美术不关闭。

geometry：在展示层调用点替换 Geometry.snapshot 为测试 meter 中的单槽缓存。完整关卡字典和状态字典均相等才命中；只缓存成功结果，键和值深拷贝，返回值深拷贝；每个试次清空。Foundation 函数实现未改。覆盖 core_host pose/整板、spatial_host action markers、chapter_framing 和 mechanism_accents。该原型是单试次诊断，正式服务仍需 Host 所有者设计生命周期与 scope/commit 失效，不能把测试静态缓存直接粘到生产。

prewarm：在换界前的稳定状态，用现有 `_symbol` 给离树临时 holder 生成 gate/goal/branch 与本地图各 authored quadrant 的 forward/fork 变体，随后立即释放 holder，保留该装饰模块原有 material/mesh 字典。不预测或修改 Runtime。此候选刻意覆盖较多变体，以显示成本转移与缓存体积代价；生产应按当前关卡去重筛选、分帧预热，不照搬全枚举。

仪表记录提交帧 inclusive CPU 方法耗时、帧间隔、viewport render CPU/GPU 计时、几何 cache hit/miss、SVG miss 和节点身份。嵌套方法不能相加；不把并行机器负载造成的方差当后端性能差。真实动作接受、目标里世界、原生完成/提交同帧、角色和背景实例身份、Host issue、源哈希均被核验。analyze.py 逐值比较各组前后正式状态、核验截图与插桩 SHA。

截图在计时结束后等待装饰完成，将背景 phase 统一设为 0 并停止背景动态，再读回原图。此步骤仅为可比的终态图，不影响计时窗口，也不证明整个转换过程逐像素相同。compare.py 用 Pillow 直接比较原图，不修改图片。实图代理复看与自动像素差分分开报告。

```powershell
python -B -X utf8 tests/beta_sprint/mv73_space009/run.py E:/godot/qa/mv73-space009-recheck-fp01 forward_plus
python -B -X utf8 tests/beta_sprint/mv73_space009/run.py E:/godot/qa/mv73-space009-recheck-gl01 gl_compatibility
python -B -X utf8 tests/beta_sprint/mv73_space009/analyze.py E:/godot/qa/mv73-space009-recheck-fp01 E:/godot/qa/mv73-space009-recheck-gl01
python -B -X utf8 tests/beta_sprint/mv73_space009/compare.py E:/godot/qa/mv73-space009-recheck-fp01 E:/godot/qa/mv73-space009-recheck-gl01
```

官方 4.7.2 引擎 SHA 固定；目录必须全新。临时 profile、独立从不激活的 Win32 桌面、无 OS 输入、Dummy 音频。仅隔离进程关闭 VSync/帧率上限。patches.json 保存副本插桩哈希，sources.json 保存来源。runner 不写真实生产目录。

边界：直接 SpatialLevel 不含 Shell 结算/存档；未测全路线、其他尺寸/视角、GPU、真实 reset/unload 缓存失效或无插桩性能基准。Human QA / Release acceptance NOT_RUN，Integration PENDING_00；无需生产接线。
