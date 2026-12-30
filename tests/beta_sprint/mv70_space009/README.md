# MV70 / Owner009 — 空间章平台侧缘石材层次

基线 `75d43b7eeadb3cfe23de19d53af92740f0b323f1`；工作树 `E:/godot/worktrees/mv70-space009`；分支 `feat/mv70-space009`。生产仅修改 `game/levels/mutsumi/spatial_chapter/visuals/path_finish.gdshader`，原 path_finish.gd 无需新增接线。

## 取舍与变化

先查看既有 QA 的第一章 L04 石台近景和空间章 S05。基线顶面已有第一章式分块、压边和表里色材；普通平台立面仍是较大片连续色面。S05 原机位前后图确认：补上低对比石材分层能减弱灰盒感，因此保留这次小改。

仅在立面上增加：与顶面尺度呼应的切石竖缝、一道中部卧缝、轻微石块色差和底部收暗。表世界每侧两块，里世界每侧三块且错缝；沿用青绿灰/靛紫灰材质。接缝遮罩最大 11% 压暗、石块色差 ±1.4%，底足最多 9% 压暗；细节沿用原屏幕导数衰减，远处弱化。没有新增箭头、编号、刻印、发光、方向符号、第二套外框或动画。方向识别仍由平台轮廓、既有明暗及四视角负责，不把装饰当作可通行边提示。

顶面与输出路径亮度预算、原材质参数、压边、shader vertex、网格、碰撞、法线、遮光体、特殊平台排除和玩法均不改。其他 Owner 的机制、角色、标记、背景模块不触碰。新增内容是自写程序化材质公式，没有新贴图、外部资源或许可依赖；baseline.gdshader 保留指定基线着色器用于诊断对照。

## 真实验证

复用 MV61 的正式 SpatialLevel / Runtime 图形探针和隔离 Windows 桌面启动器。官方 Godot 4.7.2，在临时 profile 与独立项目副本内，分别运行 Forward+ / D3D12、Compatibility / OpenGL3，不切换到用户桌面、不发 OS 输入。

每个后端：五关首条 solution witness，S01/S03/S05 双世界、S02/S04 单世界，八个可达世界状态 × 四视角 × 960×720/1280×720 × 新旧 shader，共 128 张实际 GPU 图。变更 shader 的诊断前后，断言 Runtime 状态/关卡、网格、变换、原材质与颜色、pass 对象不变；排除的遮光块/机制/落点/终点没有覆材，重复 bind 不新增 pass。真实观察动作恢复原视角，五条解法均由正式 Goal evaluator 检查。

summary 额外校验全部截图 SHA、源文件哈希、覆盖状态，及 S05 东向 960×720 两块无遮挡路面顶面六点前后像素差不超过 1/255；同时校验 shader 只插入立面计算，原前后代码保持一致。六个点不是整个游戏的逐像素证明。

```powershell
python -B -X utf8 tests/beta_sprint/mv70_space009/run.py E:/godot/qa/mv70-space009-recheck-fp01 forward_plus
python -B -X utf8 tests/beta_sprint/mv70_space009/run.py E:/godot/qa/mv70-space009-recheck-gl01 gl_compatibility
python -B -X utf8 tests/beta_sprint/mv70_space009/summarize.py E:/godot/qa/mv70-space009-recheck-fp01 E:/godot/qa/mv70-space009-recheck-gl01
python -B -X utf8 tests/beta_sprint/mv70_space009/gallery.py E:/godot/qa/mv70-space009-recheck-fp01
python -B -X utf8 tests/beta_sprint/mv70_space009/gallery.py E:/godot/qa/mv70-space009-recheck-gl01
```

输出目录必须全新。图像不作后期修改，gallery.html 直接展示旧/新 PNG。首次 pilot01 为 S05 Forward+ 小样，功能与实际画面均通过后才启动完整双后端回归。

## 接收边界

00 接收这一 shader 即可，无新接线；测试代码不接入游戏。已有顶面、特殊平台和遮光体保留原版。测试交付不代表全路线穷举、不同 GPU 的效果/性能或玩家理解度验收。Human QA / 发布验收 NOT_RUN；代理查看代表截图不等于人工试玩。Git SHA 与远端核验另存最终 Forward+ 证据目录 HANDOFF.json。

## 本轮结果（2026-12-31）

Forward+ 与 Compatibility 各 **984 checks / 128 PNG / PASS**；合计 1968 项检查、256 张截图、128 对前后对照。无导入诊断、运行诊断或源文件漂移，五关解法均通过。两后端 S05 东向选定顶面六点的最大字节差均为 **0**。RESULTS.json 保存机器核验结果。

代理实际查看了 S05 表世界近景前后、S03 两后端画面，以及 S04 小尺寸远景与 S05 里世界两后端画面。近景普通立面的石缝可辨，顶面亮度和轮廓保持；远处细节克制，特殊落点和机制图形仍显著。S05 里世界这个可达状态以特殊平台为主，不把它当作普通石材近景证明。两后端原有光照差异保留，本次没有统一渲染后端的目标。

证据：
- `E:/godot/qa/mv70-space009-full-fp01/gallery.html`：Forward+ 原始前后图。
- `E:/godot/qa/mv70-space009-full-gl01/gallery.html`：Compatibility 原始前后图。
- 同目录 `process.json`、`report.json`、`sources.json`、`run.log` 与 `import.log`。

集成状态 **PENDING_00**。仅提交所属开发分支，不直接改集成树。
