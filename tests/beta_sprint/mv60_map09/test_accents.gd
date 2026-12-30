extends SceneTree
## Actual spatial Host + Runtime + natural Presenter completion. No input injection.
const Host = preload("res://experiments/spatial_puzzle_batch_01/host/spatial_lab.gd")
const Maps = preload("res://experiments/spatial_puzzle_batch_01/maps/map_factory.gd")
const Accents = preload("res://game/levels/mutsumi/spatial_chapter/visuals/mechanism_accents.gd")
const Goal = preload("res://foundation/rules/goal_evaluator.gd")
var checks := 0
var failures: Array = []
var evidence := OS.get_environment("MV30_ART_EVIDENCE")
var captures: Array = []
var graphical := OS.get_environment("MV30_ART_GRAPHICAL") == "1"
var viewport: SubViewport

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures.append(label)
		print("FAIL: ", label)

func collect(node: Node, kind: String = "") -> Array:
	var found: Array = []
	if kind.is_empty() or str(node.get_meta("kind", "")) == kind: found.append(node)
	for child in node.get_children(): found.append_array(collect(child, kind))
	return found

func record(module: Node, kind: String) -> Dictionary:
	for entry in module.snapshot().get("records", []):
		if entry.kind == kind: return entry
	return {}

func settle(host: Node) -> void:
	var deadline := Time.get_ticks_msec() + 5000
	while (not host.runtime.is_idle() or host.presenter.snapshot().phase != "IDLE" or not host._camera_motion.is_empty() or not host._shift_identity.is_empty()) and Time.get_ticks_msec() < deadline:
		await process_frame
	await process_frame
	check(host.runtime.is_idle() and host.presenter.snapshot().phase == "IDLE" and host._camera_motion.is_empty() and host._shift_identity.is_empty(), "actual native motion settles")

func play(host: Node, actions: Array) -> void:
	for action in actions:
		var result: Dictionary = host.runtime.request_action(action)
		check(result.status == 0, "real Runtime accepts authored witness " + str(action))
		await settle(host)

func capture(label: String, host: Node, module: Node) -> void:
	if not graphical: return
	for q in 4:
		var outcome: Dictionary = host.runtime.request_action({"kind":9,"camera_quadrant":q})
		check(outcome.status == 0, "capture uses formal camera action")
		await settle(host)
		await RenderingServer.frame_post_draw
		var image := viewport.get_texture().get_image()
		var path := evidence.path_join("%s_%d.png" % [label,q])
		check(not image.is_empty() and image.save_png(path) == OK, "actual offscreen rendered frame " + label)
		var shades: Dictionary = {}
		for y in range(0,image.get_height(),29):
			for x in range(0,image.get_width(),29): shades[image.get_pixel(x,y).to_html(false)] = true
		check(shades.size() >= 4, "offscreen frame contains actual geometry, not a blank texture")
		captures.append({"path":path,"quadrant":q,"snapshot":module.snapshot(),"resolution":[1280,720]})
		if q == 0 and label.ends_with("_entry"):
			# Controlled image ablation: same committed state/camera, only this
			# consumer removed. Both images come from the actual rendered viewport.
			var state_before: Dictionary = host.runtime.get_state()
			module.close()
			await process_frame
			await RenderingServer.frame_post_draw
			var without := viewport.get_texture().get_image()
			without.save_png(evidence.path_join(label+"_baseline.png"))
			module.bind(host)
			await process_frame
			await RenderingServer.frame_post_draw
			var changed := 0
			for y in range(0,image.get_height(),2):
				for x in range(0,image.get_width(),2):
					var a := image.get_pixel(x,y)
					var b := without.get_pixel(x,y)
					if absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b) > .04: changed += 1
			check(changed > 4, "real accent geometry changes rendered pixels: " + label)
			check(host.runtime.get_state() == state_before, "visual ablation leaves actual state unchanged")
			captures[-1]["accent_changed_sample_pixels"] = changed

