# MV47 中文试玩说明复核

代码基线 3998fff82096933e131fd7dd9091a5eab18c0c47。仅修改 delivery.py 的 GUIDE 常量。实际 ZIP 使用 MV46 仓外演练根，来源保留 15a18bdcc8ca3ba7db33b95ef08b1f10dccb38e1。未启动游戏、读取玩家存档或发布版本。

| 说明内容 | 正式代码依据 |
| --- | --- |
| 翻滚、转向、切换、重置、暂停、静音 | game/player/grid_input.gd、game/shell/game_shell.gd、experiments/game_feel_01/host/core_lab.gd |
| 第一章自动提示、第二章 H 开关、F 条件 | game/shell/visual_02/play_hud.gd 的 sync、game/levels/mutsumi/spatial_chapter/spatial_level.gd 的 _can_toggle_hint 和 get_hint_presentation、experiments/spatial_puzzle_batch_01/host/spatial_lab.gd |
| 继续起点、新游戏、实验不解锁 | game/shell/game_shell.gd 的 continue_game、start_level 和 new_game，game_feel_host.gd 的 launch_lab 及 level_adapter.gd 的 enter |
| 应用与取消、提示档位 | game/shell/game_feel_host.gd 的 _save 和 _cancel，game/feel/ui/game_feel_ui.gd |
| 目录与文件名 | tools/mv31_export12/export.py 的 stage、game/shell/save_store.gd 的 DEFAULT_PATH、SOURCE.json 的 source_sha |

以下命令使用原导出目录只读输入，重建时另选全新输出和解压目录。

```powershell
python -B tools/mv36_delivery12/delivery.py build --root E:/godot/qa/mv46-pack12-export01 --source-sha 15a18bdcc8ca3ba7db33b95ef08b1f10dccb38e1 --output "E:/godot/qa/mv47-pack12-guide01/离线 说明"
python -B tools/mv36_delivery12/delivery.py verify --root E:/godot/qa/mv46-pack12-export01 --source-sha 15a18bdcc8ca3ba7db33b95ef08b1f10dccb38e1 --output "E:/godot/qa/mv47-pack12-guide01/离线 说明" --extract "E:/godot/qa/mv47-pack12-guide01/中文 解压"
python -B tests/beta_sprint/mv47_pack12/check_guide.py "E:/godot/qa/mv46-pack12-zip01/离线 演练/Mutsumi-Win64.zip" "E:/godot/qa/mv47-pack12-guide01/离线 说明/Mutsumi-Win64.zip"
```

ZIP SHA-256 为 cf5cff3858d584de2dd47157c72193798896aa0cdbc3ad26db8ab68f75db8556。中文路径解压复核 12/12。与旧 ZIP 比较仅说明与 SHA256SUMS.txt 更新，余下十项含七份许可与署名字节相同。说明使用带 BOM 的 UTF-8 和 CRLF，校验通过。MV36 六项和 MV38 八项 unittest 通过。00 可直接接收提交并按原流程用实际新导出根构建。
