# MV73 / 005 菜单近景研究

建议保留现有发丝和皮肤。若后续允许精修，优先评审 B 的 eyes 单项，暂不接线。两角色原生 1024² 面部贴图已有金瞳放射纹、深瞳和双高光。主要弱点在瞳孔上缘与阴影近似，Mortis 主高光比若叶睦暗。B 稍微压深瞳孔并沿原位置轻提反光，保持二者差异。A 的下半虹膜出现偏亮弧带，弃用。原发丝已有明暗束与细丝，候选加密视觉对比、拓宽反光带后，Forward+ 略清楚，GL 纵向条纹却变重。保留原发丝更稳妥。GL 原有发色比 Forward+ 深，本研究未改色彩管理。

## 图证和复核

- 源基线 690ba6c65994e369c66762d2739b9e9560769b2a。沿用 MV71 隔离运行器及项目内素材。首次探针转义解析错误已修复，废弃目录 E:/godot/qa/mv73-art005-study-1798669114855。
- A 为 E:/godot/qa/mv73-art005-study-1798669140047，B 为 E:/godot/qa/mv73-art005-study-1798669186843。先看 B/eye_review.png，左中右为原版、A、B 的眼部单项。B 下 forward_plus_still.png 与 gl_compatibility_turn.png 为原版和眼发组合实验，右侧不是最终建议。原图在每轮渲染器子目录，0 为 Wakaba，1 为 Mortis。
- 运行 python -B tests/beta_sprint/mv73_art005/run.py 后附全新 E:/godot/qa/mv73-art005-* 目录。提交探针为 B。A 原脚本保留在 A/project/audit.gd，权重起点、正弦系数、瞳孔系数、高光混合依次为 0.78、0.11、0.18、0.42。复核命令为 python -B tests/beta_sprint/mv73_art005/verify.py E:/godot/qa/mv73-art005-study-1798669186843 E:/godot/qa/mv73-art005-study-1798669140047。
- 官方 Godot 4.7.2，RTX 5060 Ti，隔离桌面、临时用户目录。直接实例化菜单原有背景组件，1920×1080 取原生视口，静止和菜单转头 24 帧定格，未叠加 Shell。两轮各 2 渲染器 × 2 世界 × 2 姿态 × 5 状态共 80 帧，含原版、眼、发、组合、还原。16 组还原 RGB 完全一致，8 组跨轮原版一致。四项保护散列含两 GLB、背景脚本及项目设置均与各自副本相符。
- B 眼部单项每帧变化 7941–8257 像素，每像素最大通道绝对差的变化区均值 3.63–4.35 / 255。metrics.json 依次为变化像素、峰值、均值和包围范围 xmin/ymin/xmax/ymax。没有添加皮肤镜面光或发光。未验证其他 UV 版、缩放、连续动态闪烁或其他 GPU。测试逐像素回读仅用于隔离研究，不建议直接放入菜单运行路径。

OWNER_LOCAL = PASS · ART_REVIEW = PENDING · HUMAN_QA = PENDING · BUILD / GAMEPLAY = NOT_RUN · INTEGRATION = PENDING_00（仅研究资料）
