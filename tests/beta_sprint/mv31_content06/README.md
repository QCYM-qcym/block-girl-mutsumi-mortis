# 交织的归途 · 内部原型

基线 8bfd7c0f07b2dff840f429229fdc1f9972224662。复用 7d4a050c68dd6c9a6527486c1dbded5c61ec0c6d 的灰盒、局部提示和四路线夹具，迁至实验目录。规则与表现均由当前 L01 的 ContentState、GridInput、3D Presenter 和 visual_02 HUD 提供。原案来自 docs/beta-sprint/l06-preproduction/CANDIDATE.json，标题沿用灰盒去掉暂定后缀的版本。未发现原案与当前玩法冲突。

在已导入的工程副本中用 Godot 4.7.2 打开 experiments/mv31_l06/l06_interwoven_home.tscn 并按 F6。WASD 翻滚，Space 切换世界，Q/E 旋转，R 重置。保留 mutsumi_l06，仅独立试验，不注册章节、解锁、存档或 Continue。00 如需复核，整体取此提交的两个新增目录，无公共接线。

在 Windows 执行 python tests/beta_sprint/mv31_content06/run.py。脚本复用本机 4.7.2，在独立 QA 目录内复制依赖、导入、运行原案查询审计和图形测试。禁用 GUI 及 GridInput 的窗口事件分发，测试仅将构造的 InputEventKey 交给场景内原 GridInput._input。固定 60 Hz 模拟，原动作计时提交。未使用 OS 输入。未运行正式菜单流程、人工盲玩和多尺寸 UI 验收。

## 实测

E:/godot/qa/mv31-content06-d6494c5aa5 下保留 sources.json、content/report.json、graphical/report.json、screenshots.json 和原始日志。原始 PNG 在 graphical 下。首次尝试 mv31-content06-68260ecf26 的窗口属性错误已修正，未计为通过。

- 资源及原查询审计 178 项通过。148 个可达状态均可完成，最少 6 次切换、28 个动作，移除切换、连接或门边均无法到达出口。
- D3D12 Forward+ 实机 461 项通过，40 张截图。正常、远岸 R 重玩、改变镜头各 21 次翻滚，出生切里世界 23 次。各自 6 次路线切换，正常路线另有 2 次连接失效探针。每条各一次 LevelAdapter 完成事件。四条均在表世界 (13,0) 完成。
- 退出告警保留。独立 verbose 对照在 E:/godot/qa/mv31-content06-lifecycle-dee1efc 和 E:/godot/qa/mv31-content06-control-5fa35b2。L06 与未修改的 L01 卸载后退出都报告两个 AudioStreamWAV 和两个 AudioStreamPlaybackWAV，涉及 Ambience。未修改共享音频。截图中出口拱门与角色部分重叠，沿用原遮挡淡化效果。人工可读性待验。
