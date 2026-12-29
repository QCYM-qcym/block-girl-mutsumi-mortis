# MV43 · 08 重开确认保护复核 · PARTIAL

基线 `a438a1d100994095c0b818b2bfc3b7562c23bb70`，Windows Godot 4.7.2 Forward+，独立私有桌面，Godot 内事件。Human QA 与真实鼠标事件分布 NOT_RUN。未使用用户窗口、旧包、玩家档或系统输入。

## P1 建议阻塞交付 · 07 Game Shell · 同点连续输入可重置两份进度

1. 新临时槽把总音量降至 99%，通过正式菜单开始游戏，经实际移动、世界切换、转视角、机关与 Goal 完成 L01。下一关进入 L02，暂停回主菜单。屏幕显示 1/10、最近 L02。未注入过关标记。
2. 960×720，Enter 打开确认，Esc 返回（测量两页按钮位置）。开始按钮 x=[24,306)、y=[250,306)，下一页确认按钮 x=[24,306)、y=[270,334)。指针保持在交集 (165,288)。预期连续激活原位置不触发不可逆重开。
3. 路径 A：两次独立左键按放，第二击无 double_click 标志，按下间隔 133 ms。路径 B：第二击带标志，133 ms 时仍受保护，266 ms 时再追加一次普通单击。两条路径都触发 new → confirm_new，进入 L01。未进行指针重定位或键盘选择确认。独立槽各复现 1/1，本轮未把其他尺寸的布局重叠推断为已复现。
4. 两条路径原 SHA-256 均为 `7c339f3c022fabe3a0d1978a38861b12ef96a5f9352bcedbf10655a0a0c558c5`。冷启动后 extra.json、third.json 与各自 .bak 均为 `06c34fc10a0dbc83065e651dcf690e71b16b9a6675f1b46d1f4edaff46c8883a`，通关为空、仅 L01 解锁、最近 L01、音量 99%。文件可读，损失是有效进度被替换。未证明系统会将任意物理双击识别为两次单击。
5. 证据：`rapid/earned.png`、`rapid/rapid_pair.png`、`audit/audit_cold.png`、`triple/triple_pair.png`、`reload/reload_cold.png`，对应 report.json 的 observed、actions、trace、loaded、disk。根目录 target.png 为菜单位置对照。visual_02/menu_view.gd 的跨页过滤仅吞带 double_click 的第二击。game_shell.gd 中 new_game 保存后 start_level 再保存，解释了备份也已替换。
6. 建议 07 将确认按钮移出开始按钮原热区，跨页同点连续激活需重新明确选中危险操作，保留键盘取消默认值。复测两条失败路径、主动确认以及常规双击。00 另评估保留重开前恢复点。未改生产逻辑。

## 对照 PASS

- earn → safe 冷读 L02，经继续进入 L02，暂停到选择，最近关聚焦正确，Esc 回主菜单。方向键在开始、继续、选择间往返。
- 960×720、1280×720、1920×1080：长按 Enter 期间送 30 次 echo，释放前仍在主菜单，释放后仅打开确认。默认“保留进度，返回”，Tab 到“确认开始新游戏”。标题与重置解锁、通关、保留设置的说明可读。Esc、两次 Enter、点击保留均回到开始项，主档哈希不变。见 safe 下 *_hold、*_confirm。
- 三尺寸原位带标志双击均仅发 new，间隔 133 ms。*_pair 可见保留项有焦点下划线，确认项同时有悬停底色。1280 与 1920 测点分别为 (192,288)、(220,306.5)。
- 1920 下主动 Enter → Tab → Enter 后 L01 启动，设置保持。cold 新进程选关 L02 锁定。见 safe/explicit.png、safe/restarted.png、cold/locked.png。

## 复跑与交接

工作树 `E:/godot/worktrees/mv43-qa08`，分支 feat/mv43-qa08。执行 `python -B tests/beta_sprint/mv43_qa08/run.py E:/godot/qa/mv43-qa08-1798585491019`，复跑须换全新同前缀目录。依赖基线内 mv37_ui07 的 GUI 和路线辅助、mv30 私有桌面运行器及已核验导入缓存。证据保存在命令末尾路径，sources.json、cache.json、分阶段 process.json、run.log、report.json 与 32 张原始 PNG。七个进程正常退出，249 项检查中 4 条失败（两条风险路径各含一次冷启动核查），运行器返回 1。开发分支只交付本目录 run.py、probe.gd、REVIEW.md。待 00 分派修复与实体输入复核。
