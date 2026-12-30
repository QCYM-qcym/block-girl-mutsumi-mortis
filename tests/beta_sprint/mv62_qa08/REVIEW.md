# MV62 · 08 交接 00 · 两种 720 高度布局

基线 `4079e7833f0239fb4df04bc45f80dcad473f3afc`。已有 mv60-quality03-stage02/manifest.json 记录的是 59f90fd，未代替当前提交。复用 mv60_qa08 的隔离运行器、mv37_ui07 的引擎内事件及既有 L01 路线。独立临时档在两个进程分别实际完成 L01，不改写进度。Human QA 为 NOT_RUN。

**结论**：960×720 与 1280×720 所测路径未见阻断、关键中文溢出、焦点丢失或 HUD 遮住角色与出口。不建议因本专项阻塞集成。

- **P3 · 07**。两宽度完成 L01 后进入关卡选择，章节计数“1 / 5 已完成”末字几乎贴住滚动条。查看 960/earned.png 和 1280/earned.png 中 y=231–247，末字亮笔画分别到 x=296、350，滚动条始于 x=298、352，仅余约 1 px。文字仍可读。建议右端留约 6–8 px，不改变条目热区。
- 菜单：menu、inner_menu、continue。左下工具栏和右下实验入口均止于 y=696，距底 24 px。实验入口距右 24 px。选关 select、earned 的锁定、解锁、最近标记可辨。结算 complete 的下一关标题与副文完整，焦点在下一关，可切换至选关。
- 设置：settings、settings_end、pause_settings。面板左上均为 (24,24)，宽 330/384，高 632。里世界逐项 Tab 到应用，Esc 正确返回。表世界暂停设置取消后焦点回到设置。
- 游戏：surface、l01_inner_bridge_normal、l01_aligned_normal、l01_plate_normal。两尺寸右上暂停距顶、右各 20 px，底部键位条距底 18 px，居中点 x=480/640。里世界拒绝切换反馈与键位条之间仍留 6 px。未覆盖其他关卡、全屏、独立发行包或真实设备输入。

执行 `python -B tests/beta_sprint/mv62_qa08/run.py E:/godot/qa/mv62-qa08-1798659127994`。参数即证据根目录，复跑换同前缀新目录。Windows Godot 4.7.2 Forward+，私有桌面。两进程退出码 0，各 190 项检查通过，各 14 张原始 PNG。report.json 含矩形、焦点、图片摘要，process.json 含 SHA 和引擎摘要。另存 960.png、1280.png 总览与 detail.png 局部对照。仅提交本目录 run.py、probe.gd、REVIEW.md，无生产改动。
