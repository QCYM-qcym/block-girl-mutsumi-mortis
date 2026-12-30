# MV60 Quality 03 · 双分辨率画面对照

在已接收此测试目录的目标 worktree 根目录运行。Windows，Python 3.11+，Pillow。
每次使用全新的输出目录。基线和历史证据只读。

    python -B tests/beta_sprint/mv60_quality03/run.py E:/godot/qa/mv60-quality03-NEW --baseline E:/godot/qa/mv60-quality03-baseline02

去掉 --baseline 可建立新的基线。输出根目录的 960x720.jpg 和 1920x1080.jpg
各有 24 张缩略图。原图在对应尺寸的 forward_plus/ 目录。先检查 manifest.json
中的 passed、import_notes、runs，再按尺寸查看 changes/metrics.json。
每个有变化的点另存三联 PNG，左为原图，中为本次，右为 RGB 差值放大四倍。
changed_pixels 按任一 RGB 通道不等计数，bbox 为原像素坐标，右下界不包含。
mean_abs_rgb 是三个通道的平均绝对差。像素变化需复核，不自动判为产品缺陷。
同名画面若世界、关卡、页面或记录的玩法状态不一致，工具保留对照并以非零退出。
损坏或缺少原图、运行日志异常、路线未完成也会阻止通过。

## 采样

复用 mv48_art05/audit.gd 的正式 Shell、路线与输入，mv30_space009 的隔离桌面。
固定官方 Godot 4.7.2、D3D12 Forward+、60 模拟帧、Dummy 音频。
每个分辨率独立进程、独立临时用户目录，测试用解锁档。按场景等待 30 次绘制后读回视口。
固定路线按顺序采集，选关为列表初始位置，四关均在出生处暂停并恢复。

| 场景 | 每个尺寸 | 内容 |
|---|---:|---|
| 菜单与选关 | 3 | menu0 表世界、menu1 里世界、selection |
| S01 | 5 | 出生、暂停、两步、真实结算 |
| S05 | 10 | 出生、暂停、七步、真实结算 |
| L01、L04 | 6 | 各自出生、暂停、进入里世界 |

S05 的结算只含本次已完成关卡，不能作为十关全通印章基线。
经典关记录格子、视角及朝向，空间关记录 Runtime 状态。固定画面无法评价动作全程、
音效或帧率。未运行发布包、OpenGL、人工试玩或外部输入。标准错误未单独重定向。
请在无其他改动的目标 worktree 运行，输入取实际文件字节，inputs.json 保存复制清单。
需新增资源时先确保目标 Git 索引中已有相应路径。导入单独记录已知 SVG 诊断。

离线比较器自检可单独运行，合成数据仅验证一像素差异和状态不一致的判别。

    python -B tests/beta_sprint/mv60_quality03/test_compare.py E:/godot/qa/mv60-quality03-unit-NEW

## 首次交接

基线 b90cff71155519c512a0c83b149800dec9a4df35 加本目录测试，RTX 5060 Ti。
E:/godot/qa/mv60-quality03-baseline02 的两个进程为 34480、4364。
E:/godot/qa/mv60-quality03-repeat03 为独立复跑，进程为 26772、30188。
两次均 48 张原图，无导入或运行诊断，48 对状态一致，RGB 不同像素数均为 0。
已查看两种尺寸的实图总览。上述重复性仅覆盖当前机型和固定输入。
早期 base01 调试采集不计入正式基线。unit01 一项离线合成测试通过。
