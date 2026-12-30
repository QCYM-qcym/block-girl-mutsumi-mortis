# MV75 · 08 设置跨场景回归 · 功能 PASS，视觉 RED

集成源码 `b0ed877b03f0a1ba531dd0eee77574791272eff0`，Godot 4.7.2 官方版，Forward+，900×700、960×720。复用 mv64_qa08、mv37_ui07。私有桌面，两组独立临时槽，每组启动和冷启动各一进程。通过引擎内事件实际通关 L01、解锁 L02。每次失败仅将测试槽写入路径临时指向已有文件下的子路径，正常调用 SaveStore 后恢复路径。失败时原档摘要不变。未接触用户档。Human QA NOT_RUN。

## 07 Game Shell · 两项 P2 候选

1. **失败后可用按钮像禁用**。L02 从起点 W 两次、Space 进里世界，暂停进设置，总音量调至 99%，开启静音和减少动态，触发写入失败。预期可立即重试的操作保留可用文字颜色。实际应用有焦点、应用和取消均 enabled，但两处字形峰值灰度从 238 降至 137，额外等待 50 帧仍一致。编辑后恢复。两尺寸均复现。参见 900/inner_mute.png、inner_failed.png、inner_delayed.png 和 900buttons.png。建议检查 settings_failed 恢复编辑后是否重新刷新 SettingsAction 的标题颜色。
2. **重新预览后静音提示缺失**。接上一步，失败时主总线和减少动态恢复旧值，开关保留草稿，标题隐藏提示符合回滚状态。Shift+Tab 返回总音量再减至 98%，实际 Master 再次静音，静音开关仍勾选但已滚出可视区，标题仍无“已静音”，错误信息只说明原档未修改。两尺寸均复现。证据 960/inner_edit.png 及 report.json 的 inner_failed、inner_edit。建议区分预览已回滚与重新生效，保留未保存警告并明确当前静音状态。核查 _refresh_sound_status 对 error_label.visible 的依赖。

## 已覆盖

- 每尺寸 233 + 108 项功能检查，合计 682 项、42 张 PNG。无引擎错误或警告。主菜单与选关均可进入设置，表世界 0% 与显式静音标识分开。选关 0% 失败后 Enter 直接重试，L02 恢复 100%，里世界失败后编辑再鼠标重试，返回主菜单和冷启动均保留 98%、静音和减少动态。冷启动取消预览恢复原档，Continue 进入 L02 起点，暂停时关闭静音及减少动态，写入失败后 Enter 重试成功。仅核对 Dummy 音频驱动下总线和状态，未听测。
- 双主题设置操作、提示与错误行未见相互遮挡。设置层遮住部分角色，见 900/inner_failed.png，恢复后位置、朝向和世界不变。
- 证据 `E:/godot/qa/mv75-qa08-1798671003803`。四个子目录含 report.json、process.json、run.log、原始图。按钮对照条从上到下为 inner_mute、inner_failed、inner_delayed、inner_edit、main_saved。audit.py 退出 1 为上述两项筛查命中，亮度阈值为本测试启发式指标。实际文件校验和冷启动摘要由 run.py 核验。

复跑需匹配的 mv31-integration 导入缓存、Pillow 与全新输出目录。

```powershell
python -B tests/beta_sprint/mv75_qa08/run.py E:/godot/qa/mv75-qa08-NEW
python -B tests/beta_sprint/mv75_qa08/audit.py E:/godot/qa/mv75-qa08-NEW
```
