# Windows 离线试玩 ZIP

00 在 MV31 导出成功并审阅日志后调用。需要 Python 3.11+ 标准库，无需联网。下列路径为示例，替换为本轮导出根、导出时的完整 Git 提交和两个不存在的仓外目录。输入是包含 trial 和各阶段记录的根目录。

```powershell
$deliveryArgs = @('--root', 'E:/godot/qa/export-new', '--source-sha', '35c7e3c09b11ffc9012485ff6af114fecdced924', '--output', 'E:/godot/qa/delivery-new')
python -B tools/mv36_delivery12/delivery.py build @deliveryArgs
python -B tools/mv36_delivery12/delivery.py verify @deliveryArgs --extract 'E:/godot/qa/中文 解压-new'
python -B -m unittest discover -s tests/beta_sprint/mv36_pack12 -v
```

build 检查来源、模板、十关及各阶段记录、PCK 清单、存档目录标识和 trial 哈希，输出 Mutsumi-Win64.zip 及同名 .sha256，自动回读。verify 重新对照可信导出根，拒绝未知条目、重复条目和错序，指定 --extract 时仅向新目录写入固定文件名并逐个复算。任何失败保留现场，勿交付残留目录。工具不启动游戏、不读取玩家存档。

ZIP 内仅有原生 EXE、PCK、七份许可与署名文件和新生成的中文说明、SOURCE.json、SHA256SUMS.txt。后者覆盖除自身外的十一个文件。玩家可用 PowerShell 的 Get-FileHash -Algorithm SHA256 核对 ZIP 与单个文件，完整解压后双击 Mutsumi.exe。同一提交的不同副本共享 MV31 试验存档。

仅适用当前 MV31 的 Godot 4.7.2 标准模板、十关探针和许可集合。若模板、清单或关卡数量变化，先审查并更新工具。来源和检验记录依赖可信的本地导出根，摘要不提供签名认证。路径检查针对常见工作站路径和明文许可，无法证明压缩资源中不存在敏感内容。图形验收及再分发审查另行完成。


## MV38 许可核验

示例 SHA 已含 00 提供的 docs/beta-sprint/mv38/FONT-CREDITS.txt。实际导出请选择含该文件的集成提交，原有两份 OFL 保留。缺少独立署名的旧包无法通过当前封装检查。

tools/mv31_export12/notices.json 登记项目声明源路径和摘要，目标为 licenses 下同名文件。Lucide 对应 glyphs.gd，两份 OFL 和独立署名对应两份 TTF，音频说明对应 18 个 exports WAV，另 14 个 P01 WAV 沿用项目 manifest 的 CC0 声明。Godot 两份许可由引擎缓存提供并加 Godot- 前缀。导出前核对这 35 项资产及声明，遇到同名、大小写冲突、摘要不符或未登记的字体和音频时停止。更新依赖时同步复核声明与摘要，不要直接按新输入自动刷新。此清单不判断授权效力。

封装和复核使用 CLI 的 build / verify 或 checked_payload 入口，重新比对固定许可摘要及可信 entries.json 中的受管资源路径。底层 payload 只做收据及文件读取检查。运行 python -B -m unittest discover -s tests/beta_sprint/mv38_pack12 -v 验证新增限制。
