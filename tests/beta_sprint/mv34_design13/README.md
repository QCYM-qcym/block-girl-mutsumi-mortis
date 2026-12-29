# 第一章上下文页脚

00 可在第一章 `content_level.gd` 的 `refresh()` 中替换原固定页脚赋值。预加载 `res://game/levels/mutsumi/batch_01/guidance/context_controls.gd` 为 `ContextControls`，在 `hints.update()` 后使用 `footer.text = ContextControls.describe(self)`。沿用 PlayHUD 的 `page.input_hints` 可见性控制。也可传入第二参数 false 取得空串。暂停和结算仍由 Shell 控制。当前提交只提供适配器。

- 第一章五关共用 ContentLevel。保留 WASD、方向键、Q/E、R、M、Esc。翻滚、切换和视角调整时只保留工具键。完成后返回空串。
- Space 和观察连接提示沿用正式 hints.text。连接成立后只在入口读取 link.active 与 entry_direction，通过 view.world_direction 查找当前对应键。没有固定视角、通关路径、试走或额外连接判定。
- 第一章没有空间章的 F 或 H 提示。既有目标、提示条及拒绝反馈继续单独显示。

## 复验

在仓库根目录用新的证据路径执行以下命令。

```powershell
python -B -X utf8 tests/beta_sprint/mv34_design13/run.py E:/godot/qa/mv34-design13-recheck01
```

复用 mv33_rt01 的启动流程及按键用例，在隔离副本里只调整其路径保护前缀与五关循环上限。测试脚本继承该探针，记录实际按键前后候选文案和字体测宽。使用 4.7.2 私有桌面、临时解锁存档和引擎内按键事件。检查共同岸边、拒绝切换、视角变化、入口跨越、L03 断开与恢复、重置与工具键。测试路线止于首次跨越或第二岸，未跑整章通关。

查看 report.json 中的 prompt.candidate、hud.candidate 和 width。截图显示未接线的原 HUD。1280×900 测宽根据 visual_02/play_hud.gd 的可用宽度和内边距计算，其他尺寸与接线后的视觉效果待验。首轮 01 使用旧文本标签宽度作上限，误判较长文案，02 已改用可用宽度。
