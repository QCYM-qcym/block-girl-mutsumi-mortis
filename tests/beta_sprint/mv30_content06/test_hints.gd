extends SceneTree
const State = preload("res://game/levels/mutsumi/batch_01/content_state.gd")
const Movement = preload("res://prototype/perspective/grid_movement.gd")
const View = preload("res://prototype/perspective/perspective_controller.gd")
const Hints = preload("res://game/levels/mutsumi/batch_01/content_hints.gd")
const BatchHints = preload("res://game/levels/mutsumi/batch_02/batch_02_hints.gd")
const PATHS = ["res://game/levels/mutsumi/batch_01/l01_another_world.tres", "res://game/levels/mutsumi/batch_01/l02_between_shores.tres", "res://game/levels/mutsumi/batch_01/l03_lines_meet.tres", "res://game/levels/mutsumi/batch_02/l04_borrowed_path.tres", "res://game/levels/mutsumi/batch_02/l05_gate_home.tres"]
var checks := 0
var failures: Array[String] = []
var observations: Array = []
var routes: Array = []
var evidence := ""
var data
var graph
var mover
var view
var hints

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--evidence-dir="): evidence = arg.trim_prefix("--evidence-dir=")
	for index in 5:
		setup(index)
		check(hints.objective(mover,view) == data.intent, "authored start intent is preserved")
		check(hints.text == "W A S D", "initial control meaning is preserved")
		transitions(index)
		if data.link_enabled: endpoints(index)
		if data.gate_enabled: gate_context(index)
		if data.goal in data.inner_cells:
			fixture(index,data.goal,1,0)
			check(hints.text == "Space", "Inner Goal gives current-world action before far-shore advice")
		fixture(index,data.goal,0,0)
		hints.text = "Space"; hints.alpha = 1.0
		hints.update(mover,view,0.016,false)
		check(hints.text.is_empty() and hints.alpha == 0.0, "Goal clears stale action cue immediately")
		check("出口" in hints.objective(mover,view) and "R" in hints.objective(mover,view), "Goal retains completion/reset semantics")
		graph.reset_level(); hints.reset()
		check(hints.text == "W A S D" and hints.alpha == 1.0 and hints.objective(mover,view) == data.intent, "Reset restores initial cue and authored objective")
		timed_route(index)
	finish()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(data.level_id+": "+label)
		printerr("FAIL: ",data.level_id,": ",label)

func setup(index: int) -> void:
	data = load(PATHS[index])
	graph = State.new(); graph.configure(data)
	view = View.new(); mover = Movement.new(graph,view)
	graph.bind(mover); graph.reset_level()
	hints = BatchHints.new(data) if index >= 3 else Hints.new(data)

func snapshot() -> Array:
	return [mover.cell,mover.world,mover.phase,mover.moves,mover.orientation.key(),view.current,graph.revision,graph.door_open,graph.complete]

func sample(label: String) -> void:
	var before := snapshot()
	for frame in 40: hints.update(mover,view,0.016,false)
	var objective: String = hints.objective(mover,view)
	check(snapshot() == before, "hint sampling is read-only: "+label)
	check(not "EAST" in objective, "context does not reveal exact connection view: "+label)
	observations.append({"id":data.level_id,"label":label,"cell":str(mover.cell),"world":mover.world,"view":view.current,"link_active":graph.link.active,"key":hints.text,"objective":objective})

func fixture(index: int, cell: Vector2i, world: int, quadrant: int) -> void:
	setup(index)
	mover.cell = cell; mover.destination = cell; mover.world = world; mover.moves = 1
	view.current = quadrant
	graph.settle(); graph.recalculate(view,world)
	check(graph.can_stand(cell,world), "explicit fixture has native floor support")
	sample("explicit native-state fixture")

func endpoints(index: int) -> void:
	for cell in [data.link_a]:
		for world in 2:
			for quadrant in 4:
				fixture(index,cell,world,quadrant)
				if world not in data.link_worlds:
					check(hints.text == "Space", "wrong-world endpoint suggests Shift, not rotation")
				elif not graph.link.active:
					check("Q / E" in hints.text and "拖动" in hints.text, "unaligned endpoint retains rotation/drag controls")
				else:
					check("连接已成立" in hints.objective(mover,view), "active connection text matches native evaluation")
	# The far shore must not ask for an unnecessary reconnection on the exit route.
	fixture(index,data.link_b,0,0)
	check(not "Q / E" in hints.text, "far shore does not prescribe aligning the crossed link again")
	if data.level_id == "mutsumi_l03":
		check(hints.objective(mover,view) != data.intent, "far-shore objective advances beyond the entry instruction")
		fixture(index,Vector2i(10,2),0,0)
		check(hints.objective(mover,view) != data.intent, "exit approach does not repeat the entry objective")
	# Already completing a rotation must not suppress a revisited unaligned endpoint.
	fixture(index,data.link_a,data.link_worlds[0],0)
	hints.update(mover,view,0.016,true)
	sample("return after previous rotation")
	check("Q / E" in hints.text, "current alignment wins over historical tutorial flags")

