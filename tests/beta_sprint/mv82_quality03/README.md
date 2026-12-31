# MV82 · 保存警告的两条恢复路径

基线 2489ea5664ead76d41a492a86d20102975ae09e7。复用 MV80 的主档句柄保护、真实 L01 路线、完成观察及冷启动检查，MV30 独立桌面。Windows Python 3.11+，官方 Godot 4.7.2 Forward+ D3D12，1280×900，固定 60 步。Dummy 只核对 Master 状态。仅在新建临时档阻止主档替换。仓库根目录执行。

~~~powershell
$o = "E:/godot/qa/mv82-quality03-$(Get-Date -Format yyyyMMdd-HHmmss)"
python -B tests/beta_sprint/mv82_quality03/run.py $o
~~~

1. PASS。首次通关写入失败后重玩。暂停设置预览减少动态，Esc 退出、立即继续；重新暂停并应用失败后立即取消。三个点都应保留警告及未写入进度。解除冲突，重新打开设置应用减少动态，立即继续，再暂停。两点均无旧警告，主档含完成与解锁。
2. FAIL。此时没有待写进度。再次锁定本次主档，游戏中按 M，真实写入失败。暂停设置预览静音再取消，原警告应保留。解除冲突，重新打开设置开启静音并应用。主档与内存已一致，Master 已静音，store.last_error 为空。暂停页、快速返回主菜单、再等 120 帧均显示旧替换失败警告。
3. 冷启动核验同一主档、静音和减少动态生效，Continue 正常，L02 可进入，L03 未解锁。没有丢档。

证据 E:/godot/qa/mv82-quality03-branch01。report.json 含 10 个界面及主档快照。process.json 中 settlement_checks_passed=true，stale_status 命中 mute_saved、menu_saved、menu_settled。85+12 项流程检查通过，两个 Godot 进程退出 0，无脚本诊断，专项按设计退出 1。当前探针识别现行中文替换失败文案。

game/shell/game_shell.gd 的 handle_shell_input 在 KEY_M 保存失败时调用 view.set_status，未改变 dirty。game/shell/game_feel_host.gd 的 _save 成功分支仅在 dirty 为真时清除状态。建议 00 单独跟踪当前提示是否来自保存失败，并在成功写入同一档案后清除该提示，保留取消、失败及无关通知。未改生产，未覆盖其他写入故障和导出包。
