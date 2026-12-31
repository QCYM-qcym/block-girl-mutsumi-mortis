# MV60 / Owner009 — 空间章普通路面工艺

基线 `b90cff71155519c512a0c83b149800dec9a4df35`，分支 `feat/mv60-space009`，工作树 `E:/godot/worktrees/mv60-space009`。生产修改仅 `game/levels/mutsumi/spatial_chapter/visuals/path_finish.gdshader`。既有 `path_finish.gd` 绑定/排除逻辑无需变更，00 不需要新增接线。

新增效果是材质上的视觉层次：踏面细窄内框与柔和外缘、立面顶部压边及阴缝、由上到下压暗的石质立面。沿用原表世界青绿灰、里世界靛紫灰低饱和配色；降低细纹频率，并使用屏幕导数过滤边缘和细纹，减少小尺度纹理干扰。没有顶点位移、额外网格、碰撞、发光或时间动画；保留原不透明 next_pass 机制。

转换点、机制、终点、FALL_TARGET_SUPPORT、不可走遮光块继续由原模块排除。普通面新增的横向阴缝只沿侧壁压边，不画跨越空间的假连接线。原美术/字体/贴图不修改，没有新增第三方资产或许可依赖；`baseline.gdshader` 是指定基线的既有着色器副本，仅供测试对照。

## 验证与证据

运行器校验官方 4.7.2 引擎 SHA256；复制独立项目，使用私有且从未切换的 Windows 桌面、D3D12 / Forward+ 与临时用户目录。不发送外部输入、不触及用户存档。测试直接实例化正式 SpatialLevel（含 HUD/角色/镜头/标记），调用正式 Runtime 的观察动作和关卡提供的首条 solution witness。不是玩家键盘交互或完整 Shell 存档流程验收。

每个世界状态按四视角、960×720 和 1280×720 输出同场景旧/新 shader 对照；所有出现的里世界都经正式切换动作抵达，没有注入 world 状态。普通路面在诊断中只切换 next_pass.shader，断言网格、变换、基础材质、基础颜色、pass 对象、关卡和玩家状态不变；检查排除对象不被覆材、重复 bind 不生成新 pass；解法终点仍经正式 Goal evaluator 验证。

`finish01` 因测试脚本局部变量类型推断错误失败，未形成图形验收；修正测试声明后在全新 `finish02` 获得 984 项渲染/状态检查通过、128 张截图，但运行器把旧 icons_source.svg 的导入侧车变化误归为源漂移，整体标为 FAIL。确认仅隔离副本的 `.import` 变化后，运行器改为区分导入前后哈希，在新 `finish03` 完整复验；旧证据均保留。完整结果见本目录 `RESULTS.json` 与证据目录 `E:/godot/qa/mv60-space009-finish03/` 的 report.json/process.json/sources.json/PNG/gallery.html。源文件和截图哈希绑定实际执行副本；Git 可能把 Windows 换行规范化为 LF。

```powershell
python -B -X utf8 tests/beta_sprint/mv60_space009/run.py E:/godot/qa/mv60-space009-recheck01
python -B -X utf8 tests/beta_sprint/mv60_space009/gallery.py E:/godot/qa/mv60-space009-recheck01
```

边界：只验证选定世界状态与每关第一条正式解法，不声称穷举所有分支、所有可走面、跨 GPU 性能或 Human QA。材质细节在小平台上刻意较弱；机制专用面和终点仍以原有图案为主。画面人工试玩验收 NOT_RUN，代理截图复核单独记录。交接无需生产接线，00 评审本 shader 后正常接收；不合并 00 工作树。

最终 finish03：**984 项检查通过，0 失败；128 张真实 GPU 图 / 64 组对照；五关首条正式解法均到达目标。** 覆盖 S01/S03/S05 双世界、S02/S04 单世界，共八个世界状态，各四视角×两尺寸。本轮最终导入/运行诊断、导入文件变化、源漂移均为零。代理查看五关代表画面及 S01/S05 里世界，并复查最终轮 S05；不冒充人工试玩或逐张像素验收。
