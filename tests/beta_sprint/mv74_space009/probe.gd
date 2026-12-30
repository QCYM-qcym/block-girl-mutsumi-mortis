extends SceneTree
const Level = preload("res://game/levels/mutsumi/spatial_chapter/spatial_level.gd")
const Maps = preload("res://experiments/spatial_puzzle_batch_01/maps/map_factory.gd")
const Meter = preload("res://tests/beta_sprint/mv74_space009/meter.gd")
var out := OS.get_environment("MV74_SPACE009")
var rows: Array = []
var failures: Array = []
var checks := 0
var recording := false
var frame_rows: Array = []
var last_usec := 0
var commit_frame := -1
var complete_frame := -1
var gpu_supported := false
func _initialize(): call_deferred("run")
func check(ok: bool, label: String):
	checks += 1
	if not ok: failures.append(label); printerr("FAIL: ",label)
func frames(n: int):
	for i in n: await process_frame
func drawn():
	if not recording: return
	var now := Time.get_ticks_usec()
	frame_rows.append({"frame":Engine.get_process_frames(),"wall_ms":(now-last_usec)/1000.0,
		"process_ms":Performance.get_monitor(Performance.TIME_PROCESS)*1000.0,
		"render_cpu_ms":RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()) if gpu_supported else -1,
		"render_gpu_ms":RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()) if gpu_supported else -1,
		"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"nodes":Performance.get_monitor(Performance.OBJECT_NODE_COUNT),"resources":Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)})
	last_usec = now
func committed(_state): commit_frame = Engine.get_process_frames()
func completed(_identity, evidence):
	if evidence.get("kind") == "SHIFT_WORLD": complete_frame = Engine.get_process_frames()
func idle(h):
	var deadline := Time.get_ticks_msec()+10000
	while not h.runtime.is_idle() or h.presenter.snapshot().phase != "IDLE" or not h._camera_motion.is_empty() or not h._shift_identity.is_empty():
		await process_frame
		if Time.get_ticks_msec()>deadline: check(false,"idle timeout");break
func ids(level):
	var result := {}
	var skin = level.host.actor.get_node_or_null("NumberedSkin")
	result.skin = skin.get_instance_id() if skin else 0
	result.models = []
	if skin:
		for model in skin.get_children(): result.models.append(model.get_instance_id())
	var plane = level.get_node("world_atmosphere").get("_plane")
	result.atmosphere = plane.get_instance_id() if is_instance_valid(plane) else 0
	result.blocks = []
	for b in level.host.geometry_root.get_children():
		if b is MeshInstance3D: result.blocks.append(b.get_instance_id())
	var accents = level.get_node("mechanism_accents")
	result.accents = accents.snapshot()
	return result
func trial(map: StringName, variant: String, repeat: int):
	Meter.variant = variant
	Meter.reader = Meter.Reader.new()
	Meter.events = []
	var level = Level.new(); level.map_id = map; root.add_child(level)
	await frames(40)
	var initialization = Meter.events.duplicate(true)
	var h = level.host
	var route: Array = []
	for key in Maps.witnesses(map):
		if str(key).begins_with("solution"):
			route = Maps.witnesses(map)[key];break
	var found := false
	for action in route:
		if action.kind == 1: found = true;break
		check(h.runtime.request_action(action).status == 0,"route action accepted")
		await idle(h)
	check(found,"route has real shift")
	await frames(48)
	var warm_start := Time.get_ticks_usec()
	pass
	var warm_us := Time.get_ticks_usec()-warm_start
	await frames(4)
	var before = ids(level)
	var state_before: Dictionary = h.runtime.get_state().duplicate(true)
	h.runtime.committed.connect(committed)
	h.native_motion_completed.connect(completed)
	Meter.events = []; frame_rows = []; commit_frame = -1; complete_frame = -1
	last_usec = Time.get_ticks_usec(); recording = true
	await frames(20)
	var start_frame := Engine.get_process_frames()
	var accepted: Dictionary = h.runtime.request_action({"kind":1})
	check(accepted.status == 0,"shift accepted")
	await idle(h)
	await frames(40)
	recording = false
	var after = ids(level)
	check(commit_frame >= start_frame and complete_frame == commit_frame,"native final frame and commit")
	check(h.runtime.get_state().player.location.layer == 1,"target inner world")
	check(before.skin == after.skin and before.models == after.models,"skin model identity survives shift")
	check(before.atmosphere == after.atmosphere,"backdrop identity survives shift")
	check(h.host_issues.is_empty(),"no host issues")
	var shot := ""
	if repeat == 0:
		var until := Time.get_ticks_msec()+400
		while Time.get_ticks_msec()<until: await process_frame
		var atmosphere = level.get_node("world_atmosphere")
		atmosphere.set_dynamic_enabled(false)
		atmosphere._material.set_shader_parameter("phase",0.0)
		await frames(3)
		await RenderingServer.frame_post_draw
		shot = "%s_%s_final.png" % [map,variant]
		check(root.get_texture().get_image().save_png(out.path_join(shot)) == OK,"capture actual variant")
	rows.append({"warm_us":warm_us,"map":map,"variant":variant,"repeat":repeat,"start_frame":start_frame,"commit_frame":commit_frame,
		"complete_frame":complete_frame,"initialization":initialization,"events":Meter.events.duplicate(true),
		"frames":frame_rows.duplicate(true),"before":before,"after":after,"state_before":state_before,
		"state_after":h.runtime.get_state(),"screenshot":shot})
	print("TRIAL ",map," ",variant," ",repeat," terminal ",commit_frame)
	await lifecycle(level)
	level.queue_free();await frames(12)
