# 低动态换界逐帧复核

基线 a038d09312af298c1641d871841ce949672b80bd。复用 mv34_inter001 的真实 Shell、输入和截图探针，在 Windows 私有桌面用临时解锁存档运行官方 Godot 4.7.2、D3D12 Forward+、固定 60 帧模拟。无系统输入。人工试玩 NOT_RUN。

在仓库根目录以 Python 3.11+（NumPy、Pillow）执行，输出目录须为新目录。

    python tests/beta_sprint/mv35_inter001/run.py E:/godot/qa/mv35-inter001-repeat
    python tests/beta_sprint/mv35_inter001/pixels.py E:/godot/qa/mv35-inter001-repeat

设置页保存减少动态，S01 按 D、S05 按 S D W A，到达转换点后分别按两次 Space。每次取连续 27 个 frame_post_draw，编号 00 至 26，01 输入，08 实际提交。按世界分别与 00、26 对比 RGB，校验截图哈希、尺寸和连续帧号。

## 结果

实测目录 E:/godot/qa/mv35-inter001-frames-02，report.json SHA256 为 3caf5074785bb06f370b3cd205dedb984ca73ef5652897919bb3095166101615。导入与运行退出 0，9529 项检查无失败。严格像素检查退出 1，详见 pixels.json。两种分辨率 1280×720 和 960×720 的结果相同。

|关卡与方向|正交尺寸|08 差异像素数|09 新增路面标记|
|---|---|---:|---|
|S01 表到里|8.411 → 5.928|0|无|
|S01 里到表|5.928 → 8.411|12561|source|
|S05 表到里|8.411 → 13.938|3184|return|
|S05 里到表|13.938 → 8.411|15612|east、south|

P1 在所测路径通过。216 帧中上轮露底色 RGB(147,188,190) 命中为零。可见平台和角色边界在视口内，同世界镜头与标记布局稳定，世界、目标文案和背景同步，左上 400×130 区域无残帧。未覆盖其他比例、硬件或全部操作路线。

P2 路面闪色可复现。仅 08 有差异，09 至 26 全图稳定。对照 on_S05_960_reverse_08.png 和同名 09，蓝色块下一帧才覆盖白色石面。road_finish_09 标记同步晚一帧。path_finish.gd 在 bind 和 _process 中刷新 next_pass，建议由画面负责人在换界几何重建完成后、首次绘制前同步刷新，再以严格像素检查归零为验收条件。未修改生产代码。
