# MV83 · 保存提示来源回归

基线 50db7cc12a42565b5a75202d693afcf83e21101f。Windows、Python 3.11+，在仓库根目录执行。复用 MV82 文件冲突和设置流程、MV80 冷启动检查、MV30 私有桌面和正式 L01 路线。仅对新 profile 的 slot.json 持有阻止替换的 Windows 句柄。官方 Godot 4.7.2、D3D12 Forward+、1280×900、固定 60 步，Dummy 音频仅验证 Master 状态。

~~~powershell
$o = "E:/godot/qa/mv83-quality03-$(Get-Date -Format yyyyMMdd-HHmmss)"
python -B tests/beta_sprint/mv83_quality03/run.py $o
~~~

1. 进入 L01，锁住新档，游戏内 M 保存失败。暂停设置预览静音再取消，预览减少动态再 Esc。两次都应保留原失败信息，预览回滚，磁盘摘要不变。实测通过。
2. 释放文件，继续后再按 M。检查静音已写入且 last_error 为空。游戏画面 m_retry 和再次暂停 60 帧后的 m_pause 仍见旧错误。检查 game_shell.gd 的 handle_shell_input 中 KEY_M 成功分支。
3. 直接调用正式 shell.start_level 请求未解锁 L03，触发非保存类通知。验证关卡、状态、主档不变。普通 M 和设置保存均保留通知。再锁档，真实完成 L01 后直接重玩，暂停并再次触发未解锁提示覆盖保存警告。释放文件，设置应用成功。unrelated_dirty 和 unrelated_resume 两处提示被清空。检查 game_feel_host.gd 的 _save 按 dirty 清空状态的条件。这里是入口级探针，未模拟点击禁用按钮，不表示普通玩家可通过选关 UI 触发。

建议 00 在写入前记录当前提示是否仍属于该次保存失败，M 和设置成功共用清理规则，取消及更晚的其他通知都应保留。不能只按 dirty 判断。

证据 E:/godot/qa/mv83-quality03-status01。主进程 74 项流程及数据检查、冷启动 12 项均通过，两个 Godot 进程退出 0。另有 11 个提示检查，7 通过、4 失败。report.json 的 rows 记录可见性、实际及预期文本和主档；process.json 的 stale_status 同时列出残留与误清。专项退出 1，修复后应为空列表并退出 0。未测导出包、不同语言及其他写入故障。
