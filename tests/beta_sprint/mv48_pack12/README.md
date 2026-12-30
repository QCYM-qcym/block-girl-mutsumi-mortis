# MV48 原生解压包验收

00 在同一接收工作树内先完成 MV31 导出和 MV36 封装、解压。使用 Windows x64 和 Python 3.11+。将下列四个输入换成此次可信导出根、导出时的完整小写 Git SHA、解压目录（或其中的 Mutsumi-Win64）和全新仓外证据目录。可选 --zipdir 指向 ZIP 和 .sha256 所在目录，同时验证原始压缩包。

```powershell
python -B tests/beta_sprint/mv48_pack12/check_native.py --root $exportRoot --source-sha $sourceSha --extracted $extracted --evidence $newEvidence --zipdir $zipFolder
python -B -m unittest discover -s tests/beta_sprint/mv48_pack12 -v
```

MV32 已覆盖私有桌面启动、设备、菜单和警告检查，但只复制 trial 中两个文件。这里复用 MV46 的解压目录比对与私有桌面启动器，调用 MV36 checked_payload 校核来源、模板、逐文件摘要、PCK 存档标识、七份声明、当前中文说明和校验表。预期 PCK 来自给定导出根。版本不匹配或多出文件会在启动前失败。按当前工具生成的完整清单验收，旧版说明不能混用。

脚本在证据目录下复制已验证的完整目录，复核后运行其中的 Mutsumi.exe，独立设置 APPDATA、LOCALAPPDATA、TEMP、TMP。与 MV32 一样，要求原生进程退出码 0、图形设备和正式菜单加载记录，仅允许已知的 RGB8 转 RGBA8 警告。运行后再次核对副本及原解压目录。以退出码和 result.json 的 PASS 判定，失败时查看终端及私有日志。启动前拒绝不会生成证据目录。证据含可执行副本和日志，不入库。

## 演练记录

工具基线 87d1bb99675f874c499fcba10efcffb8bbcd34c0。演练使用 MV46 已导出的游戏和 MV47 新说明 ZIP，命令如下。再次运行需更换证据目录。

```powershell
python -B tests/beta_sprint/mv48_pack12/check_native.py --root E:/godot/qa/mv46-pack12-export01 --source-sha 15a18bdcc8ca3ba7db33b95ef08b1f10dccb38e1 --extracted "E:/godot/qa/mv47-pack12-guide01/中文 解压" --zipdir "E:/godot/qa/mv47-pack12-guide01/离线 说明" --evidence E:/godot/qa/mv48-pack12-native01
```

ZIP SHA-256 cf5cff3858d584de2dd47157c72193798896aa0cdbc3ad26db8ab68f75db8556，12 个文件通过。D3D12 Forward+，1280×720，150 帧，进程总耗时 5.432 秒，退出码 0，三条允许的格式转换警告，无阻断项。四项隔离回归测试通过。未操作用户窗口，未发送输入，未验证文件管理器双击、画面正确性、真实音频或通关。00 的新候选仍需按实际 SHA 重跑。
