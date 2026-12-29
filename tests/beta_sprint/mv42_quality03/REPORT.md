# MV42 Quality 03 · 暂停设置与提示恢复

基线 61e331ac87d4e5a140d16152a7eea3fe05562329。L01 和 S03 定向通过。
在 Windows 下使用 Python 3.11+，选择新的证据目录。

    python -B tests/beta_sprint/mv42_quality03/run.py E:/godot/qa/mv42-quality03-NEW

证据 E:/godot/qa/mv42-quality03-02，PID 21432，Godot 4.7.2 D3D12 Forward+，
1280×900，固定 60 模拟帧，独立桌面与临时解锁档。356 次断言，40 条状态记录，
12 张 PNG，退出码 0。导入和运行日志无错误或警告，无已检测源文件变化。
report.json SHA256 为 983095ad19a04e50a86ff4c97f86c6cb51309bbd7eea5410ec7ce267fe4a512b。
首次试跑 -01 的脚本方法与父类重名，已改为 inspect_hint，首次结果不计入。

## 复现

1. 进入 L01。Esc 暂停，进入设置，将提示强度调至最少，应用后恢复。按 H，
   再连续向前翻滚三格，到达缺口。目标和按键栏仍在，提示条隐藏。
2. 再暂停进入设置，将滑块调至情境，Esc 取消。确认仍暂停，再 Esc 恢复。
   原档位和存档字节保持不变。按 R 回出生点。重复上述流程，依次应用情境、加强，
   分别预览加强、最少后取消。两个正档的出生提示均为 WASD，缺口提示均为 Space。
   H 不切换经典提示。返回主菜单后继续，保留加强档位。
3. 进入 S03，应用最少，恢复后按一次 H。底栏仍标有 H，但提示条不可见。
   按 S、D、W 激活感应台并离开。预览情境并取消，按 R 重置，再应用情境。
   此时无需再按 H，提示条直接出现，显示出生提示。再按 H 关闭，再按 H 打开。
4. 在情境和加强档分别重复 S、D、W。提示显示面 4 已激活，切换档位预览再取消后
   仍显示当前激活信息。按 R 后恢复出生文字，不再显示激活。回主菜单继续，
   加强档保留，H 开关回到关闭。

## 判定边界

- game/shell/visual_02/play_hud.gd 的 sync 在缓存提前返回之前更新透明度。
  game/levels/mutsumi/batch_01/content_hints.gd 的 update 按局面产生经典提示。
  两个正档在这些局面显示同一提示符合当前实现。
- experiments/spatial_puzzle_batch_01/host/spatial_lab.gd 的 toggle_hint 独立切换开关。
  game/levels/mutsumi/spatial_chapter/spatial_level.gd 的 get_hint_presentation
  在最少档抑制可见性，底栏仍列 H。reset_level 刷新内容但保留开关。
  因此存在按键没有即时可见反馈的体验风险，未判为规则错误或旧文案残留。
- game/shell/game_feel_host.gd 的 _cancel 恢复已保存选项。实测预览不写盘，
  取消后保留原始主档哈希，应用后通过正式 SaveStore 回读档位。
- 使用正式 Shell、滑块键盘事件和按钮 pressed 信号，复用 mv34_inter001 测试基类，
  启动器沿用 mv36_quality03。未测试鼠标命中、跨进程冷启动、其他关卡、发布包或人工体验。
  无系统输入，未单独捕获 stderr，未改生产代码。
