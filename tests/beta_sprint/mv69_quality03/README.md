# MV69 十关首次结算构图复测

Windows、Git、Python 3.11+、Pillow，仓库根目录执行。复用 MV67 副本与 MV30 隔离桌面、spatial_formal/shell_lifecycle 真实关卡路线及 Goal 观察。官方 Godot 4.7.2，Forward+ D3D12，固定 60 步。所有进程均从独立空档 New Game 逐关进入，读取主档确认完成序列。无预解锁、无跳关、无人工触发结算。

~~~powershell
$t = "tests/beta_sprint/mv69_quality03"
$o = "E:/godot/qa/mv69-quality03-$(Get-Date -Format yyyyMMdd-HHmmss)"
python -B "$t/run.py" $o
if ($LASTEXITCODE) { throw "main capture failed" }
python -B "$t/run.py" "$o-extra" --direct
if ($LASTEXITCODE) { throw "direct resize failed" }
python -B "$t/analyze.py" $o "$o-extra"
if ($LASTEXITCODE) { throw "invalid capture" }
~~~

wide、narrow 从 1920×1080、900×700 分别跑满十关。east 复跑前三关，L03 保持东向。以上三组在首次结算后按 1920×1080、1280×720、960×720、900×700、原尺寸顺序观察。direct、mid 从 1920×1080、960×720 跑前三关并直接改至 900×700，再返回初始尺寸。除 east 外 L03 使用正式 alternate_views 路线，东向过桥后再按 E 转南，到终点。

analysis/bounds.csv 每行是一项可见网格投影。经典章检查角色、出口和道路，空间章检查角色、终点支撑及其它可见块。edge_px 负值为超出窗口，sheet_gap_px 负值为包围框与结算面板矩形相交，忽略阴影、圆角和深度遮挡。translation_px 表示 L03 结算附加水平平移。脚本退出 0 仅表示采集与校验完成，裁切结果看 CSV 和照片。

## 00 交接记录

89d0b70d97cd21121610ab74cb2f4fea4ff1b22b，证据 E:/godot/qa/mv69-quality03-main02 和 E:/godot/qa/mv69-quality03-direct01。5 个进程 172 项路线检查无失败，29 次首次通关，156 张实图，1344 个投影框。wide01 运行期间测试输入有变，未纳入。主组 analysis/L.jpg 和 S.jpg 从左至右为宽屏首次、宽缩窄、窄屏首次、返回宽屏。

**确认 L03 南向右边切边。** 东向过桥后 E 转到南向，再向逻辑右侧走两格到终点。远端道路 (0,2) 右缘超出量如下，单位为像素。

|窗口路径|超出|
|---|---:|
|1920×1080 首次、1280×720 逐级缩窗|0|
|960×720 首次|78.81|
|900×700 首次|110.58|
|1920×1080 经 1280×720、960×720 到 900×700|138.81|
|1920×1080 直接到 900×700|182.46|
|东向保持连接到终点，再逐级缩窗|0|

角色、出口或空间终点支撑均未越屏或与面板实体矩形相交。S03 宽缩窄后支撑与面板最近约 5.29px，阴影可能进入该余量。L01、L02、L05、东向 L03、S01、S04、S05 存在背景道路或支撑与面板矩形相交的样本，和屏幕切边分开处理。未覆盖所有解法、所有角度或缩放拖动中间帧。

**原因与建议**。batch_01/levels_3d/result_framing.gd 的 _process 仅合并角色和出口，再平移避开面板。直接缩窗时，远端道路原右缘 x=805.30，平移 +277.16 后到 x=1082.46。此时出口左缘 x=350，右边界与面板余量无法仅用平移同时满足。建议 00 在结算专用逻辑中测量当前可见道路、角色、出口的联合投影，若平移无解则按安全区做最小幅度正交缩小，再约束平移，保留原生 basis 和退出恢复；同步背景，不改行进过程。

另有尺寸历史依赖。L03 1920×1080 首次 camera.size=9.48，缩窄后返回同尺寸变成 15.49，经典五关均有类似变化。建议核查 p01_another_world._ready 注册的 layout 先于 HUD 的 _layout 执行，l01_presented.layout 调用 presenter.sync(0.0) 时可能仍使用旧 HUD 边界，结算暂停后不再逐帧刷新。此处为调用顺序推断。建议在 HUD、SubViewport 尺寸均稳定后重新测量一次，复测同尺寸往返一致性。
