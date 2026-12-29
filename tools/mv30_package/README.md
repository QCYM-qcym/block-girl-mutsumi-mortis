# Offline Windows source-playable wrapper (Owner 12)

只封装已有、已由 00 准备好导入缓存的 source-playable `project` 目录，不执行 export，不改游戏、project.godot、旧包或用户存档。构建机需要 Python 3.10+；玩家仅需 Windows x64 自带 PowerShell 5.1，不需要 Steam、Python、已安装 Godot 或网络。不是正式 Release，也不代表 Human QA 通过。

## 构建

在接收本提交的 worktree 根目录执行（输出必须为仓库外全新路径）：

```powershell
python tools/mv30_package/package.py fetch-engine --destination E:/godot/tools/mv30-godot/4.7.2-stable
python tools/mv30_package/package.py build `
  --source-project E:/godot/beta-sprint-builds/beta_native_character_menu_20261029_02/project `
  --engine-cache E:/godot/tools/mv30-godot/4.7.2-stable `
  --output E:/godot/qa/mv30-pack12-NEW/Mutsumi-Offline-Windows-x64 `
  --source-sha 25b17a5cc8901cfeeeb55d841faed67305e658ad `
  --source-label beta_native_character_menu_20261029_02
python tools/mv30_package/package.py verify E:/godot/qa/mv30-pack12-NEW/Mutsumi-Offline-Windows-x64
```

示例 SHA 是上述旧包 README 的来源 SHA，**不是** 本工具或新集成版本 SHA。00 封装新包时必须填其真实来源。`BUILD_IDENTITY.json` 明确来源 SHA 为 Owner 声明值，并保存每个实际复制文件 SHA256；工具不会声称仅凭目录就证明 Git ancestry。旧包附带的身份/QA 材料应由 00 另行归档，不能套用为新包验收。

生成独立目录、同名 `.zip` 和 `.zip.sha256`。目录/ZIP 已存在即失败，不覆写、不删除、不自动重试残留目录。中途失败保留不完整目录供检查，请另选新名字。引擎下载中断同理：保留缓存，另选新目录重新下载，不能混用不完整缓存。

## 引擎来源和许可

- [Godot 官方 4.7.2 release](https://github.com/godotengine/godot/releases/tag/4.7.2-stable)
- 标准 Win64 ZIP：`Godot_v4.7.2-stable_win64.exe.zip`，非 .NET/Steam 版本。
- SHA256：`731980f9608d61333e5baf54a2ef17210acc7a538446c0cb9969f002aca1e953`，与官方 asset digest 一致。
- 解压主 EXE SHA256：`ab1824f85bfd8e0e4128182c000c4003a3e042245b2967848d089b2a04b22424`。
- 工具固定 ZIP、[MIT LICENSE](https://github.com/godotengine/godot/blob/4.7.2-stable/LICENSE.txt)、[third-party COPYRIGHT](https://github.com/godotengine/godot/blob/4.7.2-stable/COPYRIGHT.txt) 的 SHA256；每次构建还核实 EXE 与已核验 ZIP 内字节完全一致。
- 原项目许可/素材说明原样保留在 `project/`，引擎许可在 `licenses/godot/`。这不替代项目素材再分发审查；任何公开上传需对应 Owner 许可批准。本任务仅本机 QA 包，不上传引擎或整包、不创建 Release/Tag。

## 双击与存档

完整解压到可写目录，双击 `Play.cmd`。启动器用脚本所在目录寻找随包引擎，无绝对机器路径，支持中文、空格及 `&` 路径。PowerShell 文件执行策略仅对本次子进程设置，不更改系统策略；组织策略仍可能拦截，报告实际错误而不要绕过组织控制。

`APPDATA`、`LOCALAPPDATA`、`TEMP`、`TMP` 仅对启动进程及其 Godot 子进程重定向到 `portable-profile/`，`user://` 因而隔离；这是 Godot Windows 的 [官方路径实现](https://github.com/godotengine/godot/blob/4.7.2-stable/platform/windows/os_windows.cpp)。不会读写旧包 qa-profile 或正常用户存档。每个新解压目录初始无存档；要保留进度请移动整个目录。不要并发启动同一目录多实例。不是 OS 安全沙箱，不能隔离游戏显式访问的绝对路径。

`SHA256.json` 是**首次运行前**校验清单。Godot 运行可能更新 `.godot` 缓存，因此运行后缓存哈希改变不代表原源码被工具修改。ZIP 不包含试玩产生的 profile、日志或存档。当前工具保留整个输入项目（仅去掉 .git、Python cache、Godot editor/shader cache），00 应输入已经清理过的发行副本；工具不猜测资源依赖或删除未知资源。

## 验证与边界

```powershell
python -m unittest discover -s tests/beta_sprint/mv30_pack12 -v
# 仅隔离 QA 副本；后台 headless 冒烟，无图形/外部输入：
powershell.exe -NoProfile -ExecutionPolicy Bypass -File 'E:/godot/qa/mv30-pack12-NEW/Mutsumi-Offline-Windows-x64/play.ps1' -Headless -QuitAfterFrames 60
```

提交包含打包契约测试；真实旧包封装、ZIP 解压、官方引擎、启动日志及 user:// 路径探针证据放在 `E:/godot/qa/mv30-pack12-*`。缺导入缓存会在构建前拒绝，缓存不兼容/脚本错误需在副本中由 00 用匹配版本重新准备，不能改原包。图形试玩和 Windows 文件管理器双击 Human QA 另行验收，本线不操作用户窗口。

接线：00 正常接收本提交后运行上方脚本，把 `--source-project/--source-sha/--source-label/--output` 替换为新候选包；无需修改现有打包脚本或游戏。维护主流程的调用由 00 决定。
