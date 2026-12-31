# MV68 · 空间关重置的出生层混音

基线 7081f1f153909c36965335efedac4ad0f5c8eaa4。仅改空间音频桥和 AudioDirector，Shell、关卡、曲目、总线与 Runtime 未改。与 00 的完成曲清理变更可独立集成。

## 接线

Runtime 重置后提交初始状态，commit_count 回到 0。空间桥在现有 committed 回调里先同步作用域，再核对当前状态与提交参数一致。正常移动和世界转换提交的计数大于零。取消不会单独触发这个重置提交。加载也可能发出零次提交，新的 Director 走原入场流程。

sync_paused_spawn 只在暂停的探索上下文更新目标层和实际混合值，沿用现有淡入包络和音量设置。它不调用 play、stop、seek 或解除暂停。普通切换保留 0.65 秒渐变。暂停期间的直接重置和结算重玩都在恢复前应用出生层。非暂停态的外部重置保持原路径。

## 复跑

在当前目录执行，使用未占用的后缀。复用 MV67 的真实 Shell 路线、弱引用追踪和 MV62 三总线测量。运行器使用官方 4.7.2、私有桌面、临时存档、headless 与 Dummy。分析依赖 NumPy。没有硬件听测或导出验证。

    python -B run.py red01 baseline
    python -B run.py focus01 focus
    python -B run.py full02
    python -B summarize.py E:/godot/qa/mv68-audio11-red01 E:/godot/qa/mv68-audio11-focus01 E:/godot/qa/mv68-audio11-full02

baseline 从精确 Git 基线读取两个音频脚本到临时副本。它和 focus 仅在临时进度中解锁 S01，然后通过真实路线完成。baseline 预期失败。完整回归通过自然解锁完成十关并重玩四次。summarize 保留失败状态，不作为成功判定。每轮 process.json 的 head 是测试时的开发基线，实际两个文件在各自 project 下。

原始目录 E:/godot/qa/mv68-audio11-*，查看 replays.json 中 before、commit 和 after 的暂停状态、增益、播放实例 ID 和位置。commit 在 Runtime 原生提交信号内、空间桥处理之后读取，after 为 MV67 的 1.4 秒稳定点。audit.json 另有 incoming 首帧和曲线，meter.json 和三条 f32 为 PCM 证据。

## 实测

- red01 在 S01 重玩提交时目标已回 Surface，仍以 Inner 为主，两项增益检查失败。focus01 共 44 项通过，重玩和暂停重置均在提交点将 Surface / Inner 从 −83 / −3 dB 改为 −3 / −83 dB，两条播放头分别保持在 3.172 和 5.889 秒（两次重置）。正常切换提交时目标已为 1，混合值从 0 经 0.188 到 1，中途暂停保持 0.188。
- full01 共 369/370 项通过。S01 第二次普通切换的旧检查在记录提交后 622 ms 采到 0.98082，未达 0.99，随后结算采到 1。三次空间重玩均保持原播放实例并正确设置出生层。MV67 的同类时间检查也曾有波动，未修改阈值。完整保留首次结果。
- full02 原阈值 370/370 通过，14 次真实结算，无原生警告。两轮 S01、S03、S05 共六次空间重玩全部在暂停时对齐出生层、保持双轨实例与位置，恢复首帧均为 Surface −3 / Inner −83 dB。两轮上述三个重玩窗口的 Master 近静音分别仍有 80、70、90 ms（MV67 的 10 ms RMS 窗低于 −80 dBFS，S05 按键前完成曲已结束）。这是独立的边界现象，未合入 00 的 Shell 修改。建议 00 合并后以同一命令复测，避免把出生层修正当作断音完全消失。