func gate_context(index: int) -> void:
	fixture(index,Vector2i(11,0),0,1)
	check(graph.plate_pressed and graph.door_open, "native plate is really open")
	check("已" in hints.objective(mover,view) and "门" in hints.objective(mover,view), "pressed plate is acknowledged instead of asking to step on it")
	fixture(index,Vector2i(12,0),0,1)
	check(not "踏板" in hints.objective(mover,view), "past gate does not send player back to plate")
	fixture(index,Vector2i(11,0),1,1)
	check(not graph.door_open and hints.text == "Space", "Inner plate cue reflects actual inactive mechanism")

func transitions(index: int) -> void:
	setup(index)
	check(mover.shift(), "spawn supports real Shift")
	hints.update(mover,view,0.016,false)
	check(hints.text.is_empty(), "pending Shift hides obsolete movement cue immediately")
	check("切换" in hints.objective(mover,view), "pending Shift has wait feedback")
	mover.tick(0.26); sample("spawn Inner")
	if index in [1,4]: check(hints.text == "Space", "isolated Inner spawn suggests legal return instead of WASD")
	graph.reset_level(); hints.reset()
	view.request_rotate_right()
	hints.update(mover,view,0.016,false)
	check(hints.text.is_empty() and "视角" in hints.objective(mover,view), "busy view has wait feedback without an action cue")
	view.tick(0.41); graph.recalculate(view,mover.world)
	graph.reset_level(); hints.reset()
	# Find a real initial move using the native query, not a duplicate rule.
	for screen in 4:
		if graph.neighbor(mover.cell,view.world_direction(screen),view) != mover.cell:
			mover.press(17,screen); mover.release(17)
			break
	hints.update(mover,view,0.016,false)
	check(mover.phase == "roll" and hints.text.is_empty(), "pending roll hides obsolete cue")
	check("翻滚" in hints.objective(mover,view), "pending roll has truthful feedback")
	mover.tick(0.33)
	if index == 0:
		fixture(index,Vector2i(0,2),0,0)
		hints.shifted = true; sample("return to first Surface shore")
		check(hints.text == "Space", "returning to first shore still shows current-world cue")

func move(direction: Vector2i, count: int = 1) -> void:
	var dirs := [Vector2i.UP,Vector2i.RIGHT,Vector2i.DOWN,Vector2i.LEFT]
	for step in count:
		var before: Vector2i = mover.cell
		mover.press(17,posmod(dirs.find(direction)-view.current,4)); mover.release(17)
		hints.update(mover,view,0.016,false)
		mover.tick(0.33)
		check(mover.cell != before, "timed native route move commits")
		sample("timed route landed")
		if data.level_id == "mutsumi_l03" and mover.cell in data.platform_b_cells and not graph.complete:
			check(hints.objective(mover,view) != data.intent, "real connection crossing advances the objective")

func shift() -> void:
	check(mover.shift(), "timed route Shift starts legally")
	mover.tick(0.26); sample("timed route Shift committed")

func rotate() -> void:
	check(view.request_rotate_right(), "timed route rotation starts")
	view.tick(0.41); graph.recalculate(view,mover.world)
	hints.update(mover,view,0.016,true)
	sample("timed route rotation committed")

func timed_route(index: int) -> void:
	setup(index)
	match index:
		0:
			move(Vector2i.UP,3); shift(); move(Vector2i.UP,2); move(Vector2i.RIGHT,3)
			rotate(); move(Vector2i.RIGHT); shift(); move(Vector2i.RIGHT,4)
		1:
			move(Vector2i.UP,2); shift(); move(Vector2i.UP,2); move(Vector2i.RIGHT)
			shift(); move(Vector2i.RIGHT,3)
		2:
			move(Vector2i.RIGHT,3); rotate(); move(Vector2i.RIGHT,3)
		3:
			move(Vector2i.UP); move(Vector2i.LEFT); shift(); move(Vector2i.UP,2)
			move(Vector2i.RIGHT,3); rotate(); move(Vector2i.RIGHT,2); shift()
			move(Vector2i.RIGHT); move(Vector2i.UP)
		4:
			move(Vector2i.UP,2); shift(); move(Vector2i.UP); move(Vector2i.RIGHT); shift()
			move(Vector2i.UP,2); move(Vector2i.RIGHT,2); shift(); rotate()
			move(Vector2i.RIGHT,3); shift(); move(Vector2i.RIGHT,2)
	check(graph.complete and mover.cell == data.goal and mover.phase == "complete", "five-level timed API route reaches real Goal")
	routes.append({"id":data.level_id,"goal":graph.complete,"moves":mover.moves,"world":mover.world})
	graph.reset_level(); hints.reset()
	check(mover.cell == data.spawn and not graph.complete and hints.text == "W A S D", "post-route Reset clears completion and hints")

func finish() -> void:
	var report := {"checks":checks,"failures":failures,"pid":OS.get_process_id(),"engine":Engine.get_version_info(),"display":DisplayServer.get_name(),"routes":routes,"observations":observations,"scope":"native hint-state matrices + timed API routes; not full Shell or graphical QA"}
	if not evidence.is_empty(): FileAccess.open(evidence.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("MV30 CONTENT06: ",checks," checks, failures=",failures.size())
	quit(0 if failures.is_empty() else 1)