func run():
	check(OS.get_user_data_dir().replace("\\","/").begins_with(out+"/profile/"),"isolated profile")
	root.size = Vector2i(960,720)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	gpu_supported = RenderingServer.has_method("viewport_set_measure_render_time")
	if gpu_supported: RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	RenderingServer.frame_post_draw.connect(drawn)
	var variants := ["baseline","geometry"]
	for repeat in 3:
		var order = variants.duplicate()
		if repeat == 1: order.reverse()
		if repeat == 2: order = variants.slice(3)+variants.slice(0,3)
		for map in [&"face_lock_lab",&"rubik_spatial_puzzle_01"]:
			for variant in order: await trial(map,variant,repeat)
	var report := {"checks":checks,"failures":failures,"rows":rows,"gpu_timer_api":gpu_supported,
		"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),
		"gpu":RenderingServer.get_video_adapter_name(),"profile":OS.get_user_data_dir(),"human_qa":"NOT_RUN"}
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report))
	quit(0 if failures.is_empty() else 1)

func lifecycle(level):
	var runtime = level.host.runtime
	var reader = Meter.Reader.new()
	var state: Dictionary = runtime.get_state()
	var expected: Dictionary = Meter.Geometry.snapshot(runtime.get_level(),state)
	var first: Dictionary = reader.snapshot(runtime,state)
	check(first==expected,"reader equals uncached geometry")
	first.value.clear()
	check(reader.snapshot(runtime,state)==expected,"miss return mutation isolated")
	var hit: Dictionary = reader.snapshot(runtime,state)
	hit.value.clear()
	check(reader.snapshot(runtime,state)==expected,"hit return mutation isolated")
	var projected: Dictionary = state.duplicate(true)
	projected.camera_quadrant=(int(state.camera_quadrant)+1)%4
	var prior: Dictionary = reader.statistics()
	check(reader.snapshot(runtime,projected)==Meter.Geometry.snapshot(runtime.get_level(),projected),"non-current query exact")
	check(reader.statistics().misses==prior.misses+1,"non-current cannot hit")
	var original_scope: Dictionary = runtime.get_presentation_scope()
	level.host.reset_lab()
	await idle(level.host)
	await frames(12)
	check(runtime.get_presentation_scope()!=original_scope,"real Reset changes scope")
	prior = reader.statistics()
	state = runtime.get_state()
	check(reader.snapshot(runtime,state)==Meter.Geometry.snapshot(runtime.get_level(),state),"Reset fresh snapshot")
	check(reader.statistics().misses==prior.misses+1,"Reset invalidates cache")
	check(reader.snapshot(runtime,state)==Meter.Geometry.snapshot(runtime.get_level(),state),"Reset hit exact")
	prior = reader.statistics()
	check(runtime.request_action({"kind":9,"camera_quadrant":(int(state.camera_quadrant)+1)%4}).status==0,"real camera commit accepted")
	await idle(level.host)
	state = runtime.get_state()
	check(reader.snapshot(runtime,state)==Meter.Geometry.snapshot(runtime.get_level(),state),"new commit exact")
	check(reader.statistics().misses==prior.misses+1,"new commit invalidates")
	var other = load("res://foundation/game_feel/runtime_facade.gd").new()
	check(other.load_level(runtime.get_level()).ok,"second real runtime loaded")
	prior = reader.statistics()
	check(reader.snapshot(other,other.get_state())==Meter.Geometry.snapshot(other.get_level(),other.get_state()),"other owner exact")
	check(reader.statistics().misses==prior.misses+1,"runtime owner invalidates")
	other.interrupt("UNLOAD")
	check(not reader.snapshot(other,{}).ok and not reader.statistics().cached,"real unload clears")
	reader.clear()
	check(not reader.statistics().cached,"explicit clear")
	check(not reader.snapshot(null,{}).ok and not reader.statistics().cached,"unavailable fails closed")
