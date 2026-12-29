# MV37 / 02 离线交付审计

基线 4d0eaf6f09fbd6b23e994a2201b80b3352d28842，分支 feat/mv37-author02。范围仅限 MV31 导出与 MV36 离线交付。结论为 REVIEW，未确认用户路径、凭据或玩家存档泄漏。以下是包内证据与工程整改建议，不判断授权效力或是否可以公开发行。

## 证据与分发前优先项

1. **先核对 Noto Serif SC 署名。** run4 的两份 RSCC fontdata 解压后都包含完整仓库 TTF，字体及 OFL 文件均匹配 production/ui/beta_shell_01/fonts/font_manifest.json 的 SHA。NotoSerifSC.ttf 的 Windows en-US name ID 0 写 Adobe 2017–2023，随包 licenses/NotoSerifSC-OFL.txt 首行写 Google 2012，全文没有 Adobe。两者都标示 SIL OFL 1.1。Sans 对照组的 Adobe 2014–2021 相符。两份 TTF 的 ID 5 都含 non-release，原清单记载字体来自系统副本、许可来自独立的 Google Fonts 提交 7085eb89a950e85db5b166b7a58d414544b4140c。建议 00/12 核对实际字体版本的来源与随附声明，保留现有许可并按核实结果补充对应声明或采用来源一致的发行字体，再验证两个 name 表和包内字体字节。未访问系统字体目录。
2. **将许可绑定到实际资产。** export.py 184–186 递归收集后按 basename 平铺，后来的同名文件可覆盖前者。delivery.py 14–16、62–74、88–109 校验固定六名和可信收据，缺少字体、图标及音频对具体许可的独立匹配。本样例六份齐全，无实际覆盖证据。建议先建立源相对路径、目标名、预期 SHA 和资产清单，拒绝大小写折叠后的重名和未登记新依赖。测试增加第二个不同内容的 LICENSE.txt、同名错版 OFL 和新增未绑定字体。更新时同步维护 MV36 清单。
3. **验证压缩内容及真实包目录。** export.py 121–153 按原始字节筛路径，delivery.py 82–109 依赖 entries.json 并扫描整包明文。建议复用本专项的独立目录比对、GDSC/RSCC 解压和宽字符筛查，在生成和验收时都跑。把未知格式交给复核。仅以相对条目名、规则和数量留证。不要把 run4 根目录、暂存项目、snapshot.tar、各类 profile 或生成日志放进交付包。
4. **收窄工具范围。** run4 实含 tools/foundation/level/bake_level.gdc、minimal_authoring.tscn、runtime_authoring.tscn 及 tests/foundation/level/baker_fixture.gdc 和对应脚本 remap。前者脚本存在盘符和写文件的 CLI 逻辑，未发现它在正常启动时被执行。核对后优先排除 CLI 和未使用示例。prototype/foundation/runtime/runtime_fixture.gd 引用 runtime_authoring，experiments/game_feel_01/maps/map_factory.gd 引用 baker_fixture，裁剪前需按原十关探针重验。当前测试夹具的 startswith 例外建议改为精确两项白名单。

## 实测边界

- 原 run4 源 31edc69803ef04e0a1e4911eda58b11f94c00466，PCK b49085a8986feb3216c038a1fb3935963b4fcbea3a8cce12b0288aa030df56ac。现版 delivery.payload/verify 对原样例和既有 out-final ZIP 的 11 文件逐字节复核通过，ZIP SHA-256 f6c242479260951b43d14242bc31afc252d928d3afa37e98251825dcfc34af0f。未调用 build、导出、提取或启动程序。
- 当前 export.audit 和独立目录解析都核对了 789 项。发现 177 GDSC、18 个场景和 2 个字体，内存解压复核。27 个 JSON 中无 baseline_file，包含内部相对工程名与来源摘要。含本机路径的字体来源表和 UI 绑定表不在包内。MV31Trial_ 加提交前缀为共享目录名，不能识别玩家。不要随包附上真实进度。
- 28 个条目触发启发式复核。26 个是媒体或字体中的短二进制匹配，未确认可识别用户路径。另两个是 bake_level.gdc 的盘符校验（源码第 108 行附近）及 Godot-COPYRIGHT.txt 中的第三方联系信息。无凭据规则命中。检查覆盖原始条目、解压字节和去零字节副本，无纹理解码、完整字节码语义分析或任意编码保证。标准 EXE 仅核固定摘要。
- Godot LICENSE 和 COPYRIGHT 匹配 export.HASHES。Lucide glyphs.gdc 对应 game/shell/visual_02/lucide/LICENSE.txt，包内同字节，含 ISC 和 Feather MIT。18 项项目音频导入对应 LICENSE_PROVENANCE.md，另 14 个 P01 音频在 manifest.json 声明 CC0-1.0。其余模型、贴图和项目素材的作者权属不能由文件哈希或这六份声明推出，需保留原素材台账供复核。
- 按 export.INPUTS 比较当前基线与样例，变动 17 个脚本及 guide_zh.json，未发现新增许可文件或媒体，18 个变动输入无上述模式命中。样例不能证明新二进制已验收。

## 复跑

只读可信原样例，Python 3.14 标准库 compression.zstd。由仓库根运行下列两条命令，路径换为本机对应的既有 run4 和 out-final。第二条将分别打印 ZIP 校验和专项 JSON，退出 0 表示结构校验完成，REVIEW 仍需人工核对。专项锁定样例摘要，不应用于给新包签发通过结论。

```powershell
python -B -m unittest discover -s tests/beta_sprint/mv37_author02 -v
python -B tests/beta_sprint/mv37_author02/audit.py <run4> <out-final>
```

6 项合成测试均通过。未改生产、许可、旧包和用户数据，无资源上传。图形、存档流程、Human QA 均未运行。接入方式为 00/12 独立运行测试，报告留在仓外。
