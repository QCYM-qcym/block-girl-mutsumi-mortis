# MV47 Quality 03 · 终章与重玩存档冲突

基线 3998fff82096933e131fd7dd9091a5eab18c0c47。保存专项 PASS，整套 FAIL。
主证据 E:/godot/qa/mv47-quality03-02，第一次 -01 保留，不叠加计数。
Windows Python 3.11+，全新目录运行

    python -B tests/beta_sprint/mv47_quality03/run.py E:/godot/qa/mv47-quality03-NEW

固定 Godot 4.7.2 D3D12 Forward+，1280×900，60 模拟帧，独立桌面与临时档。
复用 spatial_formal 的正式十关路线、原生 Goal 回调和 Shell 按钮，未预填进度。
经典关用引擎内部按键，空间关用正式 Runtime 路线。13 次 Goal 含 S01、S05、S04 重玩。
PID 28936 主过程 382 次断言，PID 22636 冷启动 7 次断言，均无断言失败，进程均退出 0。
process.json 的 settlement_checks_passed 为 true。因下述真实脚本错误，passed 为 false，
Python 退出 1。未绕过日志检查。未进行系统输入、人工体验、发布包或强制断电测试。

## 主档替换失败与恢复

每轮进入关卡后，Python 仅在独立 profile 内对已存在的 slot.json 持有 Windows 只读句柄，
允许读和复制，阻止改名替换。完成后聚焦重试按钮并用 Enter 重试，保持冲突，再关闭句柄重试。
report.json 逐阶段记录主档哈希、独立 SaveStore 读回值、内存、标题、按钮和 12 张实图。
下表每格为完成数 / 解锁数。

| 轮次 | 失败时内存 | 失败及带锁重试时磁盘 | 释放后重试磁盘 |
|---|---|---|---|
| S04 首通 | 9 / 10 | 8 / 9 | 9 / 10 |
| S05 首通 | 10 / 10 | 9 / 10 | 10 / 10 |
| S05 重玩 | 10 / 10 | 10 / 10 | 10 / 10 |
| S04 重玩 | 10 / 10 | 10 / 10 | 10 / 10 |

- game/shell/game_shell.gd 的 _on_completed 先改内存再保存。S04 首通失败时下一关可见，
  但冲突持续时点击仍留在结算，start_level 保护新关入口。没有越过持久化直接进入。
- S05 首通时旅程完成和 10 / 10 反映本局，副标题明确尚未保存。两次失败均保留原主档，
  备份匹配原主档，重试按钮保留。只有释放后重试成功才显示进度已保存并清除错误和重试入口。
- 重玩无重复完成或清零。S04 重玩显示重玩下一关。重玩前后数据相同，不能只根据哈希
  推断重试成功，另查 dirty、状态、按钮和完整读回。新进程在 Continue 前核对主档哈希，
  十个完成和解锁 ID 顺序一致，Continue 正确进入最近重玩的 S04。
- 建议 00 如需减少误解，在 dirty 时给下一关增加“将先重试保存”说明，保留当前保存门槛。

## 独立生产问题，交 00

两轮均见相同错误。第二轮 run.log 在第 1329 帧 L03 结算触发 Next 与第 1330 帧 L04
返回之间报 Cannot call method 'get_visible_rect' on a null value，早于 S04 文件锁。
复现用正式 L03 alternate_views 路线完成，结算后立即触发 Next。无需制造存档冲突。

game/shell/level_adapter.gd 的 unload 先 remove_child 再 queue_free，旧节点可仍有效但已离树。
game/levels/mutsumi/batch_01/levels_3d/result_framing.gd 的 _process:41 → _restore:31
→ _sync_backdrop:91 调用 game/levels/mutsumi/spatial_chapter/visuals/world_atmosphere.gd
的 _sync_plane:116，此时 camera.get_viewport() 为空。建议恢复背景前验证旧关卡与相机
仍在树中，并在读取视口尺寸前判空。修复后复跑整套，要求 diagnostics 为空。本线未改生产。
