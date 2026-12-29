# Windows 离线试玩 ZIP

00 在 MV31 导出成功并审阅日志后调用。需要 Python 3.11+ 标准库，无需联网。下列路径为示例，替换为本轮导出根、导出时的完整 Git 提交和两个不存在的仓外目录。输入是包含 trial 和各阶段记录的根目录。

```powershell
$deliveryArgs = @('--root', 'E:/godot/qa/export-new', '--source-sha', '31edc69803ef04e0a1e4911eda58b11f94c00466', '--output', 'E:/godot/qa/delivery-new')
python -B tools/mv36_delivery12/delivery.py build @deliveryArgs
python -B tools/mv36_delivery12/delivery.py verify @deliveryArgs --extract 'E:/godot/qa/中文 解压-new'
python -B -m unittest discover -s tests/beta_sprint/mv36_pack12 -v
```

build 检查来源、模板、十关及各阶段记录、PCK 清单、存档目录标识和 trial 哈希，输出 Mutsumi-Win64.zip 及同名 .sha256，自动回读。verify 重新对照可信导出根，拒绝未知条目、重复条目和错序，指定 --extract 时仅向新目录写入固定文件名并逐个复算。任何失败保留现场，勿交付残留目录。工具不启动游戏、不读取玩家存档。

ZIP 内仅有原生 EXE、PCK、六份许可和新生成的中文说明、SOURCE.json、SHA256SUMS.txt。后者覆盖除自身外的十个文件。玩家可用 PowerShell 的 Get-FileHash -Algorithm SHA256 核对 ZIP 与单个文件，完整解压后双击 Mutsumi.exe。同一提交的不同副本共享 MV31 试验存档。

仅适用当前 MV31 的 Godot 4.7.2 标准模板、十关探针和许可集合。若模板、清单或关卡数量变化，先审查并更新工具。来源和检验记录依赖可信的本地导出根，摘要不提供签名认证。路径检查针对常见工作站路径和明文许可，无法证明压缩资源中不存在敏感内容。图形验收及再分发审查另行完成。
