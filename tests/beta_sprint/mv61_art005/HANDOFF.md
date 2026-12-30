# 005 → 00 · MV61 空间章六面编号

基线 bd342142f4b0f2b2e5fc14a2412d8225f6e19158，分支 feat/mv61-art005。直接拾取提交，沿用宿主 LocalFaceMarks，无新接线或外部资源。角色模型、动作、碰撞、相机和地图均未改。

复看 mv60-quality03-stage01/960x720/forward_plus/S05_start.png 后，在 numbered_actor.gd 中将 1 移到发际上角，牌宽从 0.352 降至 0.286，其他牌从 0.4895 降至 0.4455（宿主局部单位）。统一深靛色和单层描边，退出时恢复原色。numbered_actor_enamel.gdshader 采用细边、圆角和柔和釉面。保留编号 1–6 对应 +Z、−Z、−X、+X、+Y、−Y，随角色刚性翻转。

## 实测与复核

Godot 4.7.2，RTX 5060 Ti，双端隔离桌面与临时存档。基线及修改后分别从仓库根目录执行 python -B tests/beta_sprint/mv61_art005/run.py 加独立新输出目录。复核命令如下。

    python -B tests/beta_sprint/mv61_art005/compare.py E:/godot/qa/mv61-art005-base-1798658192524 E:/godot/qa/mv61-art005-review-1798658230614 forward_plus gl_compatibility

每版 D3D12 与 GL 各 38 图，76 对截图的角色投影中心一致（取整）。五关入口、各一条见证路线共 22 步、S05 双世界四向及起点三尺寸。检查正式投影姿态、世界可见模型、六面元数据、数字文本、法线和文字上方向。运行日志均至 AUDIT_DONE，无运行警告及错误。receipt.json 绑定实际采集源文件。证据目录 *_start.png、*_faces.png、*_route.png 每组上旧下新，均为原尺寸裁切。

实看 S05 正面牌让出眼睛，顶面 5 和侧面 3 黑边减轻。960×720 远景中 1 仍是最小数字，斜视下笔画较细。未穷举 24 姿态或逐帧评估动作。Human QA PENDING，Build NOT_RUN，Integration PENDING_00。仅交付开发分支。
