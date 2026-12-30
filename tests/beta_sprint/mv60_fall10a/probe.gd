extends SceneTree
const Level = preload("res://game/levels/mutsumi/spatial_chapter/spatial_level.gd")
const Maps = preload("res://experiments/spatial_puzzle_batch_01/maps/map_factory.gd")
var out := OS.get_environment("ECHO_QA")
var checks := 0
var failures := []
var rows := []

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		printerr(label)

func exercise_lifecycle(level: Node, echo: Node) -> void:
	var host = level.host
	for mode in ["spam", "reduced", "pause", "reset_midair", "cancel"]:
		level.reset_level()
		level.set_reduced_motion(mode == "reduced")
		host.runtime.request_action({"kind":9, "camera_quadrant":1})
		for i in 30: host._process(0.01)
		host.runtime.request_action({"kind":0, "face_axis":2})
		check(not echo.snapshot().active and host.presenter.snapshot().phase == "FALL", "no early flash " + mode)
		if mode == "reset_midair":
			level.reset_level()
			host._process(1.0)
			check(not echo.snapshot().active, "no deferred impact")
			continue
		for i in 150:
			host._process(0.01)
			if host.presenter.snapshot().phase == "LANDING": break
		check(host.presenter.snapshot().phase == "LANDING", "native impact " + mode)
		if mode == "reduced":
			check(not echo.snapshot().active, "suppressed at impact")
			continue
		check(echo.get_child_count() == 1, "single crest " + mode)
		echo._process(0.04)
		if mode == "spam":
			for i in 16:
				host.runtime.request_action({"kind":0, "face_axis":i % 4})
				check(echo.get_child_count() <= 1 and (not echo.snapshot().active or echo.snapshot().elapsed == 0.04), "no stacking or replay")
		if mode == "pause":
			level.set_level_paused(true)
			echo._process(1.0)
			check(echo.snapshot().elapsed == 0.04, "paused clock")
			level.set_reduced_motion(true)
			echo._process(0.0)
			check(not echo.snapshot().active, "reduced while paused")
			level.set_level_paused(false)
		if mode == "cancel":
			host.runtime.interrupt("CANCEL")
			echo._process(0.0)
			check(not echo.snapshot().active, "generation cancellation")
		level.reset_level()
		check(echo.get_child_count() == 0, "reset removes echo " + mode)

func run() -> void:
	for id in [&"perspective_fork_lab", &"rubik_spatial_puzzle_01"]:
		var level = Level.new()
		level.map_id = id
		root.add_child(level)
		var host = level.host
		var echo = level.get_node("landing_echo")
		host.audio_bridge.close()
		host.set_process(false)
		echo.set_process(false)
		await process_frame
		var route: Array = Maps.witnesses(id).solution_east
		for action in route.slice(0, -1):
			var result: Dictionary = host.runtime.request_action(action)
			check(result.status == 0, "accepted " + str(action))
			if action.kind == 1:
				await create_timer(0.5).timeout
			for tick in 150:
				host._process(0.01)
				if echo.snapshot().active: break
			if echo.snapshot().active: break
		check(echo.snapshot().active, "native landing " + str(id))
		if echo.snapshot().active:
			var state: Dictionary = host.runtime.get_state()
			var plane: Dictionary = host.project_pose(state.player)
			var pos: Vector3 = echo.snapshot().position
			check(pos.is_equal_approx(plane.support_anchor + plane.support_normal * 0.012), "formal contact")
			var screen: Vector2 = host.camera.unproject_position(pos)
			var prefix := str(id)
			var last := 0
			for ms in [0, 55, 130, 210]:
				var dt: float = (ms - last) / 1000.0
				host._process(dt)
				var pose: Transform3D = host.actor.transform
				echo._process(dt)
				check(host.actor.transform == pose and host.runtime.get_state() == state, "presentation only")
				last = ms
				await RenderingServer.frame_post_draw
				var frame := root.get_texture().get_image()
				var name := prefix + str(ms)
				check(frame.save_png(out.path_join(name + ".png")) == OK, "capture")
				var center := Vector2i(screen * Vector2(frame.get_size()) / root.get_visible_rect().size)
				frame.get_region(Rect2i(center - Vector2i(130,130), Vector2i(260,200))).save_png(out.path_join(name + "_detail.png"))
				rows.append([name, state.player.location.layer, str(pos), str(screen)])
			echo._process(0.1)
			check(not echo.snapshot().active, "expiry")
		if id == &"perspective_fork_lab":
			exercise_lifecycle(level, echo)
		level.free()
		await process_frame
	await create_timer(0.15).timeout
	print("MV60 checks=", checks, " failures=", failures, " frames=", rows)
	FileAccess.open(out.path_join("report.json"), FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"rows":rows,"profile":OS.get_user_data_dir()}, "\t"))
	quit(0 if failures.is_empty() else 1)
