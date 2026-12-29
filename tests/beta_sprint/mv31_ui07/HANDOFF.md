# MV31 UI07 · 菜单、选关与键鼠导航

Owner 07，工作树 `E:/godot/worktrees/mv31-ui07`，分支 `feat/mv31-ui07`。基线为 `8bfd7c0f07b2dff840f429229fdc1f9972224662`。00 可直接接收本次提交，沿用第一批 Host 的 `recent`、`can_continue` 和 `set_floating_surface(true)`，无需修改接线。

## 改动

- `game/shell/visual_02/chapter_catalog.gd` 依据现有最近关卡、开放状态和可用性给出两行提示。新档只引导选关。可继续时明确从最近关卡起点出发。
- 同目录 `menu_view.gd` 在主菜单标出关卡名和起点。选中章首时，等列表布局完成再让标题与焦点行一起入屏。表、里用青绿或靛紫实心圆标记当前世界，另用外圈表示键盘焦点。所有状态保留 48×48 点击区。暂停、结算、设置隐藏工具栏并从导航移除，返回重建焦点顺序。逻辑高度 648 时收紧菜单上方留白。
- 同目录 `menu_row.gd` 给无指定图标的悬浮入口复用已批准的 `steps.svg`，保留原生 Button 激活和圆角高亮。菜单通过本 Shell 内的悬浮行分组连接跨 CanvasLayer 的左右键和 Tab。
- 本目录 `test_menu.gd`、`run.py`、`HANDOFF.md`。无新增资产、依赖包、项目设置、Host、玩法、存档或旧包修改。

## 本机验证

在已有 4.7.2 导入缓存的工作树运行。每条命令使用独立且未占用的目录，重跑请更换末尾序号。

```powershell
python tests/beta_sprint/mv31_ui07/run.py E:/godot/qa/mv31-ui07-final-forward-01 --render
python tests/beta_sprint/mv31_ui07/run.py E:/godot/qa/mv31-ui07-final-headless-01
python tests/beta_sprint/mv31_ui07/run.py E:/godot/qa/mv31-ui07-final-previous-01 --previous
$env:MV_GODOT='E:/godot/tools/mv30-godot/4.7.2-stable/engine/Godot_v4.7.2-stable_win64.exe'
python tests/beta_sprint/ui_motion_native/run.py --case view --evidence E:/godot/qa/mv31-ui07-final-view-01
```

沿用仓库 `mv30_space009/run_isolated.py` 创建不切换的独立 Windows 桌面。仅 Godot 内部事件，Dummy 音频，独立临时目录。正式 Shell 初始无进度，实测两世界菜单和选关、设置取消、实验入口、暂停、暂停设置与返回，没有创建测试进度文件。最近进度、不可用或未解锁的最近关卡、终章结算使用 View 展示数据。未执行存档读写回归、十关通关、真人操作或离线包验收。

提交前 `E:/godot/qa/mv31-ui07-verify-forward-01` 在 Windows D3D12 Forward+、RTX 5060 Ti、Godot 4.7.2 ed1daf0bf 下 1268 项通过，60 张图。1920×1080、1280×720、960×720 各含两世界的九种菜单状态，额外各两张真实实验关暂停及暂停设置。焦点外圈和选中态分开检查，按像素检查圆内图标。最终提交、复测结果和远端核验见交接回执。

## 保留记录与边界

所有旧证据未覆盖。以下目录相对 `E:/godot/qa/mv31-ui07-`。基线 `baseline-01` 旧测试有一条布局失败，`layout-trace-01` 查明逻辑视口 1152×648，修复后 `view-01` 通过。新增用例在 `red-01` 和 `red-forward-01` 分别记录 418、424 次重复断言失败，初版探针退出码为零但报告判定 FAIL。章首裁切 `header-red-01`、`header-green-01` 各失败四项，改为等待布局后通过。跨层导航 `lab-focus-01` 失败 12 项，修复后通过。

范围外观察供 00 复查。实验场景 A／B／Reset 透过半透明暂停与设置面板隐约可见，见 `960x720_lab_pause_settings.png`。960 宽设置面板内的既有鼠标说明末尾“示。”单独换行，见 `960x720_w0_settings.png`。涉及实验 Host 与共享设置界面，未跨界改动。集成验收由 00 负责，Human QA 未运行。
