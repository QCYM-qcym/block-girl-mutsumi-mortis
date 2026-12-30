extends "res://tests/beta_sprint/spatial_formal/shell_lifecycle.gd"
## Reuses MV71 shift timing, adding per-action equivalence checks.
const Session = preload("res://foundation/runtime/runtime_session.gd")
const Key = preload("res://foundation/contracts/state_key.gd")
const Kernel = preload("res://foundation/rules/puzzle_rule_kernel.gd")
const Derived = preload("res://foundation/rules/derived_state_resolver.gd")
var outputs := []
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

func record(level: Dictionary,state: Dictionary,result: Dictionary,done: Dictionary) -> void:
	var key := Key.build(level,state)
	check(key.ok,"valid key")
	outputs.append({"key":key.key,"result":result,"done":done,"goal":Goal.is_goal(level,state)})

func cpu(index: int) -> void:
	var baked := Factory.bake(Factory.ids()[index])
	var runtime := Session.new()
	check(runtime.load_level(baked.level).ok,"bake")
	var level: Dictionary = baked.level
	var state: Dictionary = runtime.state.duplicate(true)
	var bad := state.duplicate(true)
	bad.celestial.slot_id = &"missing_test_slot"
	var face = level.faces[0].face_id
	for failure in [Derived.light(level,state,&"absent_face"),Derived.light(level,bad,face),
			Derived.light(level,{},face),Kernel.evaluate_action(level,state,{},runtime.context),
			Kernel.complete_global(level,state,runtime.context),runtime.request_action({"kind":1})]:
		check(not failure.get("ok",false) and failure.get("status",-1)!=0,"negative case")
		outputs.append(failure)
	for cycle in 3:
		runtime.reset()
		for step in route(index):
			costs = {"level":index+1,"cycle":cycle}
			var result = bench("request",runtime.request_action.bind(step))
			check(result.status==0,"request")
			if not result.changed:
				check(runtime._local_id==0 and runtime._global_id==0,"no pending transaction")
				record(level,runtime.state,result,{})
				continue
			var callback := runtime.finish_local if runtime._local_id!=0 else runtime.finish_global
			var done = bench("finish",callback.bind(runtime.transaction_id,runtime.generation))
			check(not done.ignored and done.transition.status==0,"commit")
			record(level,runtime.state,result,done)
			if step.kind==1: rows.append(costs)
		check(Goal.is_goal(level,runtime.state).is_goal,"goal")
	print(index+1," ",rows.size()," ",failures)

func run() -> void:
	evidence = OS.get_environment("MV72_OUT")
	save_path = "user://mv72_qa08/"+evidence.get_file()+".json"
	if not evidence.begins_with("E:/godot/qa/mv72-qa08-") or FileAccess.file_exists(save_path) \
			or not OS.get_user_data_dir().replace("\\","/").begins_with(evidence.get_base_dir()+"/profile/APPDATA/") \
			or OS.get_cmdline_user_args()!=PackedStringArray(["--shell-save="+save_path]):
		quit(2)
		return
	for id in Factory.ids(): expected.append("spatial_"+str(id))
	stage=evidence.get_file()
	if stage.begins_with("cpu"):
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
	check(RenderingServer.get_current_rendering_method()=="gl_compatibility","backend")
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
					var outcome = host.runtime.request_action(step)
					check(outcome.status==0,"approach")
					await settle(host)
					record(host.runtime.get_level(),host.runtime.get_state(),outcome,{})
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
	f.store_string(JSON.stringify({"outputs":outputs,"frames":hashes,"checks":checks,"failures":failures,"rows":rows},"\t"))
	f.close()

func measure(host,index: int,cycle: int,step: Dictionary) -> void:
	trace = {"level":index+1,"cycle":cycle}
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
	check(trace.has("native_end") and trace.has("commit_tail") and host.runtime.get_state().player.location.layer==1,"native shift")
	record(host.runtime.get_level(),host.runtime.get_state(),result,{})
	rows.append(trace)
	print(trace)
