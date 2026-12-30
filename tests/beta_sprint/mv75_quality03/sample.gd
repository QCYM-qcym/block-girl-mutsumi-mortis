extends "res://tests/beta_sprint/spatial_formal/shell_lifecycle.gd"

var rows := []
var current := OS.get_environment("MV75") == "new"
var previous := {}
var last_scope := {}
const Geo = preload("res://foundation/spatial/surface_geometry.gd")
const Identity = preload("res://foundation/contracts/state_key.gd")
var stats := []
var tag := ""

func frames(n):
	for i in n: await RenderingServer.frame_post_draw

func sample(label, goal=false):
	await frames(8)
	game = shell.adapter.level
	var host = game.host
	var rt = host.runtime
	var state = rt.get_state()
	var scope = rt.get_presentation_scope()
	var count = rt.get_commit_count()
	var accents = game.get_node("mechanism_accents").snapshot()
	var key = tag+"_"+label
	check(accents.scope==scope and accents.last_failure=="", key+" accent scope")
	for record in accents.records:
		if record.kind=="GOAL": check(record.completed==goal,key+" goal marker")
	check(game._completed==goal and host._goal_announced==goal and (shell.state==shell.State.LEVEL_COMPLETE)==goal,key+" completion")
	check(host.status.text.contains("已抵达目标")==goal,key+" status")
	check((game._guide.objective in ["本章已完成。","已到达终点。"])==goal,key+" guidance")
	var row = {"id":tag,"label":key,"state":state,"scope":scope,"count":count,"guide":game._guide,
		"records":accents.records,"status":host.status.text,"goal":goal,"contact":game._contact_face,"upper":game._upper_face}
	if goal or label=="start":
		var path = evidence.path_join(key+".png")
		var err = root.get_texture().get_image().save_png(path)
		check(err==OK,key+" capture")
		row.sha=FileAccess.get_sha256(path)
	rows.append(row)
	print(key," ",count," ",scope.generation)
	var truth = Goal.is_goal(rt.get_level(),state)
	check(truth.ok and truth.is_goal==goal,key+" evaluator")
	projection(host,row,true)
	previous = state.duplicate(true)
	last_scope = scope

func projection(host,row,spatial):
	var rt = host.runtime
	var level = rt.get_level()
	var state = rt.get_state()
	var identity = Identity.build(level,state)
	check(identity.ok and host.host_issues.is_empty(),row.label+" identity")
	row.identity = identity.key
	var geo = Geo.snapshot(level,state)
	check(geo.ok,row.label+" geometry")
	row.geometry = geo.value
	var pose = host.project_pose(state.player)
	check(pose.ok and pose.transform.is_equal_approx(host.actor.transform),row.label+" actor transform")
	row.pose = pose
	row.camera = [host.camera.global_transform,host.camera.size,host.camera.unproject_position(pose.transform.origin)]
	if current:
		check(host.presentation_geometry(state)==geo,row.label+" direct parity")
		if spatial:
			var reader = host._geometry_read
			var entry = reader._entry.duplicate(true)
			check(entry.scope==row.scope and entry.count==row.count and entry.state==state,row.label+" cache owner")
			var before = reader.statistics()
			var copy = host.presentation_geometry(state.duplicate(true))
			copy.value.anchors.clear()
			check(host.presentation_geometry(state)==geo and reader.statistics().hits==before.hits+2,row.label+" isolated hits")
			check(not host.presentation_geometry({}).ok,row.label+" invalid read")
			check(reader._entry==entry,row.label+" invalid preserved")
			stats.append(reader.statistics())
	if not previous.is_empty() and previous!=state:
		row.historical = host.project_pose(previous.player)
		check(row.historical.ok,row.label+" old pose")
		if current:
			check(host.presentation_geometry(previous)==Geo.snapshot(level,previous),row.label+" prior geometry")
			if spatial: check(host._geometry_read._entry.state==state,row.label+" current preserved")
	check(rt.get_state()==state and rt.get_presentation_scope()==row.scope,row.label+" read only")

func cancel_pending(step, label="cancel"):
	var host = game.host
	var rt = host.runtime
	var count = rt.get_commit_count()
	var scope = rt.get_presentation_scope()
	var result = rt.request_action(step)
	check(result.status==0 and not rt.is_idle(),tag+" pending")
	var target = host.project_pose(result.next_state.player)
	check(target.ok,tag+" projected target")
	if current:
		check(host._geometry_read._entry.state==previous,tag+" pending cache preserved")
	await frames(2)
	rt.interrupt("CANCEL")
	await frames(60)
	check(rt.get_state()==previous and rt.get_commit_count()==count and rt.get_presentation_scope()!=scope,tag+" cancelled")
	await sample(label)
	rows[-1].target = target

