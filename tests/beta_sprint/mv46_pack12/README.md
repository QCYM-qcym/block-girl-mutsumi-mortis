# MV46 Windows 原生交付演练

源提交 `15a18bdcc8ca3ba7db33b95ef08b1f10dccb38e1`。仅本轮 QA，未发布。00 可挂载 `E:/godot/qa/mv46-pack12-export01/trial/Mutsumi.pck`，同版本编辑器在导出根下的 Godot_v4.7.2-stable_win64.exe。请用独立临时 profile 和新的证据目录。

| 文件 | SHA-256 |
| --- | --- |
| Mutsumi.exe | d34d36f3be1a6c49c56525ae86469b92e4f417ddf0b43cf00dd80c385c4b0562 |
| Mutsumi.pck | b3d023d77ef14641b1358cd7b2f6de0d0809aac612654e0459905b5692e05ee6 |
| Mutsumi-Win64.zip | 7def300a475949ac7b9b17e871f14f8902d6c9925a9fabf583d07b2a0ad6bc76 |

以下为实测命令。原输出目录保留供复核，重跑须换全新目录。check_native.py 绑定本次 PCK，重新导出的候选若字节不同会拒绝启动。

```powershell
python -B tools/mv31_export12/export.py --cache E:/godot/tools/mv30-godot/4.7.2-stable --tpz E:/godot/qa/mv31-pack12-1798572613893/templates.tpz --commit 15a18bdcc8ca3ba7db33b95ef08b1f10dccb38e1 --output E:/godot/qa/mv46-pack12-export01
python -B tools/mv36_delivery12/delivery.py build --root E:/godot/qa/mv46-pack12-export01 --source-sha 15a18bdcc8ca3ba7db33b95ef08b1f10dccb38e1 --output "E:/godot/qa/mv46-pack12-zip01/离线 演练"
python -B tools/mv36_delivery12/delivery.py verify --root E:/godot/qa/mv46-pack12-export01 --source-sha 15a18bdcc8ca3ba7db33b95ef08b1f10dccb38e1 --output "E:/godot/qa/mv46-pack12-zip01/离线 演练" --extract "E:/godot/qa/mv46-pack12-zip01/中文 解压"
python -B tests/beta_sprint/mv46_pack12/check_native.py --root E:/godot/qa/mv46-pack12-export01 --zipdir "E:/godot/qa/mv46-pack12-zip01/离线 演练" --extracted "E:/godot/qa/mv46-pack12-zip01/中文 解压" --evidence E:/godot/qa/mv46-pack12-zip01/private01
```

MV31 导入及导出成功。原生无图形菜单 90 帧退出码 0，1.457 秒，退出时报告 2 个 ObjectDB 实例泄漏。编辑器挂载同一 PCK，探针十关、五张地图烘焙通过，资源缺失 0。逐关 15 帧退出码均为 0，除 L03 外九个进程各报告 4 个 ObjectDB 实例泄漏。见导出根 cold.json、probe.stdout 和 scene-*.stderr。

MV36 封装和中文路径解压复核通过。12 个文件包含七份已按固定摘要核对的许可与署名文件，包含独立 FONT-CREDITS.txt 和两份 OFL。未评价授权效力。启动前后解压目录逐文件一致。

隔离图形启动复用 mv38_space009 的私有桌面，不切换桌面、不注入输入。直接从中文解压目录启动 EXE，自动找到相邻 PCK，D3D12 Forward+ 加载默认菜单，120 帧退出码 0，全进程耗时 4.933 秒。日志有三条 RGB8 转 RGBA8 警告，无 ERROR 或 SCRIPT ERROR。见 E:/godot/qa/mv46-pack12-zip01/private01/result.json 及其旁 Roaming/MV31Trial_15a18bdcc8ca/logs/godot.log。临时 APPDATA、LOCALAPPDATA、TEMP 和 TMP 只在测试进程中设置。使用 Dummy 音频、详细日志和自动退出，未验证文件管理器双击、真实音频、人工画面、存档读写或完整通关。手动启动同一版本时会共享该版本的试验进度。
