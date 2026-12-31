# MV67 / 12 · Windows 交付静态预检

交给 00。审计 a58acc916d265c47c7c1d8c7f4e0825114345929，相对 b90cff71155519c512a0c83b149800dec9a4df35。当前差异未发现由 MV31 / MV36 筛选规则造成的确定漏项。静态 PASS，实际导出、断网冷启动、图形和 Human QA 均 NOT_RUN。没有新建包、导入缓存或启动 Godot。

## 复核结果

- 28 个生产变化路径都在 MV31 INPUTS 和当前过滤范围内。294 个脚本、场景、资源和着色器文本中，双引号字面引用与显式列举的动态目标合计 342 个，按 Git 路径大小写比对无缺项。包括两章目录、角色 GLB、13 个 UI 图标、两种字体、两组音频和动态场景路径。guide_zh.json 在 JSON 白名单内。被过滤的 icons_source.svg 是源图集，菜单实际使用单独图标。
- 7 个外部 gdshader 均有引用。新增 mechanism_accents.gdshader 由同名脚本 preload。石面与门框脚本由 l01_presented.gd 引用。它们在运行时改写 reconstruction.gdshader，当前 vertex、ALBEDO 和 cull_disabled 三个替换位置分别唯一。landing_echo.gd 和 character_backdrop.gd 也动态生成着色器。MV31 使用 all_resources，MV36 原样携带 PCK，不需要将这些文件单独加入 ZIP。
- 源码中 35 个受管资产和 5 份项目声明的 SHA-256 匹配 notices.json。两份引擎许可在导出与封装工具间的固定摘要一致。没有读取系统字体或改动署名。固定清单覆盖字体、Lucide 和受管音频，不能推导全部美术素材的再发行权。
- 本轮变化脚本未命中检查的网络、Steam、外部进程或工作站路径模式。未增加外部运行依赖。MV31 由本地 cache 和 TPZ 提供固定摘要的模板，MV36 仅携带 EXE、PCK、七份许可与署名、说明和校验元数据。输出拒绝复用已有目录，ZIP 按固定清单比较名称、内容和摘要。可信导出根是前提，校验表没有数字签名。
- MV31 的测试按进程重定向 APPDATA 等目录，通常手动启动时按 MV31Trial_ 加源码 SHA 前 12 位区分。相同前缀副本共享进度。MV48 使用私有桌面与临时 profile。测试目标必须是全新仓外目录。

## 建议与未覆盖项

1. 新候选产生后，核对 entries.json 中 shader 及新增脚本的导出条目或重映射。MV31 的媒体清单只直接覆盖 WAV、GLB、PNG、TTF、SVG，十关 headless 不能证明材质编译和画面正确。重点在同一候选 PCK 下用 D3D12 和 GL 检查两种菜单角色、第一章石面与门框、第二章机关与落地波纹、结算成功和重试状态。留意 Stone detail skipped、Exit relief skipped 和 shader 错误。MV48 仅验默认入口。
2. 既有 INPUTS 包含 tools/foundation/level 整个目录，bake_level.gd 有写文件和 OS.execute 调用。未找到游戏对该 CLI 的直接引用，不能据此认定玩法会执行它。后续可单独排除 CLI 并验证，保留 runtime_authoring.tscn（prototype/foundation/runtime/runtime_fixture.gd 引用）。MV36 依赖可信 entries.json，无法靠外层 ZIP 校验排除 PCK 内多余文件。现有明文扫描也无法覆盖所有压缩内容。
3. 本检查复述 MV31 当前过滤规则，手工列举部分动态依赖，未解析任意表达式、着色器编译产物或所有资源内嵌路径。游戏引用、过滤器或工具变化后先更新检查范围。

## 复跑

在本工作树根执行。只运行静态脚本和不生成 ZIP 的合成回归。原始证据在 E:/godot/qa/mv67-pack12-preflight01，包含 preflight.json、mv38.log、mv48.log。8 项许可测试与 4 项模拟启动拒绝测试均通过。

```powershell
python -B tests/beta_sprint/mv67_pack12/preflight.py
python -B -m unittest discover -s tests/beta_sprint/mv38_pack12 -v
python -B -m unittest discover -s tests/beta_sprint/mv48_pack12 -v
```
