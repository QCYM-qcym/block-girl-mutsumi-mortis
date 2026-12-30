# 005 → 00 · MV68 空间章机关

基线 7081f1f153909c36965335efedac4ad0f5c8eaa4，分支 feat/mv68-art005。直接拾取提交，无需额外接线。生产范围仅 mechanism_accents.gd 和配套 gdshader。复用原有 SVG 刻印、材质通道、正式 GateRules 和 MV61 隔离探针，未引入外部素材。

待激活为暖金开锁，正式锁存后两侧闩片内收，改为薄荷闭锁，保留目标数字。错面保持原目标。减弱动态下跳过锁扣回弹。转换点在已提交站位与源面相同且正式 gate_rejection 返回零时闭合双弧，表示与宿主转换提示相同的条件。记录仍为 AUTHORED，不能替代实际操作结果。黄色支承块保留原有类别，仅在已提交位置增加暗色侧圈，离开即消失。岔路起点也可能是反向落点，侧圈只表示当前占用。无目标预测或发光。S05 里世界共用转换和岔路顶面，站上后顶环会被角色挡住，保留侧面岔路和宿主 Space 提示，避免叠加新标志。

## 实测

官方 Godot 4.7.2，RTX 5060 Ti，临时存档与隔离桌面，Forward+ D3D12 与 GL Compatibility。基线和首稿以同一见证路线采集。最终增加错面、重置、减弱动态与 MV30 回归。命令从工作树根执行，run.py 需要未占用的新目录。

- 基线 E:/godot/qa/mv68-art005-before-1798664506413
- 首稿 E:/godot/qa/mv68-art005-study-1798664578528
- 最终 E:/godot/qa/mv68-art005-final-1798664645021

    python -B tests/beta_sprint/mv68_art005/run.py E:/godot/qa/mv68-art005-NEW
    python -B tests/beta_sprint/mv68_art005/verify.py E:/godot/qa/mv68-art005-before-1798664506413 E:/godot/qa/mv68-art005-final-1798664645021

MV30 原测试 271 项通过。五关见证路线共 22 步，每端最终 40 图，38 个共同采样点的角色位置、机关状态、装饰记录和可见支承类别与基线一致。S03 与 S05 分别额外采集错面，均保持 READY 和目标 4。每端 37 个共同采样点的支承投影坐标完全一致。S03_step5 在减弱动态下结算镜头进度不同，未用于同镜头裁切。S05 检查三种起始尺寸及表里四方向。forward_plus.png 和 gl_compatibility.png 每组左旧右新，*_angles.png 为双世界四方向及错面、S02 细节。原图位于各自子目录，receipt.json 记录源码摘要。

未跑全解法排列、打包性能或人工试玩。Integration PENDING_00，Human QA PENDING。
