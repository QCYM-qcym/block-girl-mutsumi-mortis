# MV83 / 005 · 竖向菜单相机回归

测试工具专用。源基线 50db7cc12a42565b5a75202d693afcf83e21101f，复用 MV82 启动器及 mv30_space009 私有桌面。未改相机或设置文件。先接入 00 自适应修正，再从待测仓库根使用新的 QA 输出目录重跑。

```powershell
$evidence = "E:/godot/qa/mv83-art005-" + [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
python -B tests/beta_sprint/mv83_art005/run.py $evidence
```

要求 Windows、官方 Godot 4.7.2（脚本校验 SHA256）、Python、NumPy 和 Pillow。仅用私有项目副本及临时存档。检查 receipt.json 的相机 SHA 和 Git HEAD、protected.json 七项保护文件、两份 run.log、frames.csv、bottom.png、summary.json。退出 0 且 160 帧完整、failed=0 方可认定本工具通过。退出 1 且存在完整 summary.json 表示发现失败采样。缺报告、引擎错误或 Python 异常按工具运行失败处理。单独重算可用 review.py 加已有证据目录。

## 覆盖及判断

- D3D12 Forward+、GL Compatibility 分别固定模拟 60 Hz，正式主菜单减少动态。900×900 → 900×1080 → 1920×1080 → 900×1200 → 1920×800，共四轮。各站先改实际窗口客户区，后经菜单按钮信号换世界，两个事件都采第 1、12 个 post_draw。奇数尺寸数使下一轮角色互换。每个尺寸、世界、事件、帧号、后端组合各 2 次。原图来自真实 SubViewport，排除 UI 遮盖。未测系统拖拽、DPI、连续动画及导出包。
- BAND 从底向上连续横向纯色 RGB 行数，要求 0。NEAR 检查底行中心近面射线起点 y>0。两者独立，避免用底栏遮盖。FLOOR 比较底部 96 行与同尺寸同世界首次第 12 帧，以及同事件首尾。pair_changed 和 pair_floor 在第 1 帧行显示同一事件首尾差异，changed 和 floor_diff 对照首次稳定帧。同事件首帧虹膜已就绪时与第 12 帧整图不同标 UNSTABLE，首帧虹膜未就绪时仍严格比较底部。第 12 帧虹膜未就绪标 IRIS。跨轮次整图差异只记录，不推断为相机漂移。
- DRIFT 同尺寸跨轮次、跨世界、跨首尾逐项比相机原点、正交尺寸、偏移、近面和基向量，容差 0.0001。另查对初始 (0,3.2,10) 的横向偏移。BASE 要求方窗及横屏回到沿光轴 7 单位。竖窗没有指定退距常数。尺寸、世界层与背景色、减少动态和数值有效性单独核验。

## 本次实测

E:/godot/qa/mv83-art005-run-1798676982681，官方 Godot 4.7.2 / RTX 5060 Ti。双引擎进程各完成 80 帧且无错误警告。最终 review.py 复算返回 1，160 帧中 96 PASS，64 BAND|NEAR。900×1080 露底 55 行、900×1200 露底 115 行，两者各 32 帧均复现。方窗、横屏及超宽屏纯色带均 0。80 对同事件首尾 RGB 一致，160 帧虹膜就绪，跨轮次同尺寸相机最大漂移 0。七项保护散列相符。初版严格按跨轮次整帧相同判定时共报 77 帧异常，复核发现额外差异仅 1–8 个非底边像素，遂保留独立计数并收紧同事件首尾判定。未调整 BAND 或相机阈值。

本分支仅测试工具，未应用自适应修正。修正后由 00 运行以上命令。基线回归 RED，修订后 NOT_RUN，Human QA PENDING。
