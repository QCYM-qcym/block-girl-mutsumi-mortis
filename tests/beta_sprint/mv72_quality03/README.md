# MV72 空间章 presentation_goal 独立对照

在 66ea92a06629d73e5fa1f3160a8de25e53ef6562 加本测试的干净工作树运行。Windows、Python 3.11+、官方 4.7.2、D3D12。复用 mv70_quality03 的项目副本方式、mv30_space009 独立桌面和 spatial_formal 的 Shell/Runtime 路线。

~~~powershell
$d = "tests/beta_sprint/mv72_quality03"
$o = "E:/godot/qa/mv72-quality03-$(Get-Date -Format yyyyMMdd-HHmmss)"
python -B "$d/run.py" $o
if ($LASTEXITCODE) { throw "A/B capture failed" }
python -B "$d/audit.py" $o
~~~

两份副本同源，old 用 git show 取 d0d412fbbb6c81802204ded1aca32b60bd887dcb 的四个差异文件，new 取当前版。manifest.head 均为启动工作树 HEAD，实际输入见各自 inputs.json。仅在临时副本给正式 Goal.is_goal 插入入口计数，原规则完整执行。基础版本差异超出这四个文件时需重新审查。两个空档均从 L01 真实通关进入 S01。统计起于 L05 结算后，按下一采样点归属，含自然生命周期、状态和表现调用，排除采样后的对照及缓存探针。

run.py 对比逐步状态、提交数、scope、提示、状态文字、上下接触面及机关记录，仅将随机会话和运行 ID 按出现顺序替换，保留 generation。每次读取直接与正式求值核对，另测返回值深拷贝、历史状态、非法状态。截图仅作实图检查，不要求逐像素一致。audit.py 复核每个新快照一次求值、同快照零次、换界和目标标记。两条命令均成功才算通过。

本轮每版 83 点，6 次换界，10 次通关。S02 闭环回到原格姿态变化，S04/S05 走东南两路。S01 至 S05 分别 81→11、111→15、109→15、103→14、177→25。总计 581→80。仅代表此路线的调用量，未测导出包、帧率或人工体验。
