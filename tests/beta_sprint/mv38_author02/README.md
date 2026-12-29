# MV38 Owner 02 独立 PCK 隐私检查

在仓库根使用 Python 3.14+ 标准库 compression.zstd。仅对可信本地构建运行，无需 Godot、MV37 工具、项目副本或收据。读取 PCK 并向 stdout 输出一行 JSON，不写包、不提取文件、不启动游戏。脚本可单独复制到 CI。

```powershell
python -B -m unittest discover -s tests/beta_sprint/mv38_author02 -v
python -B tests/beta_sprint/mv38_author02/privacy.py $packPath --sha256 $expectedSha
exit $LASTEXITCODE
```

在导出后、生成交付 ZIP 前传入本轮独立 PCK 文件路径。可省略 --sha256，提供时使用可信构建收据中的本轮值。调用方单独保存 stdout 和返回码，按下表处理。参数语法错误由 argparse 在 stderr 提示，返回 2。

| 返回码 | status | 处理 |
|---|---|---|
| 0 | CLEAN | 已检查的规则无命中 |
| 1 | FLAGGED | 暂停交付，核查路径、疑似凭据或敏感文件 |
| 2 | INCOMPLETE | 读取、摘要、容器或解压出错，无法给出完整结论 |
| 3 | REVIEW | 仅邮箱形式或二进制路径线索，人工核对后由 00 决定 |

findings.index 从 0 开始，按 PCK 原始目录顺序定位，不按文件名排序。报告不输出路径、包内文件名、命中文字或上下文。勿将 3 自动转为 0，也勿以旧包的条目序号作为后续包白名单。

## 实测

基线 4d0eaf6f09fbd6b23e994a2201b80b3352d28842，原 mv37-00-export01 的 trial/Mutsumi.pck 与 files.json 中 SHA-256 1a4902617cf32c371bb57e22e9951c00b491e002db38c9cb484c811ffb7caa45 一致。读取 795 项，180 GDSC、20 RSCC，返回 3。序号 5、19 为场景，73、74 为字体。四项均有邮箱样式，字体另有二进制路径样式。上下文抽查符合二进制噪声特征，未确认私人路径或凭据。报告保存在仓外 mv38-author02-01/scan.json。14 项 CLI 测试通过，覆盖四个返回码、跨块解压、宽字符、URL、损坏帧和报告脱敏。

## 范围

仅支持本批标准 Godot 4.7.2 独立 GDPC v4 flags 2，GDSC 101 和 RSCC Zstd 4096 字节块。包上限 512 MiB，单条及解压大小上限 256 MiB。检查条目名、解压后的内容或普通条目字节，补充去零字节和常见 UTF-16LE/UTF-32LE 盘符规则。模式匹配存在误报和漏报，不递归解码纹理、嵌套容器或全部脚本语义，不验证数字签名、许可、存档行为或图形。MV37 的字体声明复核仍需单独处理。
