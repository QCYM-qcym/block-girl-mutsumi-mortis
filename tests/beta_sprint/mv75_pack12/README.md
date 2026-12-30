# MV75 · Windows 离线预演

从昨日 WINDOW_02 源码 c8325a011e3cc9f2cd24b0faed14ab45b5c75bda 到本轮 b0ed877b03f0a1ba531dd0eee77574791272eff0。仅用于可信的本机导出。以下命令从本分支仓库根执行，先把所有 mv75-pack12-01 替换为同一个未使用的 QA 目录名，每步成功再继续。引擎和 TPZ 由导出器验证。

```powershell
python -B tools/mv31_export12/export.py --cache E:/godot/tools/mv30-godot/4.7.2-stable --tpz E:/godot/qa/mv31-pack12-1798572613893/templates.tpz --commit b0ed877b03f0a1ba531dd0eee77574791272eff0 --output E:/godot/qa/mv75-pack12-01/native
python -B tools/mv36_delivery12/delivery.py build --root E:/godot/qa/mv75-pack12-01/native --source-sha b0ed877b03f0a1ba531dd0eee77574791272eff0 --output "E:/godot/qa/mv75-pack12-01/离线 演练"
python -B tools/mv36_delivery12/delivery.py verify --root E:/godot/qa/mv75-pack12-01/native --source-sha b0ed877b03f0a1ba531dd0eee77574791272eff0 --output "E:/godot/qa/mv75-pack12-01/离线 演练" --extract "E:/godot/qa/mv75-pack12-01/中文 解压"
python -B tests/beta_sprint/mv48_pack12/check_native.py --root E:/godot/qa/mv75-pack12-01/native --source-sha b0ed877b03f0a1ba531dd0eee77574791272eff0 --extracted "E:/godot/qa/mv75-pack12-01/中文 解压" --zipdir "E:/godot/qa/mv75-pack12-01/离线 演练" --evidence E:/godot/qa/mv75-pack12-01/graphics
python -B tests/beta_sprint/mv75_pack12/check.py E:/godot/qa/mv75-pack12-01/native E:/godot/qa/mv75-pack12-01/d3d12-02 d3d12
python -B tests/beta_sprint/mv75_pack12/check.py E:/godot/qa/mv75-pack12-01/native E:/godot/qa/mv75-pack12-01/opengl3-02 opengl3
```

## 本轮证据

- QA 根 E:/godot/qa/mv75-pack12-01。native/origin.json 记录 4.7.2、TPZ 和引擎校验。import.stderr 和 export.stderr 无错误。native/files.json 核对 EXE、PCK 与七份许可及署名。中文空格路径 ZIP 构建及解压 12 文件一致。
- PCK SHA256 39377a546106a20fe84ac36ad68a8efca6ae59340baf8de16b3ed9c1d0681fb5。ZIP SHA256 b1b08b6b2543d6f2d660e1413218a4d0d24b2d91859664db2f7cc22b9a902f7d。
- native/probe.stdout 记录 10 场景、5 张动态地图、148 项媒体加载零缺失。graphics 下的原生 EXE 独立桌面 D3D12 启动 150 帧，4 次 RGB8 转换，阻断项为空。
- d3d12-02 和 opengl3-02 各有 packed.log、resources.txt 与菜单截图。外部脚本用同版编辑器挂载原 PCK，载入新增 9 脚本及 7 个着色器，读取中文指南并对照首关 ID。直接驱动背景模型表→里→表，检查面部材质覆盖，再于新任务尚未回收时解绑，确认线程引用清空。通过 shell 正常退出，两个图形后端均无 ObjectDB 警告。截图只验证背景，未驱动菜单按钮，选中项不随测试切换。
- 限定帧数的无头运行仍有退出警告。cold 90 帧 2 个对象，L01–05、face_lock 和 orientation_loop 各 15 帧 4 个对象。verbose 日志合计 AudioStreamWAV 和 AudioStreamPlaybackWAV 各 15 个。未见 iris 线程泄漏。未覆盖完整通关、全部着色器变体或长时音频，后续集成 SHA 需重新预演。
