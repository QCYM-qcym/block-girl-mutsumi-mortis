# MV60 / 12 · MV51 退出诊断交接

**结论**　四个对象来自两路循环音频。直接退出时各有一个 AudioStreamWAV 和一个 AudioStreamPlaybackWAV 仍在 ObjectDB。常规卸载并返回菜单后，所测对象均释放。第二章暂停同帧请求退出也偶发警告，不能将问题完全归为导出工具噪声。

代码基线 b90cff71155519c512a0c83b149800dec9a4df35。实际 MV51 包来自 c8325a011e3cc9f2cd24b0faed14ab45b5c75bda，两者仅差 docs/beta-sprint/mv30/WINDOW_02.md。PCK SHA256 6e44d30c5f1d0487a0833eeea74057d6008a585d1adb0865990c32c077f0bc91。只读复核原始十份 scene 日志，使用官方 4.7.2 编辑器挂载仓外 PCK 副本。每进程私有 Windows 桌面、headless、Dummy、独立临时 profile。无输入、图形或真实设备听测。复用 mv38_space009 启动器和 mv37_audio11 的弱引用、无符号 ID 对照方法。

| 场景 | 实测 |
| --- | --- |
| MV51 既有证据 | 原生 cold.stderr 为空。十个单场景中九个报告四对象，仅 orientation_loop_lab 未报。历史日志没有活动 ID 探针。 |
| 单场景加载 15 帧后直接 quit | 8/10 复现。五个经典关、三个空间关。每次泄漏的四个 ID 与退出前记录的两个 stream 和两个 playback 完全相同。 |
| 同十关 queue_free 后逐帧等待弱引用失效 | 10/10 无退出警告。四个对象均失效，观测 32–321 ms，含帧调度时间。 |
| Shell 菜单、L01 游戏中及暂停、空间 face_lock 游戏中 | request_quit 完成，无泄漏警告。菜单快照有 music:menu，当前包未复现 MV37 菜单音频缺失。 |
| face_lock 暂停后同帧 request_quit | 2/5 报四对象，均匹配 music_surface、music_inner 及其播放实例。两次都打印 GRACEFUL_END，进程退出码 0。 |
| face_lock 暂停 250 ms 后退出或恢复后退出 | 直接退出 0/3 报警，恢复后退出 0/1。样本有限，不能推断特定延迟必定有效。 |
| 返回主菜单 | L01 四轮，face_lock 四轮及暂停后四轮。每轮四个关卡对象均失效，4–135 ms，菜单音乐恢复。仅跟踪关卡子树，不是进程内存长期测试。 |

**定位**　game/polish/p01_audio.gd 的 ambience 是 amb_surface 和 amb_inner。正式 Shell 的 game_feel_host.gd 会暂停这两路并托管音乐。第二章 spatial_audio_bridge.gd 调用 game/feel/audio/audio_director.gd 的 set_music，探索时同时启动表里循环。清理时 close / clear 停止播放器。game/shell/game_feel_shell.gd 的 request_quit 调用 _leave_level，等一帧及 0.12 秒后结束。观测与卸载、音频混音及进程结束之间的时序差异相符，尚未定位引擎内部持有者。未观察到这些对象跨轮滞留或导致进程失败。未验证存档完整性、真实操作发生频率或独立 Release EXE 的暂停退出。

**建议 00 / 11**　保留直接退出烟测及原始 stderr，另将正常卸载与暂停立即退出纳入生命周期回归。优先检查暂停时停止两路播放器的顺序，以有超时的弱引用观测确认释放，区分长驻 Shell 缓存与关卡独占实例。避免直接增加固定延时或全局忽略 ObjectDB 警告。用真实音频后端重复正常菜单与窗口关闭验收。本线没有改生产代码。

## 证据和复跑

E:/godot/qa/mv60-pack12-01、-02、-03 各有 results.json、实际 exit.gd 副本和逐进程 stdout/stderr。共 38 次，子进程均退出 0，无脚本错误。01 的初版驱动在第 26 次遇到暂停退出警告后停止，02 补齐空间关循环及等待对照，02 中 pause 标签含 250 ms 等待。03 新增四次同帧复测。重点查 01/pause-spatial_face_lock_lab.stdout 与 03/pause-2.stdout。ID 以模 2 的 64 次方转为无符号，仅同进程比较。空间关通过临时进度内存解锁后调用 Shell.start_level，无通关推断。

```powershell
python -B tests/beta_sprint/mv60_pack12/run.py FreshA
python -B tests/beta_sprint/mv60_pack12/run.py FreshB --focused
python -B tests/beta_sprint/mv60_pack12/run.py FreshC --immediate
```

每次选择新后缀，输出到 E:/godot/qa/mv60-pack12-后缀。当前驱动收齐后判定执行完整性，退出码 0 仅代表诊断完成。另查 leaks、exact_ids、events 和 stderr。exact_ids 在没有泄漏时为 false。
