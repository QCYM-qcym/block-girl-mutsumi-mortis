# MV79 · 结算到下一关及末关返回主菜单

基线 `23b01104e83390283e41f811c5e4eae8397e319f`。只新增测试。run.py 仅在全新 QA 副本内应用候选修改。沿用 MV67 的真实 Shell 按钮、正式解法、弱引用追踪和 MV62 三总线采集。每轮完成十关，九次 Next、一次 S05 主菜单。交替使用两种停留时间，按键前均验证仍在播放完成曲。

## 复测

Windows、Python 3.10+、NumPy。官方 Godot 4.7.2 校验哈希后使用隔离桌面、临时用户目录、headless 与 Dummy。仓库根目录串行运行，每次替换为新标签。

```powershell
$d = 'tests/beta_sprint/mv79_audio11'
python -B "$d/run.py" baseline02
python -B "$d/run.py" candidate02 candidate
python -B "$d/analyze.py" E:/godot/qa/mv79-audio11-baseline02 E:/godot/qa/mv79-audio11-candidate02
```

## 指标

- dwell 是 Goal 至按键标记的毫秒数。load 为按钮操作至下一帧的墙钟时长，last_tail 是原完成曲最后一次观测到活跃的时刻，release 为弱引用失效的首次观测时刻，均从按键起算。播放器曲线约每 50 ms 采样，核对同一播放实例、单调淡出、没有重复同名播放器和稳定后的声部集合。max_active 计入表里两条同步轨及可能保留的原完成曲。
- master80 / music80、master60 / music60 分别为按键至动作返回后 900 ms 内低于对应负 dBFS 阈值的最长连续时间，按 10 ms 双声道 RMS 网格统计。before、early、late 为按键前 200 ms、后 300 ms、后 700–1000 ms 的音乐 RMS。low/high 与 post_min/post_max 分别以按键、动作返回为起点，统计九个 100 ms 音乐窗口极值。peak 为 Master 采样峰值。
- Dummy 块长约 92.9 ms，两轮加载时长与混音块相位会变化。数据用于定位低谷，不代表实体设备试听或感知阈值。测试覆盖仍在播的结算，不覆盖玩家停留到曲目自然结束。

## 实测交接

证据 E:/godot/qa/mv79-audio11-baseline01 和 E:/godot/qa/mv79-audio11-candidate01。每轮 257 项通过，正常退出，无诊断或弱引用残留。两轮各自的 audit.json 含逐次播放实例、增益曲线及释放时间。未发现同名曲目双播。

| 指标 | 基线 | 候选 |
|---|---:|---:|
| L01 → L02 低于 −80 dBFS 的 Master / 音乐 | 70 / 70 ms | 0 / 0 ms |
| S05 → 菜单低于 −80 dBFS 的 Master / 音乐 | 80 / 80 ms | 0 / 0 ms |
| 出现低于 −60 dBFS 音乐窗口的交接次数 | 9/10 | 0/10 |
| 交接后最弱 100 ms 音乐窗口 | −60.40 dBFS | −49.80 dBFS |
| 全部交接窗口最高 Master 采样峰值 | −23.86 dBFS | −23.86 dBFS |

候选保留同一完成曲并单调淡出，与新表里双轨短暂交叠，末关仅与菜单曲交叠。旧完成曲播放实例从按键起 512–734 ms 观察到释放，包含加载及混音回收，不能当作淡出时长。稳定后每关仅有目标双轨，菜单仅一轨。

## 建议给 00

候选复用现有 clear_for_classic_replay 的 450 ms 释放逻辑，不新建播放器或改音源。精确试验改动见 run.py，限候选副本。基线切入 PLAYING 时同步清理完成曲，探索音乐从低增益入场，末关返回也先清理再从零淡入菜单。建议 00 在确认下一关成功进入或末关明确返回主菜单时才传递交接意图，避免旧经典关解绑再次清理。空间关仍用独立探索导演，Shell 不要在同一交接中以 none 取消尾音。末关仅允许当前一次菜单入场延续尾音。

副本为验证可行性，临时放宽了 AudioDirector 对 menu 的中止条件。正式接线建议做成显式一次性参数，保留无关菜单跳转的原清理语义。未验证保存失败、淡出中再次导航和自然播完，不能直接把副本替换脚本当作生产补丁。
