extends SceneTree
## Drive the existing GridMovement and P01 graph. Observe notifications, never inject outcomes.
const Movement = preload("res://prototype/perspective/grid_movement.gd")
const Perspective = preload("res://prototype/perspective/perspective_controller.gd")
const Graph = preload("res://game/levels/mutsumi/p01_state.gd")
var graph = Graph.new()
var view = Perspective.new()
var mover = Movement.new(graph, view)
var directions := []
var commits := 0
var checks := 0
var failures := []


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures.append(label)


func observe(direction: Vector2i) -> void:
	check(mover.phase == "idle" and not view.busy, "never publish while busy")
	check(not mover.order.is_empty() and view.world_direction(mover.held[mover.order.back()]) == direction, "mapped active intent")
	check(graph.neighbor(mover.cell, direction, view) == mover.cell, "real same-cell result")
	directions.append(direction)


func _initialize() -> void:
	graph.bind(mover)
	graph.reset_level()
	mover.committed.connect(func(): commits += 1)
	var signals: Array = mover.get_signal_list().filter(func(info): return info.name == &"move_blocked")
	check(signals.size() == 1 and signals[0].args.size() == 1 and signals[0].args[0].name == &"direction" and signals[0].args[0].type == TYPE_VECTOR2I, "single Vector2i direction signal")
	if mover.has_signal(&"move_blocked"): mover.connect(&"move_blocked", observe)
	test_hold()
	test_busy()
	test_context()
	test_completion()
	print("MV65 UNIT ", checks, " checks, failures=", failures)
	quit(0 if failures.is_empty() else 1)


func test_hold() -> void:
	var start: Vector2i = mover.cell
	var pose: String = mover.orientation.key()
	check(graph.neighbor(start, Vector2i.LEFT, view) == start and directions.is_empty(), "queries silent")
	mover.press(KEY_A,3)
	check(directions == [Vector2i.LEFT], "first blocked press immediately reports LEFT")
	for i in 120: mover.tick(1.0 / 60)
	mover.press(KEY_A,3)
	mover.press(KEY_LEFT,3)
	mover.release(KEY_A)
	mover.release(KEY_W)
	mover.tick(0.1)
	check(directions == [Vector2i.LEFT], "ticks, duplicate presses and same direction alias stay one hold")
	mover.release(KEY_LEFT)
	mover.press(KEY_A,3)
	check(directions == [Vector2i.LEFT, Vector2i.LEFT], "release rearms")
	mover.press(KEY_D,1)
	mover.tick(0.1)
	check(directions.size() == 3 and directions.back() == Vector2i.RIGHT, "changed direction, same cell")
	mover.release(KEY_D)
	mover.tick(0.1)
	check(directions.size() == 3, "older LEFT hold still latched after brief RIGHT")
	mover.press(KEY_D,1)
	check(directions.size() == 4, "RIGHT released and pressed again without releasing LEFT")
	mover.clear_held()
	mover.press(KEY_D,1)
	check(directions.size() == 5, "focus cleanup rearms")
	graph.reset_level()
	check(mover.order.is_empty() and mover.held.is_empty(), "reset clears held")
	mover.press(KEY_D,1)
	check(directions.size() == 6 and directions.back() == Vector2i.RIGHT, "reset rearms")
	check(commits == 0 and mover.cell == start and mover.moves == 0 and mover.orientation.key() == pose and mover.direction == Vector2i.ZERO, "blocked input never rolls or commits")


func test_busy() -> void:
	graph.reset_level()
	directions.clear()
	mover.press(KEY_W,0)
	mover.release(KEY_W)
	mover.press(KEY_A,3)
	mover.tick(0.16)
	check(mover.phase == "roll" and directions.is_empty(), "busy roll silent")
	mover.release(KEY_A)
	mover.tick(0.17)
	check(commits == 1 and directions.is_empty(), "released tap never retried")
	mover.press(KEY_W,0)
	mover.release(KEY_W)
	mover.press(KEY_A,3)
	mover.tick(0.33)
	check(commits == 2 and mover.cell == Vector2i(0,3) and directions == [Vector2i.LEFT], "held first evaluated after landing")
	mover.tick(0.2)
	check(directions.size() == 1, "post-roll deduplication")
	mover.clear_held()
	directions.clear()
	mover.press(KEY_W,0)
	mover.tick(0.33)
	check(mover.cell == Vector2i(0,2) and directions == [Vector2i.UP], "new cell, blocked continuation")
	mover.release(KEY_W)
	check(mover.shift(), "legal shift starts")
	mover.press(KEY_D,1)
	mover.tick(0.12)
	check(mover.phase == "shift" and directions == [Vector2i.UP], "busy shift silent")
	mover.release(KEY_D)
	mover.tick(0.14)
	check(mover.world == 1 and directions == [Vector2i.UP], "released before Shift commit")


func test_context() -> void:
	graph.reset_level()
	directions.clear()
	mover.press(KEY_A,3)
	check(mover.shift(), "shift while holding")
	mover.tick(0.1)
	check(directions == [Vector2i.LEFT], "no emission during world switch")
	mover.tick(0.16)
	mover.tick(0.1)
	check(mover.world == 1 and directions == [Vector2i.LEFT, Vector2i.LEFT], "new world rearms same cell and direction")
	check(view.request_rotate_left(), "turn while holding")
	view.tick(0.2)
	mover.tick(0.2)
	check(view.busy and directions.size() == 2, "camera motion silent")
	view.tick(0.21)
	graph.recalculate(view,mover.world)
	mover.tick(0.01)
	mover.tick(0.01)
	check(view.current == 3 and directions.size() == 3 and directions.back() == Vector2i.DOWN, "mapped direction at committed view")
	check(view.begin_drag(), "drag preview starts")
	mover.tick(0.1)
	view.end_drag(Vector2.ZERO)
	view.tick(0.2)
	graph.recalculate(view,mover.world)
	mover.tick(0.01)
	check(directions.size() == 3, "rebound to same view stays latched")


func test_completion() -> void:
	graph.reset_level()
	directions.clear()
	check(mover.shift(), "enter Inner")
	mover.tick(0.26)
	for axis in [0,0,0,0,0,1,1,1]:
		mover.press(1,axis)
		mover.release(1)
		mover.tick(0.33)
	view.request_rotate_right()
	view.tick(0.41)
	graph.recalculate(view,mover.world)
	for i in 3:
		mover.press(1,0)
		mover.release(1)
		mover.tick(0.33)
	check(mover.shift(), "activate Surface plate")
	mover.tick(0.26)
	for i in 2:
		mover.press(1,0)
		mover.release(1)
		mover.tick(0.33)
	check(graph.complete and mover.phase == "complete" and directions.is_empty(), "successful rolls and link silent")
	mover.press(KEY_W,0)
	mover.tick(0.5)
	check(directions.is_empty(), "complete silent")
	mover.clear_held()
