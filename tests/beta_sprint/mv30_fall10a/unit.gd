extends SceneTree
var checks := 0
var failures: Array = []
var commits: Array = []
var real_host := false
func check(value: bool, label: String) -> void:
	checks += 1
	if not value: failures.append(label); printerr(label)
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var path := "res://game/levels/mutsumi/spatial_chapter/visuals/landing_echo.gd"
	check(ResourceLoader.exists(path), "landing echo module exists")
	if not failures.is_empty(): finish(); return
	var Echo = load(path)
	var Host = load("res://experiments/spatial_puzzle_batch_01/host/spatial_lab.gd")
	var host = Host.new()
	host.lab_id = &"perspective_fork_lab"
	root.add_child(host)
	real_host = true
	host.audio_bridge.close()
	await create_timer(0.1).timeout
	host.set_process(false)
	host.set_process_input(false)
	host.set_process_unhandled_key_input(false)
	var echo = Echo.new()
	host.add_child(echo)
	echo.bind(host)
	echo.bind(host)
	var duplicate = Echo.new()
	host.add_child(duplicate)
	duplicate.bind(host)
	check(host.runtime.game_feel_event.get_connections().filter(func(c): return c.callable.get_object() == duplicate).is_empty(), "second component cannot duplicate contact effect")
	duplicate.free()
	check(host.runtime.game_feel_event.get_connections().filter(func(c): return c.callable.get_object() == echo).size() == 1, "idempotent bind")
	host.runtime.game_feel_event.connect(func(e):
		if e.phase == "COMMITTED" and e.semantic == "PERSPECTIVE_FALL_APPLIED": commits.append(e.duplicate(true)))
	var original: Transform3D = host.actor.transform
	var camera_result: Dictionary = host.runtime.request_action({"kind":9,"camera_quadrant":1})
	check(camera_result.status == 0, "real camera request accepted")
	for i in 20: host._process(0.03)
	check(not echo.snapshot().active, "camera commit never creates ring")
	var fall_result: Dictionary = host.runtime.request_action({"kind":0,"face_axis":2})
	check(fall_result.status == 0 and fall_result.changed, "real Fall accepted")
	check(not echo.snapshot().active, "STARTED never creates early ring")
	for i in 160:
		host._process(0.01)
		if not commits.is_empty(): break
	check(commits.size() == 1 and echo.snapshot().active, "real native Fall COMMITTED creates contact ring")
	if not commits.is_empty():
		var committed: Dictionary = commits[0]
		var projection: Dictionary = host.project_pose(committed.target_pose)
		check(echo.snapshot().position.distance_to(projection.support_anchor + projection.support_normal * 0.012) < 0.00001, "ring at actual support plane, not cube center")
		var pose_before: Transform3D = host.actor.transform
		var state_before: Dictionary = host.runtime.get_state().duplicate(true)
		echo._process(0.03)
		check(host.actor.transform == pose_before and host.runtime.get_state() == state_before, "effect never writes actor or Runtime")
		var elapsed: float = echo.snapshot().elapsed
		host.set_lab_paused(true)
		echo._process(1.0)
		check(echo.snapshot().elapsed == elapsed, "pause freezes echo clock")
		host.set_lab_paused(false)
		host.runtime.game_feel_event.emit(committed)
		check(echo.snapshot().elapsed == elapsed, "duplicate committed cannot restart echo")
		host.set_reduced_motion(true)
		echo._process(0.0)
		check(not echo.snapshot().active, "live Reduced Motion clears echo")
		host.set_reduced_motion(false)
		host.reset_lab()
		host.runtime.game_feel_event.emit(committed)
		check(not echo.snapshot().active, "reset scope rejects stale committed event")
	check(host.actor.transform == original, "Reset returns actual pose")
	# A second real fall verifies cancellation after native commit decoration.
	host.runtime.request_action({"kind":9,"camera_quadrant":1})
	for i in 20: host._process(0.03)
	host.runtime.request_action({"kind":0,"face_axis":2})
	for i in 160:
		host._process(0.01)
		if echo.snapshot().active: break
	check(echo.snapshot().active, "second real Fall creates one ring")
	echo._process(0.23)
	check(not echo.snapshot().active and echo.get_child_count() == 0, "natural expiry frees contact mesh without Tween")
	host.reset_lab()
	start_fall(host)
	check(echo.snapshot().active, "third real Fall creates ring")
	host.runtime.interrupt("CANCEL")
	echo._process(0.0)
	check(not echo.snapshot().active, "native generation interruption clears committed decoration")
	host.reset_lab()
	host.set_reduced_motion(true)
	start_fall(host)
	check(not echo.snapshot().active, "Reduced Motion suppresses new committed ring")
	host.set_reduced_motion(false)
	host.reset_lab()
	start_fall(host)
	host.reset_lab()
	check(not echo.snapshot().active, "Reset clears committed decoration synchronously")
	echo.bind(null)
	check(host.runtime.game_feel_event.get_connections().filter(func(c): return c.callable.get_object() == echo).is_empty(), "unbind disconnects event observer")
	echo.bind(host)
	echo.free()
	check(host.runtime.game_feel_event.get_connections().all(func(c): return is_instance_valid(c.callable.get_object())), "scene teardown leaves no dead signal connection")
	host.free()
	await process_frame
	await process_frame
	await create_timer(0.1).timeout
	finish()
func start_fall(host: Node) -> void:
	host.runtime.request_action({"kind":9,"camera_quadrant":1})
	for i in 20: host._process(0.03)
	host.runtime.request_action({"kind":0,"face_axis":2})
	for i in 120: host._process(0.01)
func finish() -> void:
	print("MV30_FALL10A checks=",checks," failures=",failures.size()," real_host=",real_host)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--report="): FileAccess.open(arg.trim_prefix("--report="),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"real_host":real_host},"\t"))
	quit(0 if failures.is_empty() else 1)