func core(letter):
	shell.game_feel.launch_lab(letter)
	await frames(24)
	var host = shell.adapter.level
	var rt = host.runtime
	if not rt.is_loaded():
		quit(2)
		return
	previous = {}
	check(host.map_letter==letter and shell.game_feel.lab_active,"core loaded")
	for i in 4:
		if i in [1,2]:
			await tap(KEY_F if i==1 else KEY_D)
			await settle(host)
		if i==3: host.reset_lab()
		await frames(14)
		var state = rt.get_state()
		var goal = Goal.is_goal(rt.get_level(),state)
		var key = letter+str(i)
		check(goal.ok and goal.is_goal==(i==2) and str(state.player.location.cube_id)==["source","target","exit","source"][i],key+" core route")
		var row = {"label":key,"state":state,"scope":rt.get_presentation_scope(),"count":rt.get_commit_count(),"goal":goal.is_goal,"guide":host._guide.text}
		projection(host,row,false)
		previous=state
		var path = evidence.path_join(key+".png")
		var err = root.get_texture().get_image().save_png(path)
		check(err==OK,key+" image")
		row.sha = FileAccess.get_sha256(path)
		rows.append(row)
		print(key," ",row.count)
	shell.pause_game()
	await action("main")
	await frames(10)
	check(not rt.is_loaded() and not is_instance_valid(host),letter+" unloaded")

func play(route, prefix, finish):
	for i in route.size():
		var result = game.host.runtime.request_action(route[i])
		check(result.status==0,tag+" accepted "+str(route[i]))
		await settle(game.host)
		await sample(prefix+str(i),finish and i==route.size()-1)

func run():
	evidence = OS.get_environment("ART05")
	assert(evidence.begins_with("E:/godot/qa/mv75-quality03-"))
	assert(OS.get_user_data_dir().replace("\\","/").begins_with(evidence.get_base_dir()+"/profile/APPDATA/"))
	save_path="user://mv75_quality03/fresh.json"
	assert(not FileAccess.file_exists(save_path))
	for id in Factory.ids(): expected.append("spatial_"+str(id))
	shell=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path=save_path
	root.add_child(shell)
	await frames(10)
	await action("new")
	var recipes = JSON.parse_string(FileAccess.get_file_as_string("res://tests/beta_sprint/shell_batch_02/delivered_routes.json"))
	for index in 5:
		await frames(20)
		game=shell.adapter.level
		match index:
			0: await route_l01("normal")
			1: await route_l02("normal")
			2: await route_l03("alternate_views")
			_: await delivered_route(recipes.routes[expected[index]])
		await frames(20)
		if index<4: await action("next")
	for index in range(5,10):
		tag = "S0"+str(index-4)
		previous={}
		await action("next")
		await sample("start")
		check(shell.current_id==expected[index],tag+" entry")
		var initial = previous
		var w = Factory.witnesses(game.map_id)
		var route = w.get("solution",w.get("solution_after_loop",w.get("solution_east")))
		await cancel_pending(w.solution_south[0] if index==8 else route[0])
		await play(route.slice(0,1),"pre",false)
		if index in [5,8]: await cancel_pending(route[1],"cancel_special")
		var old_scope = last_scope
		shell.pause_game()
		await action("reset")
		await sample("reset")
		check(last_scope!=old_scope and previous==initial,tag+" reset generation")
		if index==6:
			await play(w.closed_loop,"loop",false)
			check(initial.player.location==previous.player.location and initial.player.orientation!=previous.player.orientation,"same location different orientation")
			await play(w.solution_a,"a",true)
		else: await play(route,"route",true)
		old_scope=last_scope
		await action("replay")
		await sample("replay")
		check(last_scope!=old_scope and previous==initial,tag+" replay generation")
		if index==6:
			await play(w.solution_a,"direct",true)
			await action("replay")
			await sample("replay2")
		old_scope=last_scope
		var reader = game.host._geometry_read if current else null
		var rt = game.host.runtime
		shell.pause_game()
		await action("main")
		await frames(6)
		check(shell.adapter.level==null and not is_instance_valid(game),tag+" detached")
		check(not rt.is_loaded(),tag+" unloaded")
		if current: check(not reader.statistics().cached and reader._runtime==null,tag+" reader released")
		await action("select")
		await action("level:"+expected[index])
		await sample("return")
		check(last_scope.session_id!=old_scope.session_id and previous==initial,tag+" fresh session")
		await play(w.get("solution_b",w.get("solution_south",route)),"again",true)
		check(shell.store.load_save().completed==expected.slice(0,index+1),tag+" progress")
	await action("main")
	await frames(20)
	for letter in ["a","b"]: await core(letter)
	var report = {"rows":rows,"stats":stats,"checks":checks,"failures":failures,"pid":OS.get_process_id(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"method":RenderingServer.get_current_rendering_method(),
		"display":DisplayServer.get_name(),"user_dir":OS.get_user_data_dir()}
	FileAccess.open(evidence.path_join("shots.json"),FileAccess.WRITE).store_string(JSON.stringify(report))
	print("AUDIT_DONE")
	shell.call_deferred("request_quit")
