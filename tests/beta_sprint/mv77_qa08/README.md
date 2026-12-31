# MV77 08 设置保存失败复验

基线 357369691bc866892930d106382713d5be00c3c4，官方 Godot 4.7.2 Forward+。900×700、960×720 各跑首次与冷启动，4 个独立进程，1460 项断言，66 张原生 PNG，未见引擎错误和警告。仅进程内事件、私有桌面和新建临时档。Dummy 驱动只核对总线状态，未听测，Human QA NOT_RUN。

原始证据 E:/godot/qa/mv77-qa08-1798672664073。900、960 为首次，900_cold、960_cold 为重启。各目录含 report.json 的 observed、trace、截图哈希，另有 process.json 和 run.log。

## MV75 两项 P2 原场景均通过

- 失败后的应用和取消处于可用状态，应用获得焦点。inner_mute、inner_failed、inner_delayed、inner_again 中两按钮文字区域峰值灰度均为 238，未重现 137 的暗字。键盘 Enter 可重试，鼠标应用和取消可操作。错误行、焦点边框、提示行可读。
- inner_edit 中总音量调至 98%，静音开关已滚出视口，标题仍显示「已静音」。第二次失败后改为非静音再改回静音，inner_unmute 和 inner_remute 与 Master 总线一致。选关 0% 失败后调音乐，select_edit 显示「总音量 0%」。重试成功后返回原页面。
- 正常完成 L01 后在 L02 暂停，里世界重试成功后恢复原位置与姿态。冷启动比对存档摘要和进程 ID，读回 98%、静音、减少动态。主菜单两次失败后取消不改档，Continue 回 L02 起点。暂停设置第三次失败后 Enter 成功解除静音并关闭减少动态。

## 新 P2 候选，07 Game Shell，失败回滚时仍静音却没有说明

1. 以上述静音档冷启动，在主菜单进入设置，关闭静音后应用。用既有测试方法暂将写入路径指到测试文件下的子路径，调用真实 SaveStore，失败后恢复路径。
2. 此时静音开关显示关，标题没有静音标识，错误行只说「无法写入临时存档，原存档未修改。」实际 Master 已恢复静音。调总音量到 97% 再失败仍如此。两尺寸的 menu_failed、menu_again 均复现。
3. Continue 后在暂停设置关闭静音与减少动态，失败后改回静音再失败，再次取消静音再失败。cold_third.png 显示关闭的开关，observed.cold_third 中 saved.muted 和 bus 均为 true，mute 为 false，badge 为空。cold_retry 成功后总线与草稿一致。两个尺寸各命中四处，未见写坏或无法重试。

建议保留草稿，失败时独立说明「预览已还原，当前仍静音」，重新预览后清除此句。原测试按约定要求回滚时隐藏预览标识，故功能通过和这个提示问题可以同时成立。此问题与 MV75 编辑后重新预览缺标识的时机不同。

## 复跑

复用 mv76_ui07 的 expect_state、隔离启动和 mv75_qa08 的主流程、临时档故障、像素检查。需要 Pillow 及匹配的 mv31-integration 缓存。第二条独立筛查在当前基线退出 1，命中上述回滚文案。修改提示后仍需复看图像。

```powershell
python -B tests/beta_sprint/mv77_qa08/run.py E:/godot/qa/mv77-qa08-NEW
python -B tests/beta_sprint/mv77_qa08/rollback.py E:/godot/qa/mv77-qa08-NEW
```
