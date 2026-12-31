# MV80 未落盘通关与设置重试共同恢复

MV47 / MV62 覆盖结算重试，MV77 QA08 覆盖普通设置失败及冷启动。本专项将两类失败放在同一未保存的完成记录上。选用 L01 首次解锁 L02，避免重复跑十关。只验证共用正式 Shell 的这条路径。

Windows、Python 3.11+，仓库根目录执行。沿用 MV47 的受限文件句柄和双进程交接，MV30 独立桌面，spatial_formal 的真实路线与完成信号。官方 Godot 4.7.2、Forward+ D3D12，固定 60 步，Dummy 音频，只验证 Master 静音状态。

~~~powershell
$o = "E:/godot/qa/mv80-quality03-$(Get-Date -Format yyyyMMdd-HHmmss)"
python -B tests/beta_sprint/mv80_quality03/run.py $o
~~~

1. 独立空档 New Game。只在本次 profile 内为已生成的 slot.json 持有允许读取、阻止改名替换的 Windows 句柄。正式通关后，主档与备份均应仍等于进入关卡时的哈希。确认内存已完成一次、已解锁第二关、等待写入。
2. 直接重玩，移动后暂停。预览静音与减少动态，应用失败，取消。重新打开重复失败。主档、备份、待写入进度与生效设置不得被草稿覆盖。
3. 只解除文件冲突，在同一设置面板重试。校验真实 SaveStore 同时保存进度和设置、备份仍为原档、恢复操作时姿态未变。JSON 数字解析为浮点数，内存副本也经 JSON 往返后做整档值比较。
4. 第二进程启动后先核对原始主档哈希、完整进度与设置，再按 Continue。检查 L01 从出生点开始，选关可进入 L02，L03 仍锁定。Continue 验证关卡级恢复，不要求跨进程保留临时姿态。

process.json 记录两个进程退出状态、诊断与句柄保护，report.json 保存六阶段内存及磁盘快照、截图哈希，cold.json 保存冷启动和进入 L02 的进度。未模拟断电、实际设备试听或导出包。

## 756b9d4 实测 · FAIL

E:/godot/qa/mv80-quality03-recovery03。正式进程 85 项、冷启动 12 项数据及流程断言通过，两个进程退出 0，无脚本诊断。但三处恢复后状态断言失败，run.py 按设计退出 1。查看 pause_after_retry、playing_after_retry、reopened_pause 三张截图，每处等待 120 个绘制帧。主档已保存，dirty 为 false，store.last_error 为空，旧的「存档替换失败」仍可见，透明度 1。没有发生存档丢失。

建议 00 核查 game/shell/game_feel_host.gd 的 _save 成功分支，成功持久化待保存进度时同步清除 game_shell.gd 的 _save_progress 所设置的旧失败信息，保留其他提示与仍未保存时的警告。复验要求 process.json 的 stale_status 为空，passed 为 true。测试仅识别现行中文替换失败文案。