func make_host(id: StringName) -> Node:
	var host := Host.new()
	host.lab_id = id
	(viewport if graphical else root).add_child(host)
	host.set_process_input(false)
	host.set_process_unhandled_key_input(false)
	host.status.hide()
	# Muting this owned test host never changes shared AudioServer settings/profile.
	if is_instance_valid(host.audio_bridge): host.audio_bridge.director.apply_settings({"muted":true})
	return host

func run() -> void:
	if graphical:
		# Only this new isolated process owns this hidden window and viewport.
		root.gui_disable_input = true
		viewport = SubViewport.new()
		viewport.size = Vector2i(1280,720)
		viewport.own_world_3d = true
		viewport.gui_disable_input = true
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(viewport)
	for id in Maps.ids():
		var host := make_host(id)
		check(host.runtime.is_loaded(), "saved authored map loaded: " + str(id))
		var before: Dictionary = host.runtime.get_state()
		var count: int = host.runtime.get_commit_count()
		var existing: int = host.geometry_root.get_child_count()
		var module := Accents.new()
		host.add_child(module)
		module.bind(host)
		await process_frame
		check(module.snapshot().get("bound",false), "module binds actual ready Host")
		var goal_in_world := false
		for old_node in collect(host.geometry_root):
			if str(old_node.get_meta("kind","")) == "GOAL": goal_in_world = true
		check(not record(module,"GOAL").is_empty() == goal_in_world, "Goal engraving follows actual authored active-world marker")
		check(host.runtime.get_state() == before and host.runtime.get_commit_count() == count, "binding cannot commit or mutate Runtime")
		check(host.geometry_root.get_child_count() == existing, "existing platforms and marker layer untouched")
		var nodes := collect(module)
		# Visual root may be attached to host; count only our declared marker subtree.
		for child in host.get_children():
			if child.get_meta("mv30_mechanism_accents",false): nodes.append_array(collect(child))
		for node in nodes: check(not node is CollisionObject3D and not node is CollisionShape3D, "no visual collider/Area nodes")
		var initial_snapshot: Dictionary = module.snapshot()
		for entry in initial_snapshot.get("records",[]):
			if entry.kind == "SHIFT_GATE": check(entry.display_state == "AUTHORED", "gate identity never claims movement permission")
			if entry.kind == "MOVE_EDGE":
				var targets: Array = []
				for connection in host.runtime.get_level().get("perspective_falls",[]):
					if connection.source_face_id == entry.face_id and connection.source_edge == entry.source_edge and not targets.has(connection.target_face_id): targets.append(connection.target_face_id)
				check(entry.get("target_count") == targets.size() and entry.get("branching") == (targets.size()>1), "fork shape count follows actual authored distinct destinations")
				check(entry.display_state == "AUTHORED", "camera notches never claim permission")
		module.bind(host)
		await process_frame
		check(module.snapshot().get("marker_count") == initial_snapshot.get("marker_count"), "repeat bind is idempotent")
		if id == &"face_lock_lab":
			var original_lock := record(module,"FACE_LOCK")
			var actual_lock: Dictionary = host.runtime.get_level().face_locks[0]
			check(original_lock.get("target_local_face") == actual_lock.required_local_face, "target identity equals actual stable local_face contract")
			check(original_lock.get("display_state") == "READY", "lock starts with open READY bar")
			await play(host, Maps.witnesses(id).wrong_face)
			var wrong := record(module,"FACE_LOCK")
			check(wrong.get("display_state") == "READY", "wrong face never falsely latches")
			check(wrong.get("target_local_face") == original_lock.get("target_local_face"), "wrong contact preserves target identity")
			await capture("lock_wrong",host,module)
			host.reset_lab()
			await settle(host)
			await play(host, Maps.witnesses(id).correct_face)
			var matched := record(module,"FACE_LOCK")
			check(matched.get("display_state") == "MATCHED", "real arrival latch closes MATCHED bar")
			check(matched.get("target_local_face") == original_lock.get("target_local_face"), "MATCHED preserves target identity")
			await capture("lock_matched",host,module)
			host.reset_lab()
			await settle(host)
			check(record(module,"FACE_LOCK").get("display_state") == "READY", "reset retires latched shape")
		var witnessed: Dictionary = Maps.witnesses(id)
		var route: Array = witnessed.get("solution", witnessed.get("solution_a", witnessed.get("solution_east", [])))
		await capture(str(id)+"_entry",host,module)
		# Capture camera turns are real actions; restore the authored starting quadrant.
		if graphical:
			host.reset_lab()
			await settle(host)
		await play(host,route)
		var goal: Dictionary = Goal.is_goal(host.runtime.get_level(),host.runtime.get_state())
		check(goal.ok and goal.is_goal, "real authored route reaches formal Goal")
		check(record(module,"GOAL").get("display_state") == "COMPLETED", "Goal shape follows official Goal query")
		await capture(str(id)+"_goal",host,module)
		var protected_state: Dictionary = host.runtime.get_state()
		host.set_lab_paused(true)
		for frame in 3: await process_frame
		check(host.runtime.get_state() == protected_state, "paused decoration never progresses gameplay")
		check(not module.snapshot().get("visible",true), "pause hides owned presentation without animating")
		host.set_lab_paused(false)
		await process_frame
		check(module.snapshot().get("visible",false), "resume restores current owned presentation")
		host.reset_lab()
		await settle(host)
		check(record(module,"GOAL").get("display_state") != "COMPLETED", "reset retires Goal highlight")
		var detached: Dictionary = module.snapshot()
		if not detached.get("records",[]).is_empty(): detached.records[0].display_state = "MUTATED_COPY"
		check(module.snapshot().get("records",[]).is_empty() or module.snapshot().records[0].display_state != "MUTATED_COPY", "nested snapshot records are detached")
		module.close()
		check(not module.snapshot().get("bound",true), "explicit close unbinds")
		module.bind(host)
		await process_frame
		check(module.snapshot().get("bound",false), "closed module can rebind ready Host")
		host.runtime.interrupt("UNLOAD")
		for frame in 2: await process_frame
		check(module.snapshot().get("marker_count",0) == 0, "unload clears stale graphics")
		host.free()
		await process_frame
	# Rebind across two real hosts must detach old Runtime and geometry.
	var first := make_host(&"face_lock_lab")
	var second := make_host(&"world_shift_gate_lab")
	var module := Accents.new()
	root.add_child(module)
	module.bind(first)
	module.bind(second)
	await process_frame
	var second_visual: Dictionary = module.snapshot()
	var second_state: Dictionary = second.runtime.get_state()
	first.reset_lab()
	await process_frame
	check(second.runtime.get_state() == second_state, "old host notifications cannot alter new binding")
	check(module.snapshot().get("records") == second_visual.get("records") and module.snapshot().get("scope") == second_visual.get("scope"), "old host notifications cannot overwrite new presentation")
	first.free()
	await process_frame
	check(module.snapshot().get("bound",false), "old host destruction preserves new binding")
	second.free()
	await process_frame
	check(not module.snapshot().get("bound",true), "bound host destruction clears binding")
	module.free()
	var report := {"checks":checks,"failures":failures,"status":"PASS" if failures.is_empty() else "FAIL","graphical":graphical,"captures":captures,"human_qa":"NOT_RUN","source":"actual five saved maps + Host + Runtime + natural Presenter; no external input"}
	FileAccess.open(evidence.path_join("graphical_report.json" if graphical else "report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("MV30_ART005_RESULT ", JSON.stringify({"checks":checks,"failures":failures,"graphical":graphical}))
	quit(0 if failures.is_empty() else 1)
