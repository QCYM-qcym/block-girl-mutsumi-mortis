# MV61 / Owner009 — 双后端路面顶面可读性

基线 `bd342142f4b0f2b2e5fc14a2412d8225f6e19158`，分支 `feat/mv61-space009`，工作树 `E:/godot/worktrees/mv61-space009`。生产修改仅 `game/levels/mutsumi/spatial_chapter/visuals/path_finish.gdshader`；原 `path_finish.gd` 无需修改或新增接线。

已实际查看任务指定 `E:/godot/qa/mv60-quality03-stage01/960x720/forward_plus/S05_start.png`，并在新基线的正式 SpatialLevel 中复现同一东向 S05。旧着色器的浅色踏面在 Forward+ 输出为纯白，纹理和内框被亮度淹没。相同数值在 Compatibility 下并不输出相同亮度，因此最终版本用 `OUTPUT_IS_SRGB` 分支选择顶面材质亮度范围，保留低饱和青绿/靛紫风格，不修改灯光、曝光或项目设置。

变更包括：Forward+ 顶面降低线性反照率，Compatibility 使用独立的浅灰绿/灰紫数值；顶面镜面反射降至 0.12；细窄镶边用同色较暗内框，外缘略亮，保留细纹和既有屏幕导数过滤。立面材质、网格、法线、碰撞、轮廓、透明度和所有特殊面的排除规则保持原样。不新增时间动画、贴图、第三方资源或许可依赖。`baseline.gdshader` 是精确基线副本，只用于测试。

## 实测流程

复用 MV60 隔离运行器和正式关卡图形测试，官方 Godot 4.7.2，私有从未切换桌面、独立执行副本与临时用户目录，无 OS 输入。两个后端分别为 Forward+ / D3D12 和 Compatibility / OpenGL3。实例化正式空间关卡（含当前环境、美术、HUD、相机），通过真实 Runtime 执行四向观察及地图提供的首条 solution witness，不注入玩家/world 状态。

每个后端覆盖五关、八个可达世界状态、四视角、960×720 与 1280×720；每个位置输出旧/新 shader 两张原始 GPU 图。每个后端 128 张、64 组前后对照。材料诊断切换只改 next_pass.shader；断言基础材质、基础颜色、mesh、transform、pass 对象、Runtime 关卡/状态不变，排除对象没有覆材，观察回到原状态，五条首选解法仍达到正式 Goal。

S05 东向表世界 960×720 的 east/south 两块无人占据路面各取 3 个投影像素，保存坐标和 RGB，作为指定问题的定点过曝检查。这里“纯白”指 RGB 三通道均为 1.0。六点不代表整张画面的全像素曝光统计，其他地图采样可能被角色遮住，不能混作路面指标。截图必须配合图像复核。

初始 `pilot01` 在 Forward+ 验证降亮度有效；`pilot02` 揭示同一降幅会使 OpenGL 面过暗（功能检查 PASS，但视觉方案不接受）。最终增加输出路径分支后，在全新 `full-fp01` / `full-gl01` 完整复验，两次 pilot 保留，不冒充最终证据。

```powershell
python -B -X utf8 tests/beta_sprint/mv61_space009/run.py E:/godot/qa/mv61-space009-recheck-fp01 forward_plus
python -B -X utf8 tests/beta_sprint/mv61_space009/run.py E:/godot/qa/mv61-space009-recheck-gl01 gl_compatibility
python -B -X utf8 tests/beta_sprint/mv61_space009/summarize.py E:/godot/qa/mv61-space009-recheck-fp01 E:/godot/qa/mv61-space009-recheck-gl01
python -B -X utf8 tests/beta_sprint/mv61_space009/gallery.py E:/godot/qa/mv61-space009-recheck-fp01
python -B -X utf8 tests/beta_sprint/mv61_space009/gallery.py E:/godot/qa/mv61-space009-recheck-gl01
```

输出目录必须全新。运行器校验官方引擎 SHA、生产/测试源漂移和截图哈希，导入侧车允许生成但生产源不允许变化；导入器已知的旧 icons_source.svg 问题单列，不隐藏其他诊断。完整 report.json / process.json / sources.json 和截图都留在证据目录，精简实测数据在 RESULTS.json。

## 交接边界

无需接线，00 接收 shader 和测试即可。材质预算针对当前已授权基线及实测光照，后续若再改灯光/曝光需重测；两后端整体照明不承诺逐像素一致。只测一块 RTX 5060 Ti、选定世界状态与每关首条解法，没有穷举全部路径、GPU、显示器或性能。Human QA / 发布验收 NOT_RUN。画面由代理查看原始 PNG，不能称作玩家人工验收。未写 00 工作树、用户存档、旧包或冻结美术。

## 最终结果

- `E:/godot/qa/mv61-space009-full-fp01/`：Forward+ / D3D12，984 检查 PASS，128 张图。
- `E:/godot/qa/mv61-space009-full-gl01/`：Compatibility / OpenGL3，984 检查 PASS，128 张图。
- 两个最终运行均无导入/运行诊断、导入侧车变化或源漂移；五关首条正式解法均达到目标。256 张图的 SHA256 和当前源文件哈希再次校验通过。
- S05 东向 960×720、east/south 六点：Forward+ 旧版六点均 RGB=(255,255,255)，新版各通道范围 171–181；Compatibility 新版为 168–179。说明此明确位置已消除纯白裁切，同时保留浅色石面。不是对所有屏幕像素做亮度承诺。
- 代理实际查看指定原图、两个 pilot、最终双后端 S03 表世界及 S05 表/里世界。细镶边和轮廓在查看画面可辨，机关标记仍清晰。完整对照图集见两个最终证据目录的 `gallery.html`。

测试交付 COMPLETE，集成 PENDING_00，Human QA NOT_RUN；Git SHA 和远端核验保存在最终 Forward+ 证据目录 `HANDOFF.json`。只有 shader 需要由 00 接收，tests 不接入游戏运行路径。
