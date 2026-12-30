# MV68 · 08 双提示行复核

集成源码 `7081f1f153909c36965335efedac4ad0f5c8eaa4`，官方 Godot 4.7.2 Forward+。普通 1478 项、增强 1480 项引擎检查通过。两组各 100 张实图，900×700 与 960×720。只读复核未发现文字相叠、裁切或 HUD 遮住角色的反例。Human QA NOT_RUN。

|观察|普通|增强|
|---|---:|---:|
|提示与反馈同时可见且同排|48/48|48/48|
|单独反馈|6|6|
|提示与反馈最小框间距|8 px|8 px|
|角色投影与各面板最小轴向分离量|59.45 px|59.45 px|

- S04 起点 H 后按 Space，见 standard/S04_space_900.png。长提示与无落脚点反馈共占约 788 px，两侧各余 56 px。S02 按 H、D、S、Space，见 standard/S02_try_Space_900.png，长句与反馈同排。
- 十关增强模式在两个尺寸的 route 截图均显示第二行。增强 L04 的 route 与 try_W 可对照，操作被拒后第二行让位给反馈，未与页脚重叠。L02、L04、L05 起点 W 后按 Space 的长反馈单独显示。
- 角色最近处为 L03_space_900 左上信息栏。测量使用投影包围框及 HUD 控件矩形。截图按顺序采样，时间并未冻结，例如 S01_try_A 两尺寸间已经发生移动提交，提示随位置更新。未覆盖全部方向、过渡帧或超宽文案换行分支。

复用 mv65_qa08、mv49_quality03 和 mv65_ui07 路线。私有桌面两个临时档仅为直达关卡预置目录解锁，未验收进度。引擎内输入触发反馈，第二章边缘文字须开启减少动效，普通动效下另测转换拒绝。初跑 `E:/godot/qa/mv68-qa08-1798664533798` 因未开启减少动效仅各 90 张，保留作探索记录。

正式证据 `E:/godot/qa/mv68-qa08-1798664589727` 下 standard、enhanced 含原图、report.json、process.json、run.log。根目录 standardedge.png 与 enhancedroute.png 为按关序排列的底栏对照。复跑使用匹配的 mv31-integration 缓存与新目录。

```powershell
python -B tests/beta_sprint/mv68_qa08/run.py E:/godot/qa/mv68-qa08-NEW
python -B tests/beta_sprint/mv68_qa08/audit.py E:/godot/qa/mv68-qa08-NEW
```
