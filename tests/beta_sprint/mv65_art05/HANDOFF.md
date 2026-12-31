# MV65 主菜单窗景 · 05 → 00

基线 ebd95c0dd83a457da30b822f48e5f7c0c2306cf0。只需接收 showcase_ground.gdshader，保持原材质接口。复用 MV60 Art05 的 stage.gd、run.py、compare.py 和 mv30_space009 私有桌面验证。新增静态枝叶、晨光、月牙、星点与薄云，无时间动画、循环、新贴图、几何或场景接线。细节限定于上部左窗。小尺寸晨光刻意柔和。

基线 E:/godot/qa/mv65-art05-1798661843875
候选 E:/godot/qa/mv65-art05-1798661941761
候选 review.png 为同尺寸前后对照，windows.png 为窗景原像素裁切。复测从仓库根目录执行 python -B tests/beta_sprint/mv65_art05/run.py E:/godot/qa/mv65-art05-NEW，使用未占用的后缀。python -B tests/beta_sprint/mv65_art05/compare.py 旧目录 新目录。

Godot 4.7.2，RTX 5060 Ti，GL Compatibility 和 D3D12 Forward+，960×720、1280×900、1920×1080，两界正式菜单共十二组。减少动态下额外六帧的背景子视口像素一致，角色采样区与基线逐像素一致。下方 65% 画面十一组完全相同，一组红通道最大相差 1/255。窗口采样区最高 147/255。未测试普通动作、打包、低端显卡耗时或整合后的 UI。
