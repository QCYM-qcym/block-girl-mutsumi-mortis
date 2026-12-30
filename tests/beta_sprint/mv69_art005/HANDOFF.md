# MV69 · 005 → 00 经典关接触阴影候选

基线 89d0b70d97cd21121610ab74cb2f4fea4ff1b22b，分支 feat/mv69-art005。独立模块 game/levels/mutsumi/batch_01/levels_3d/contact_shadow.gd，尚未接入正式宿主。

## 接线

在经典关 l01_presented.gd 的 stone_detail.bind(self) 之后添加一次。五关共用继承链。不要重复创建。

    var contact = preload("res://game/levels/mutsumi/batch_01/levels_3d/contact_shadow.gd").new()
    add_child(contact)
    contact.bind(self)

现有 Presenter 的主方向光已经开启投影。审计 StoneDetail、重建着色器与经典关呈现层，未发现独立的角色近接遮蔽。该模块在稳定石材的实例副本上按角色逆变换计算旋转单位立方体距离，沿石板朝上的实际表面衰减。保留原方向光。无新增平面、纹理、碰撞或角色写入。重复 bind 幂等，退出时归还原材质引用。动作与转镜读取现有 Presenter 的真实显示姿态，静止不重复写入参数。切换世界期间沿用原重建材质，不叠加该暗边。机关、非石材和不匹配的着色器跳过。

## 证据

- 基线 E:/godot/qa/mv69-art005-base-1798665645754
- 首稿 E:/godot/qa/mv69-art005-study-1798665693005
- 定稿 E:/godot/qa/mv69-art005-final-1798665754370

复用 MV60 隔离运行器和 MV33 进程内按键。官方 Godot 4.7.2，临时存档与隔离桌面。每轮运行 python -B tests/beta_sprint/mv69_art005/run.py 加独立新目录。首次探针生成因编码失败，未用于比较。基线与最终的探针差别为增加材质引用及有效接收面断言。复核命令如下。

    python -B tests/beta_sprint/mv69_art005/verify.py E:/godot/qa/mv69-art005-base-1798665645754 E:/godot/qa/mv69-art005-final-1798665754370

contact.png 为 2 倍最近邻裁切，左两列 D3D12 旧/新，右两列 GL 旧/新。各渲染器同名图为原尺寸裁切。JSON 各行依次为任一通道变化超过 2 的像素数、最大及最小旧减新差值、相对脚底投影的最大水平与垂直偏移。

## 结论

建议 00 试接。静止时角色接近占满格子，改善较轻，翻滚和落地时更明显。首稿 GL 脚边偏重，最终强度分别为 Forward+ 0.38 和 Compatibility 0.18。两端各 3969 项检查无失败，39 对采样的游戏状态、姿态、相机脚底投影和转换进度一致，覆盖五关起点、首步翻滚与落地、重置、L01 三尺寸四向、L03 连接跨越及其余四关换世界。8 对切换中采样逐像素一致。L01 960×720 起点变化大于 2 的像素为 202 / 203，翻滚为 629 / 641。原有 GL 角色高光偏亮，未改角色。

风险为依赖 StoneDetail 实际源码插入点，变更后需复测。换世界开始及结束时细暗边随材质切出和恢复，未逐帧验收。未测打包、低配性能与全路径。Human QA PENDING，Integration PENDING_00。
