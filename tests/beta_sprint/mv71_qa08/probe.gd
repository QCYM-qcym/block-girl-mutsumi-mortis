extends "res://tests/beta_sprint/spatial_formal/shell_lifecycle.gd"
## MV70 private campaign harness. The isolated CPU run times unmodified public calls.
const Session = preload("res://foundation/runtime/runtime_session.gd")
const Key = preload("res://foundation/contracts/state_key.gd")
const Data = preload("res://foundation/contracts/contract_validation.gd")
const Rules = preload("res://foundation/rules/rule_records.gd")
const Kernel = preload("res://foundation/rules/puzzle_rule_kernel.gd")
const Derived = preload("res://foundation/rules/derived_state_resolver.gd")
const Safety = preload("res://foundation/validation/safety_queries.gd")
const Lighting = preload("res://foundation/celestial/logical_lighting.gd")
var rows := []
var hashes := {}
var stage := ""
var trace := {}
var active := false
var origin := 0
var previous := 0
var costs := {}

func stamp(key: String) -> void:
	if active: trace[key] = Time.get_ticks_usec()-origin

func draw() -> void:
	if not active: return
	var now := Time.get_ticks_usec()
	trace.last = now-previous
	trace.draw_end = now-origin
	previous = now

func bench(key: String, fn: Callable) -> Variant:
	var t := Time.get_ticks_usec()
	var result = fn.call()
	costs[key] = Time.get_ticks_usec()-t
	return result

func route(index: int) -> Array:
	var routes = Factory.witnesses(Factory.ids()[index])
	return routes.solution_east if index==4 else routes.solution

func cpu(index: int) -> void:
	var baked := Factory.bake(Factory.ids()[index])
	var runtime := Session.new()
	check(runtime.load_level(baked.level).ok,"bake")
	for cycle in 2:
		if cycle: runtime.reset()
		for step in route(index):
			costs = {"level":index+1,"cycle":cycle}
			var result = bench("request",runtime.request_action.bind(step))
			check(result.status==0,"request")
			if step.kind!=1:
				check(not runtime.finish_local(runtime.transaction_id,runtime.generation).ignored,"approach")
				continue
			var level = runtime.level.duplicate(true)
			var state = runtime.state.duplicate(true)
			var ctx = runtime.context.duplicate(true)
			check(ctx.local_moves.is_empty(),"no local moves")
			var done = bench("finish",runtime.finish_global.bind(runtime.transaction_id,runtime.generation))
			check(not done.ignored and done.transition.status==0,"finish")
			var count := Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)
			check(bench("level_shape",Data.validate_level_shape.bind(level)).is_empty(),"shape")
			check(bench("state_shape",Data.validate_state_shape.bind(level,state)).is_empty(),"state")
			check(bench("context",Rules.context_issues.bind(level,ctx)).is_empty(),"context")
			check(bench("current",Kernel._current.bind(level,state,step)).is_empty(),"current")
			var idle = bench("idle",Kernel._evaluate_idle.bind(level,state,step))
			check(idle.next_state==runtime.state,"idle match")
			var next: Dictionary = runtime.state
			check(bench("mapping",Derived.shift_mapping.bind(level,state)).mapping!=null,"mapping")
			check(bench("motion",Safety.validate_motion.bind(level,state,next,step)).status==0,"motion")
			check(bench("candidate",Safety.validate_state.bind(level,next)).status==0,"candidate")
			var lights := 0
			var reference := {}
			var t := Time.get_ticks_usec()
			for face in level.faces:
				if face.walkable:
					reference[face.face_id] = Derived.light(level,next,face.face_id)
					lights+=1
			costs.lights = Time.get_ticks_usec()-t
			costs.faces = lights
			t = Time.get_ticks_usec()
			var snapshot := Derived.snapshot(level,next)
			var cubes: Array[Dictionary] = []
			cubes.assign(snapshot.value.cubes)
			var slot: Dictionary = level.celestial.slots.filter(func(s): return s.slot_id==next.celestial.slot_id)[0]
			var batch := {}
			for anchor in snapshot.value.anchors:
				if reference.has(anchor.face_id):
					batch[anchor.face_id] = Lighting.query(anchor,slot,cubes)
			costs.shared_snapshot = Time.get_ticks_usec()-t
			check(batch==reference and lights>0,"same light results")
			var key1 = bench("key_base",Key.build.bind(level,ctx.ticket.base_state))
			var key2 = bench("key_actual",Key.build.bind(level,state))
			check(key1.ok and key2.ok and key1.key==key2.key,"keys")
			check(bench("complete",Kernel.complete_global.bind(level,state,ctx)).next_state==runtime.state,"pure completion")
			costs.resource_delta = Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)-count
			rows.append(costs)
			print(costs)
			break

