# 选关指引

基线 7081f1f153909c36965335efedac4ad0f5c8eaa4。原版通关 L05 后进入选关，960×720 的首屏只显示已完成关卡，焦点仍在 L05，原提示没有说明 S01 已可进入。参见 E:/godot/qa/mv68-inter001-before/960/cross.png。

仅修改 chapter_catalog.gd 的 selection_hint。新档提示第一关与解锁方式。继续游戏仍从最近关卡起点开始，第二行另列第一道已解锁、可用且尚未完成的关卡。跨章标明第二章入口，最近关卡本身未完成时标为当前关卡。遇到锁定或缺失的首个未完成场景停止推荐。保留全通重玩提示和原有焦点、章节计数、控制器及存档。无需接线。

复用 mv63_inter001 的隔离启动方式与 spatial_formal/shell_lifecycle.gd 的十关路线。Windows Python 3.11+，依赖哈希匹配的 mv31-integration 导入缓存。新目录复跑命令如下。

    python -B tests/beta_sprint/mv68_inter001/run.py E:/godot/qa/mv68-inter001-repeat

实测 E:/godot/qa/mv68-inter001-b 下 900、960、1280 目录。Godot 4.7.2 Forward+，私有桌面及独立临时存档。900×700、960×720、1280×720 各 293 项通过，各 11 个真实 Goal（含 S01 重玩）。每组截图 fresh、first、cross、second、finished、revisit，分别为新档、首次解锁、跨章、向下聚焦 S01、全通及全通后回访 L01。L01 与 L05 通关后经选关进入后继关卡，其余沿用原路线。检查两行可见、焦点与十行权限。另用显示数据副本验证回玩旧关、未完成最近关、缺失和锁定分支。未做人工试玩，未更改控制器默认聚焦最近关的行为。
