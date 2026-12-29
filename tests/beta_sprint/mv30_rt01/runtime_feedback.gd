extends SceneTree
## Only official saved maps, Facade requests/getters and captured completion identities.
const Maps = preload("res://experiments/spatial_puzzle_batch_01/maps/map_factory.gd")
const Facade = preload("res://foundation/game_feel/runtime_facade.gd")
const Key = preload("res://foundation/contracts/state_key.gd")
const Kernel = preload("res://foundation/rules/puzzle_rule_kernel.gd")
const Rules = preload("res://foundation/rules/rule_records.gd")
const Goal = preload("res://foundation/rules/goal_evaluator.gd")
var checks := 0
var failures: Array[String] = []
var rows: Array[Dictionary] = []
var levels: Array[Dictionary] = []
var runtime: RefCounted
var starts: Array = []
var events: Array = []
var initial_key := ""
func check(value: bool, label: String) -> void:
	checks += 1
	if not value: failures.append(label)
func _initialize() -> void:
	call_deferred("run")
func complete(result: Dictionary) -> void:
	if result.status != 0 or not result.changed: return
	var token: Array = starts[-1]
	var identity: Dictionary = runtime.get_pending_identity(token[0],token[1],token[2])
	check(identity.is_read_only(),"native completion identity is read-only")
	check(not runtime.finish_transition(identity).ignored,"official captured completion accepted")
func restore(prefix: Array) -> void:
	runtime.reset()
	check(Key.build(runtime.get_level(),runtime.get_state()).key==initial_key,"Reset restores official spawn")
	for action in prefix:
		var result: Dictionary = runtime.request_action(action)
		check(result.status==0,"authored prefix accepted")
		complete(result)
func probe(id: StringName, label: String, prefix: Array, action: Dictionary) -> void:
	restore(prefix)
	var before: Dictionary = runtime.get_state()
	var count: int = runtime.get_commit_count()
	var key: String = Key.build(runtime.get_level(),before).key
	var event_count := events.size()
	var start_count := starts.size()
	var result: Dictionary = runtime.request_action(action)
	check(result==Kernel.evaluate_action(runtime.get_level(),before,action,Rules.idle_context()),"Facade retains actual Kernel result")
	check(runtime.get_state()==before and runtime.get_commit_count()==count,"request does not commit state")
	var envelope: Dictionary = events[-1] if events.size()>event_count else {}
	check(not envelope.is_empty() and envelope.result==result,"public event preserves full native result")
	if not envelope.is_empty():
		check(envelope.is_read_only() and envelope.result.is_read_only(),"published feedback is immutable")
	if result.status != 0:
		check(not result.changed and result.next_state==null and runtime.is_idle() and starts.size()==start_count,"rejected/error attempt has no transition or partial state")
		check(Key.build(runtime.get_level(),runtime.get_state()).key==key,"rejection/error StateKey unchanged")
	else: complete(result)
	check(runtime.get_commit_count()==count+(1 if result.status==0 and result.changed else 0),"exactly expected authoritative commit count")
	rows.append({"map_id":id,"label":label,"prefix":prefix.duplicate(true),"before_key":key,"before_state":before,"action":action,"result":result,"semantic":envelope.get("semantic"),"reason":envelope.get("reason_category"),"after_key":Key.build(runtime.get_level(),runtime.get_state()).key,"commit_delta":runtime.get_commit_count()-count})
func run() -> void:
	var started := Time.get_ticks_msec()
	var version: Dictionary=Engine.get_version_info()
	check(version.major==4 and version.minor==7 and version.patch==2,"formal baseline requires Godot4.7.2")
	for id in Maps.ids():
		var baked: Dictionary = Maps.bake(id)
		check(baked.ok,String(id)+" formal saved authoring Reader/Baker")
		if not baked.ok: continue
		runtime=Facade.new()
		runtime.transition_started.connect(func(_r,t,g,b): starts.append([t,g,b]))
		runtime.game_feel_event.connect(func(e): events.append(e))
		check(runtime.load_level(baked.level).ok,"load actual formal Runtime")
		initial_key=Key.build(baked.level,runtime.get_state()).key
		var copy: Dictionary=runtime.get_state()
		copy.player.orientation=(copy.player.orientation+1)%24
		var level_copy: Dictionary=runtime.get_level()
		level_copy.content_hash="untrusted caller copy"
		check(Key.build(baked.level,runtime.get_state()).key==initial_key and runtime.get_level().content_hash==baked.level.content_hash,"state/level getter copies cannot mutate authority")
		var witnesses: Dictionary=Maps.witnesses(id)
		var route: Array=witnesses.get("solution",witnesses.get("solution_a",witnesses.get("solution_east",[])))
		check(not route.is_empty(),"real authored route present")
		var prefixes: Array=[[]]
		var prefix: Array=[]
		for action in route:
			prefix.append(action)
			prefixes.append(prefix.duplicate(true))
		if witnesses.has("wrong_face"): prefixes.append(witnesses.wrong_face)
		for index in prefixes.size():
			for axis in 4: probe(id,"prefix%d/move%d"%[index,axis],prefixes[index],{"kind":0,"face_axis":axis})
			probe(id,"prefix%d/shift"%index,prefixes[index],{"kind":1})
			probe(id,"prefix%d/camera_noop"%index,prefixes[index],{"kind":9,"camera_quadrant":1})
		probe(id,"invalid_action",[],{})
		restore(route)
		var goal: Dictionary=Goal.is_goal(baked.level,runtime.get_state())
		check(goal.ok and goal.is_goal,String(id)+" real authored Goal reachable")
		# Paused feedback must stay BUSY; no decorative edge event or state commit.
		runtime.reset()
		runtime.set_paused(true)
		var count: int=runtime.get_commit_count()
		var pause: Dictionary=runtime.request_move(Vector2.UP)
		check(pause.status==1 and events[-1].reason_category=="BUSY" and events[-1].semantic=="ACTION_FEEDBACK" and runtime.get_commit_count()==count,"Pause is BUSY, never Edge")
		runtime.set_paused(false)
		levels.append({"map_id":id,"content_hash":baked.level.content_hash,"initial_key":initial_key,"goal_reached":goal.get("is_goal",false)})
		runtime.interrupt("UNLOAD")
		runtime=null
		print("AUDITED ",id)
		if Time.get_ticks_msec()-started>150000: check(false,"audit cooperative budget exceeded");break
	FileAccess.open(OS.get_environment("MV30_EVIDENCE").path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"rows":rows,"levels":levels,"doubles":[],"engine":Engine.get_version_info(),"mode":"LOGICAL_FACADE_NO_PRESENTATION_CLAIM"},"\t"))
	print("MV30_RUNTIME checks=",checks," failures=",failures)
	quit(0 if failures.is_empty() else 1)