func run() -> void:
	evidence = OS.get_environment("MV71_OUT")
	save_path = "user://mv71_qa08/"+evidence.get_file()+".json"
	if not evidence.begins_with("E:/godot/qa/mv71-qa08-") or FileAccess.file_exists(save_path) \
			or not OS.get_user_data_dir().replace("\\","/").begins_with(evidence.get_base_dir()+"/profile/APPDATA/") \
			or OS.get_cmdline_user_args()!=PackedStringArray(["--shell-save="+save_path]):
		quit(2)
		return
	for id in Factory.ids(): expected.append("spatial_"+str(id))
	stage=evidence.get_file()
	if stage=="kernel":
		for index in [0,2,4]: cpu(index)
		write_report()
		quit()
		return
	change_scene_to_file("res://game/shell/game_feel_shell.tscn")
	await scene_changed
	shell = current_scene
	check(shell.store.path==save_path,"slot")
	root.size = Vector2i(960,720)
	await delay(0.5)
	check(RenderingServer.get_current_rendering_method()==("forward_plus" if stage=="forward" else "gl_compatibility"),"backend")
	RenderingServer.frame_post_draw.connect(draw)
	RenderingServer.frame_pre_draw.connect(stamp.bind("pre_draw"))
	process_frame.connect(stamp.bind("process"))
	shell.progress.unlocked = expected.duplicate()
	for index in [0,2,4]:
		shell.start_level(expected[index+5])
		game = shell.adapter.level
		var host = game.host
		host.runtime.committed.connect(func(_s): stamp("commit_tail"))
		host.native_motion_completed.connect(func(_identity,_data): stamp("native_end"))
		for cycle in 2:
			await delay(0.5)
			for step in route(index):
				if step.kind==1:
					await measure(host,index,cycle,step)
				else:
					check(host.runtime.request_action(step).status==0,"approach")
					await settle(host)
			await delay(0.5)
			check(shell.state==shell.State.LEVEL_COMPLETE,"goal")
			if cycle==0: await action("replay")
		game = null
		shell.show_main_menu()
		await delay(0.2)
	write_report()
	shell.call_deferred("request_quit")

func write_report() -> void:
	var f := FileAccess.open(evidence.path_join("report.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"frames":hashes,"checks":checks,"failures":failures,"rows":rows},"\t"))
	f.close()

func materials(host) -> Array:
	var result := []
	for mesh in host.geometry_root.get_children():
		if not mesh is MeshInstance3D: continue
		var mat = mesh.material_override
		while mat:
			result.append(mat.get_instance_id())
			mat = mat.next_pass
	return result

func grab(label: String) -> int:
	var path := evidence.path_join(label+".png")
	var t := Time.get_ticks_usec()
	check(root.get_texture().get_image().save_png(path)==OK,"shot")
	hashes[label]=FileAccess.get_sha256(path)
	return Time.get_ticks_usec()-t

func measure(host,index: int,cycle: int,step: Dictionary) -> void:
	var tag := "S0%d_%d"%[index+1,cycle]
	var before := materials(host)
	trace = {"level":index+1,"cycle":cycle,"old":before.size()}
	var resources := Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)
	if stage=="capture": trace.capture_before=grab(tag+"_before")
	await RenderingServer.frame_post_draw
	await process_frame
	origin = Time.get_ticks_usec()
	previous = origin
	active = true
	var result = host.runtime.request_action(step)
	stamp("request")
	check(result.status==0,"shift")
	await settle(host)
	active = false
	trace.resource_delta = Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)-resources
	check(trace.has("native_end") and trace.has("commit_tail") and host.runtime.get_state().player.location.layer==1,"native shift")
	var after := materials(host)
	trace.new_count = after.size()
	trace.reused = after.filter(func(id): return id in before).size()
	if stage=="capture": trace.capture_after=grab(tag+"_after")
	# Separate allocation control duplicating the actual material resources.
	# No assignment to meshes. This does not measure GPU compilation or scene rebuild.
	var copies := []
	var t := Time.get_ticks_usec()
	for mesh in host.geometry_root.get_children():
		if mesh is MeshInstance3D and mesh.material_override:
			copies.append(mesh.material_override.duplicate(true))
	trace.duplicate_us = Time.get_ticks_usec()-t
	trace.copies = copies.size()
	rows.append(trace)
	print(trace)
