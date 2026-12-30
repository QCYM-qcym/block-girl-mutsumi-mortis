# 005 → 00 · MV67 雾岸水光

基线 a58acc916d265c47c7c1d8c7f4e0825114345929，分支 feat/mv67-art005。只改 world_atmosphere.gdshader 和本目录。直接拾取提交，沿用宿主 phase、世界权重及色彩转换。未引入新节点、纹理、采样缓冲或外部资产，未动宿主、机关、相机或角色。测试复用 MV60 探针及既有隔离桌面工具。

移除三层整幅正弦波轮廓，保留晨雾与钟楼，延长岸边倒影，添加沿日月投影的短碎光。下部才计算雾层与水纹，边缘复用原有浮尘的单元和时钟。首稿水面出现矩形接缝，最终用整数网格种子稳定插值。实看中间留白，无横跨两平台的连续亮边。

## 证据

- 基线 E:/godot/qa/mv67-art005-before-1798663764437
- 首稿 E:/godot/qa/mv67-art005-review-1798663813208
- 定稿 E:/godot/qa/mv67-art005-final-1798663858924

三版均运行 python -B tests/beta_sprint/mv67_art005/run.py 加未占用的新证据目录。复核命令如下。

    python -B tests/beta_sprint/mv67_art005/verify.py E:/godot/qa/mv67-art005-before-1798663764437 E:/godot/qa/mv67-art005-review-1798663813208 E:/godot/qa/mv67-art005-final-1798663858924

compare.png 和 resize.png 依次为基线 D3D12、最终 D3D12、最终 GL。原图和 run.log 在对应渲染器目录。receipt.json 记录采集基线和实际脚本摘要。

## 实测结论

官方 Godot 4.7.2，RTX 5060 Ti，隔离桌面与临时存档。L01、L04、S01、S05 两世界，1280×900，另含 S05 1920×1080 和空间章 960×720。每版每端 32 图。最终 16 对减弱动态截图全图像素一致，恢复后相位继续，正常水面有变化。S05 四张对应图在高度 78%–88.5% 横带上 GL 与 D3D12 各通道平均绝对差最大 0.569/255。未覆盖全关卡或长时间漂移。前景既有 GL 明暗差异保留。

独立启动的 GL 视口 30 帧中位数从 0.208 到 0.436 ms，故追加同进程交替对照。用 run.py 加新目录和基线证据目录两个参数执行。核验命令如下。

    python -B tests/beta_sprint/mv67_art005/timings.py E:/godot/qa/mv67-art005-perf-1798663940823 E:/godot/qa/mv67-art005-before-1798663764437 E:/godot/qa/mv67-art005-final-1798663858924

S05 静止场景每端依次旧新新旧新旧旧新，每段预热 15 帧采集 20 帧，各版 80 帧。视口 GPU 中位数 D3D12 从 0.161 到 0.147 ms，GL 从 0.316 到 0.342 ms，GL P90 从 0.456 到 0.507 ms。GL 有小幅开销和计时波动，数据包含整个场景。未测低端硬件与打包帧率。Integration PENDING_00，Human QA PENDING。
