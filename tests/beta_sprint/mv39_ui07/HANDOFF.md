# MV39 · 07 主菜单行焦点

基线 `f15e62864a54ab208a266993f570b99022f08f25`，仅修改 `game/shell/visual_02/menu_row.gd` 的绘制和本目录测试。00 可直接接入，不增加字段或资源。参考图为 `E:/godot/qa/mv32-quality03-00-mv38-01/fresh/00_menu_.png`。

原有图标和双世界调色板不变。键盘焦点使用略有错位的双弧、星芒、短曲线和渐淡网点。鼠标悬停仅点亮较淡的短弧和底色。继续游戏有两行文字时，装饰移至第一行标题右侧。禁用按钮仍走原绘制。沿用原生 Button、现有 120 ms 焦点过渡、按压位移及减少动态开关。没有持续动画或输入处理。

页面切换时 Shell 重建菜单行。在行就绪时只认领主菜单 CanvasLayer 的 body 直属按钮。设置页底部、错视实验入口、选关、暂停、结算和确认页继续使用原路径。若将来跨页缓存同一按钮实例，需同步更新此判定。

## 复测

使用 Windows、Python 3.11+、Pillow、Godot 4.7.2 和匹配的缓存。每次运行请给两个全新的目录。启动器复制项目，校验资源和缓存，在私有桌面、独立用户目录、专用临时存档中运行。输入为 Godot 内部事件。基线模式仅在隔离副本中使用上述 SHA 的原版 menu_row.gd。

```powershell
$cache = "E:/godot/worktrees/mv31-integration"
$probe = "tests/beta_sprint/mv39_ui07/run.py"
$base = "E:/godot/qa/mv39-ui07-base-02"
python -B $probe $base --cache-from $cache --base-row
python -B $probe E:/godot/qa/mv39-ui07-final-01 --cache-from $cache --compare $base
```

同一套输入在 960×720、1280×720、1920×1080 和参考图的 1280×900 分别切换表、里。检查悬停、按压、Tab、方向键、Esc、禁用行、焦点归还与热区。另在 960×720 实测第一关暂停回流、继续游戏、新游戏确认取消、减少动态和增强对比。设置通过正式界面应用。

提交前 `mv39-ui07-base-02` 与 `mv39-ui07-visual-03` 各通过 352 项断言。41 对原生画面中，14 对完全相同，27 对仅焦点行和悬停行内有差异。对照按钮矩形、焦点顺序、文案、图标路径和实际动作序列。查看 `rows/report.json`、`rows/process.json`、`rows/changed.json` 和对应 PNG。命名为 `surface_尺寸`、`inner_尺寸`，悬停与键盘切换分别加 `hover_` 和 `keys_`。早期 `visual-01` 的两行文字网点干扰和 `visual-02` 的 1 px 柔光外溢已修正。

固定模拟帧率用于复现截图，不作性能结论。未采集独立 stderr，未做成包或人工验收。最终源码与远端交付凭据保留在外部 QA 目录。
