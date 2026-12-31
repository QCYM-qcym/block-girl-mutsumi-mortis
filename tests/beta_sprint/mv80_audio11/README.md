# MV80 · 结算音乐显式交接

基线 `756b9d4c25a79fb9d76fcc3a571afe70c58fdd5f`。生产改动限 game_feel_shell.gd、game_feel_host.gd、audio_director.gd。未改音源、总线、存储协议、玩法、项目设置或原始存档。

## 接线

- Shell 仅在同步 Next 或末关结算返回主菜单时记录意图。Next 保存失败不会进入 PLAYING，返回即撤销意图。成功状态切换时清理旧事件和其余播放器，保留仍在播放的原完成曲。末关返回在卸载和状态切换之间避免提前清理。
- Host 只在本次状态路由中跳过重复解绑清理，并为菜单或空间关的 Shell 空音乐上下文显式传递 carry_result。常规 set_music 仍按原条件中止尾音。空间关音乐保留独立导演，经典重玩仍使用原 API，空间重玩逻辑不变。
- AudioDirector 复用已有 450 ms 淡出及暂停语义。自然结束不重播，无新播放器、异步回调或额外存档。下一次普通清理或退出仍立即停止。

## 复测

Windows、Python 3.10+、NumPy。仓库根目录串行执行，每次改用新标签。官方 Godot 4.7.2，隔离桌面、临时用户目录、headless、Dummy。测试使用实际生产代码，分析时校验三份文件均与工作树一致。

```powershell
$d = 'tests/beta_sprint/mv80_audio11'
python -B "$d/run.py" ten02
foreach ($m in 'quit','edge','linger','rapid','expired') { python -B "$d/run.py" "${m}02" $m }
python -B "$d/analyze.py" E:/godot/qa/mv80-audio11-ten02 E:/godot/qa/mv80-audio11-quit02 E:/godot/qa/mv80-audio11-edge02 E:/godot/qa/mv80-audio11-linger02 E:/godot/qa/mv80-audio11-rapid02 E:/godot/qa/mv80-audio11-expired02
```

## 实测

证据 E:/godot/qa/mv80-audio11-*。ten01 复用 MV79 的实际十关解法、按钮、播放实例追踪与总线分析，257 项通过。九次 Next 和一次末关返回的 Master、音乐均无连续 10 ms RMS 低于 −60 dBFS 的窗口。交接窗口 Master 峰值最高 −23.86 dBFS。每次原完成曲单调淡出，未观测到同名双播。弱引用在按键后 517–835 ms 观察到释放，含加载、混音和采样时间，不等于淡出时长。稳定后为表里双轨或菜单单轨。详见 MV79 README 的字段定义。

- quit01 在 L01 结算后将临时 SaveStore 置为只读，验证 Next 失败时同一曲目和存档哈希不变，取消只读后重试、暂停冻结、恢复及再次暂停退出。只读分支未模拟真实磁盘故障。
- edge01 和 linger01 在临时进度开放 S05，经正式路线完成，分别覆盖返回后立即切选关及完成曲自然播完后返回。
- rapid01 和 expired01 覆盖 L01 → L02 后立即暂停返回及自然播完后 Next。Dummy 采集不代表实际设备听感。
