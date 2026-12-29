extends SceneTree
## Actual formal level wrapper and its read-only HUD DTO, with natural Host completion.
const Wrapper = preload("res://game/levels/mutsumi/spatial_chapter/spatial_level.gd")
const Maps = preload("res://experiments/spatial_puzzle_batch_01/maps/map_factory.gd")
const Key = preload("res://foundation/contracts/state_key.gd")
var checks := 0
var failures: Array[String] = []
var observations: Array[Dictionary] = []
var level: Node3D
var events: Array = []
func check(value: bool, label: String) -> void:
	checks += 1
	if not value: failures.append(label)
func _initialize() -> void:
	create_timer(120).timeout.connect(func():printerr("FORMAL_FEEDBACK_TIMEOUT");quit(2))
	call_deferred("run")
func settle() -> void:
	var deadline := Time.get_ticks_msec()+5000
	while not level.host.runtime.is_idle() or level.host.presenter.snapshot().phase!="IDLE":
		if Time.get_ticks_msec()>deadline: check(false,"natural Host completion timeout");return
		await process_frame
func observe(id: StringName, label: String, action: Dictionary, expected_reason: String, expected_code: int) -> void:
	var runtime: RefCounted=level.host.runtime
	var before: Dictionary=runtime.get_state()
	var hash_before: String=Key.build(runtime.get_level(),before).key
	var count: int=runtime.get_commit_count()
	var result: Dictionary=runtime.request_action(action)
	await settle()
	var event: Dictionary=events[-1]
	var dto: Dictionary=level.get_hint_presentation()
	level.hud.sync()
	check(result.status==1 and result.rejection_code==expected_code and event.reason_category==expected_reason,label+" exact native rejection and category")
	check(runtime.get_state()==before and runtime.get_commit_count()==count and Key.build(runtime.get_level(),runtime.get_state()).key==hash_before,label+" no state/commit effect")
	check(dto.feedback==level.hud.feedback_label.text,label+" actual HUD renders actual public DTO")
	var immutable_before: Dictionary=runtime.get_state()
	var scope_before: Dictionary=runtime.get_presentation_scope()
	for repeat in 5: level.get_hint_presentation()
	check(runtime.get_state()==immutable_before and runtime.get_presentation_scope()==scope_before and runtime.get_commit_count()==count,"HUD read-only calls have no gameplay side effect")
	observations.append({"map_id":id,"label":label,"input_action":action,"native_result":result,"semantic":event.semantic,"reason":event.reason_category,"public_feedback":dto.feedback,"rendered_label_text":level.hud.feedback_label.text,"statekey":hash_before,"commit_delta":runtime.get_commit_count()-count})
func audio_stream_refs() -> Array[WeakRef]:
	var refs: Array[WeakRef] = []
	for child in level.host.audio_bridge.director.get_children():
		if child is AudioStreamPlayer and child.stream is AudioStreamWAV:
			refs.append(weakref(child.stream))
	return refs

func unload_level(id: StringName) -> void:
	# The mixer can retain a playback and its WAV past queue_free and two frames.
	# Observe the actual stream lifetime without holding a strong reference.
	var streams := audio_stream_refs()
	var wrapper: WeakRef = weakref(level)
	level.queue_free()
	level = null
	var deadline := Time.get_ticks_msec() + 2000
	while wrapper.get_ref() != null or streams.any(func(ref: WeakRef): return ref.get_ref() != null):
		if Time.get_ticks_msec() >= deadline: break
		await process_frame
	var remaining := streams.filter(func(ref: WeakRef): return ref.get_ref() != null).size()
	print("FORMAL_UNLOAD ", id, " wav_count=", streams.size(), " retained=", remaining)
	check(not streams.is_empty() and wrapper.get_ref() == null and remaining == 0, String(id) + " wrapper and WAV streams released")

func run() -> void:
	var version: Dictionary=Engine.get_version_info()
	check(version.major==4 and version.minor==7 and version.patch==2,"formal baseline requires Godot4.7.2")
	for id in Maps.ids():
		level=Wrapper.new()
		level.map_id=id
		root.add_child(level)
		await process_frame
		check(level.host.runtime.is_loaded(),String(id)+" actual formal Host loaded")
		level.host.runtime.game_feel_event.connect(func(e):events.append(e))
		match id:
			&"world_shift_gate_lab":
				await observe(id,"no_gate_at_spawn",{"kind":1},"WORLD_NOT_ALLOWED",2010)
				await observe(id,"ordinary_edge",{"kind":0,"face_axis":2},"EDGE",2000)
			&"orientation_loop_lab", &"perspective_fork_lab":
				await observe(id,"no_mapping_at_spawn",{"kind":1},"UNCLASSIFIED_REJECTION",1400)
			&"face_lock_lab", &"rubik_spatial_puzzle_01":
				await observe(id,"locked_gate",{"kind":1},"MECHANISM_LOCKED",2011)
		if id in [&"face_lock_lab",&"rubik_spatial_puzzle_01"]:
			for action in Maps.witnesses(id).wrong_face:
				var step: Dictionary=level.host.runtime.request_action(action)
				check(step.status==0,"wrong-contact-face route is legal Roll")
				await settle()
			var state: Dictionary=level.host.runtime.get_state()
			var actual: Dictionary=level.host.runtime.get_level()
			check(state.mechanism_states[actual.face_locks[0].mechanism_id]!=actual.face_locks[0].latched_state,"legal Roll does not falsely activate wrong contact face")
			observations.append({"map_id":id,"label":"wrong_face_arrival","state":state,"last_semantic":events[-1].semantic,"last_reason":events[-1].reason_category,"public_feedback":level.get_hint_presentation().feedback})
		if id==&"perspective_fork_lab":
			check(level.host.runtime.request_action({"kind":9,"camera_quadrant":0}).status==0,"formal Camera action")
			await settle()
			await observe(id,"fall_wrong_camera",{"kind":0,"face_axis":2},"CAMERA_NOT_ALLOWED",2101)
		check(level.host.host_issues.is_empty(),"Host reports no gameplay/presentation issue")
		await unload_level(id)
	FileAccess.open(OS.get_environment("MV30_EVIDENCE").path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"observations":observations,"doubles":[],"engine":Engine.get_version_info(),"mode":"HEADLESS_FORMAL_HUD_TEXT_NOT_RENDERED_QA"},"\t"))
	print("MV30_FORMAL_FEEDBACK checks=",checks," failures=",failures)
	quit(0 if failures.is_empty() else 1)
