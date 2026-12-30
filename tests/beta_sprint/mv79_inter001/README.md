# 菜单镜头测试副本

基线 23b01104e83390283e41f811c5e4eae8397e319f。生产文件未改。00 可检查 framing.txt，在 character_backdrop.gd 的 _resize 中仅替换原有的 _camera.h_offset 赋值行，位置在原有 size 计算之后、v_offset 和 _pose 之前。面板宽度沿用 menu_view.gd 的计算，主菜单同样预留，切页不重定位。两个横向范围取自当前模型绕底座轴心的转身、侧倾顶点投影，向外取整。只在可用宽度不足时缩小，再把原中心限制在安全区。更改模型或动作后需复测。

证据 E:/godot/qa/mv79-inter001-base/menu 和 E:/godot/qa/mv79-inter001-c/menu。Godot 4.7.2 Forward+，私有桌面、临时新档、内部事件、固定 60 FPS。每组 781 项检查、168 幅原图、10032 个绘制帧。两主题，待机、转身、侧倾，选关滚动和返回。监控阶段同尺寸切页相机参数与横向锚点恒定。每帧用正交相机与模型局部凸包投影，并以原生顶点截图采样核对。间距按模型投影计算，非透明像素计数。旧报告右侧 20.36 是截图值，逐帧最小值略低。

|宽×高|原左/右最小 px|候选左/右最小 px|
|---|---|---|
|900×900|−13.07 / 20.07|12.34 / 13.84|
|1130×900|−10.39 / 59.50|12.83 / 36.29|
|1152×900|−6.86 / 66.15|12.84 / 46.45|
|1280×900|34.50 / 102.86|34.50 / 102.86|

900 方窗正交尺寸 6.98 → 7.2263，线性尺寸保留 96.59%。其余 11 个宽度尺寸不变。两组同名图 900_1_catalog_lean.png 和 900_1_turn.png 可直接对照。未覆盖其他高度、任意连击或人工验收。只测当前横向居中系数 0.64 适用的窄窗，宽屏另有动态锚点，集成前建议复核宽屏及 900×700。

复用 mv78_qa08、mv37_ui07、mv77 Art005 与 mv31-integration 导入缓存。需要 NumPy 与 SciPy。目录须新建。

```powershell
python -B tests/beta_sprint/mv79_inter001/run.py E:/godot/qa/mv79-inter001-newbase baseline
python -B tests/beta_sprint/mv79_inter001/run.py E:/godot/qa/mv79-inter001-new
python -B tests/beta_sprint/mv79_inter001/compare.py E:/godot/qa/mv79-inter001-newbase E:/godot/qa/mv79-inter001-new
```
