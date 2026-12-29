extends SceneTree
## Public Facade only; no private mapping seam, arbitrary state write or Presenter shortcut.
const Maps=preload("res://experiments/spatial_puzzle_batch_01/maps/map_factory.gd")
const Facade=preload("res://foundation/game_feel/runtime_facade.gd")
const Key=preload("res://foundation/contracts/state_key.gd")
const Kernel=preload("res://foundation/rules/puzzle_rule_kernel.gd")
const Rules=preload("res://foundation/rules/rule_records.gd")
var checks:=0
var failures:Array[String]=[]
var rows:Array[Dictionary]=[]
var runtime:RefCounted
var starts:Array=[]
var events:Array=[]
func check(value:bool,label:String)->void:
	checks+=1
	if not value:failures.append(label)
func _initialize()->void:call_deferred("run")
func finish(result:Dictionary)->Dictionary:
	if result.status!=0 or not result.changed:return {}
	var captured:Array=starts[-1]
	var identity:Dictionary=runtime.get_pending_identity(captured[0],captured[1],captured[2])
	check(not runtime.finish_transition(identity).ignored,"captured official completion commits")
	return identity
func run()->void:
	var version:Dictionary=Engine.get_version_info()
	check(version.major==4 and version.minor==7 and version.patch==2,"formal baseline requires Godot4.7.2")
	for id in Maps.ids():
		var baked:Dictionary=Maps.bake(id)
		check(baked.ok,"real saved level bake")
		if not baked.ok:continue
		runtime=Facade.new()
		runtime.transition_started.connect(func(_r,t,g,b):starts.append([t,g,b]))
		runtime.game_feel_event.connect(func(e):events.append(e))
		check(runtime.load_level(baked.level).ok,"real opt-in Runtime")
		var witnesses:Dictionary=Maps.witnesses(id)
		var route:Array=witnesses.get("solution",witnesses.get("solution_a",witnesses.get("solution_east",[])))
		var prefixes:Array=[[]]
		for index in route.size():
			if route[index].kind==1:
				prefixes.append(route.slice(0,index+1))
				break
		for prefix in prefixes:
			for quadrant in 4:
				var axes:Array=[]
				for direction in [Vector2.UP,Vector2.LEFT,Vector2.DOWN,Vector2.RIGHT]:
					runtime.reset()
					for action in prefix:
						var step:Dictionary=runtime.request_action(action)
						check(step.status==0,"real route to other World")
						finish(step)
					var physical:Dictionary=runtime.get_state()
					finish(runtime.request_action({"kind":9,"camera_quadrant":quadrant}))
					var before:Dictionary=runtime.get_state()
					check(before.player==physical.player and before.world_orientations==physical.world_orientations,"Camera leaves physical orientation and World untouched")
					var key:String=Key.build(baked.level,before).key
					var count:int=runtime.get_commit_count()
					var result:Dictionary=runtime.request_move(direction)
					check(result.action.get("kind")==0 and result.action.get("face_axis") in range(4),"cardinal input yields semantic action")
					axes.append(result.action.get("face_axis",-1))
					check(result==Kernel.evaluate_action(baked.level,before,result.action,Rules.idle_context()),"input does not override actual permission")
					var event:Dictionary=events[-1]
					check(Key.build(baked.level,runtime.get_state()).key==key and runtime.get_commit_count()==count,"request alone has no authoritative commit")
					if result.status==0 and result.changed:
						var busy:Dictionary=runtime.request_move(direction)
						check(busy.status==1 and events[-1].reason_category=="BUSY" and events[-1].semantic=="ACTION_FEEDBACK" and runtime.get_commit_count()==count,"repeated in-flight input is BUSY, not Edge/second move")
						var identity:Dictionary=finish(result)
						check(runtime.get_state()==result.next_state and runtime.get_commit_count()==count+1,"one actual authoritative commit")
						check(runtime.finish_transition(identity).ignored and runtime.get_commit_count()==count+1,"duplicate completion cannot commit twice")
					else:
						check(result.status==1 and runtime.get_state()==before and runtime.get_commit_count()==count,"refused road has no partial state effect")
					rows.append({"map_id":id,"prefix":prefix,"layer":before.player.location.layer,"camera":quadrant,"screen_direction":str(direction),"action":result.action,"status":result.status,"code":result.rejection_code,"reason":event.reason_category,"before_key":key,"after_key":Key.build(baked.level,runtime.get_state()).key})
				check(axes.size()==4 and axes.has(0) and axes.has(1) and axes.has(2) and axes.has(3),"all cardinals express distinct axes at every camera")
				check((axes[0]+2)%4==axes[2] and (axes[1]+2)%4==axes[3],"opposite keys remain opposite")
		runtime.interrupt("UNLOAD")
		runtime=null
		print("CARDINAL AUDITED ",id)
	FileAccess.open(OS.get_environment("MV30_EVIDENCE").path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"rows":rows,"doubles":[],"engine":version,"mode":"PUBLIC_CARDINAL_API_NOT_OS_KEYBOARD"},"\t"))
	print("MV30_CARDINAL checks=",checks," failures=",failures)
	quit(0 if failures.is_empty() else 1)
