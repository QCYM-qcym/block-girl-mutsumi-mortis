# MV60 · 雾岸与月塔

基线 b90cff71155519c512a0c83b149800dec9a4df35。00 可直接拾取本提交，沿用现有 world_atmosphere 绑定。无需新增场景、导入素材或修改项目设置。

- world_atmosphere.gd 按现有 level_id / lab_id 选择十组岸线构图。两世界沿用同一地标位置。
- world_atmosphere.gdshader 在画面两侧绘制雾山、柏林、透拱塔和水纹。表世界保持暖雾，里世界转为冷月和错层塔冠。中心保留负空间，避免长水平边被读作可走道路。沿用背景深度、动态相位和 Compatibility 色彩分支。无第三方素材。
- 首稿 L01 塔冠与头部相接，定稿左塔移至 0.041，十关分别调整疏密和高度。截图中经典关卡的塔仍可能在拱门或角色后方投影重叠，靠较低对比度区分远近。

## 证据
- 基线 E:/godot/qa/mv60-art005-before-1798657117697
- 首稿 E:/godot/qa/mv60-art005-study-1798657179718
- 定稿 E:/godot/qa/mv60-art005-final-1798657308209
- compare.png 为基线 D3D12、定稿 D3D12、定稿 GL。对照按关卡状态匹配，动态相位未逐帧锁齐。ten.png、inner.png、extras.png 为实机缩略索引。原图在各渲染器目录，receipt.json 记录采集时基线 HEAD 及实际副本散列。

Godot 4.7.2，RTX 5060 Ti，临时存档与隔离桌面。Forward+ D3D12 和 Compatibility OpenGL 各 42 图，运行日志均至 AUDIT_DONE，无运行警告和错误。导入日志有一条 ImageLoaderSVG 画布 1×126895 自动缩小警告，来源未定位，未改资产。

两端均验证十关入口、减弱动态冻结和恢复，20 组冻结截图像素完全相同。实际切换 L01/02/04/05 和 S01/05，后两关另测 1280×900 → 960×720 → 1280×900 与结算。固定天空采样区 [270,370) × [140,165) 避开转换点标签，16 对图各通道平均绝对误差最大 0.56/255，详见 sky_mae.json。该指标仅覆盖天空，经典 GL 白石及角色更亮、空间关平台明暗有差异，前景未改。未覆盖全路线全视角、其他硬件、帧耗或打包。用户美术验收 PENDING。

## 复核
在本工作树根目录执行 python -B tests/beta_sprint/mv60_art005/run.py E:/godot/qa/mv60-art005-NEW，使用未占用目录。再执行 python -B tests/beta_sprint/mv60_art005/verify.py E:/godot/qa/mv60-art005-NEW E:/godot/qa/mv60-art005-before-1798657117697。需本机隔离桌面工具、指定引擎、Pillow 与 NumPy。
