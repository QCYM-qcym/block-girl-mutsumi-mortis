extends "res://tests/beta_sprint/spatial_formal/shell_lifecycle.gd"

var rows := []
var current := OS.get_environment("MV72") == "new"
var previous := {}
var last_scope := {}
var last_calls := 0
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
	var calls = Goal.calls-last_calls
	check(accents.scope==scope and accents.last_failure=="", key+" accent scope")
	for record in accents.records:
		if record.kind=="GOAL": check(record.completed==goal,key+" goal marker")
	check(game._completed==goal and host._goal_announced==goal and (shell.state==shell.State.LEVEL_COMPLETE)==goal,key+" completion")
	check(host.status.text.contains("已抵达目标")==goal,key+" status")
	check((game._guide.objective in ["本章已完成。","已到达终点。"])==goal,key+" guidance")
	var row = {"id":tag,"label":key,"calls":calls,"state":state,"scope":scope,"count":count,"guide":game._guide,
		"records":accents.records,"status":host.status.text,"goal":goal,"contact":game._contact_face,"upper":game._upper_face}
	if goal or label=="start":
		var path = evidence.path_join(key+".png")
		var err = root.get_texture().get_image().save_png(path)
		check(err==OK,key+" capture")
		row.sha=FileAccess.get_sha256(path)
	rows.append(row)
	print(key," ",calls," ",count," ",scope.generation)
	var truth = Goal.is_goal(rt.get_level(),state)
	check(truth.ok and truth.is_goal==goal,key+" evaluator")
	if current:
		var saved = host._goal_read.duplicate(true)
		check(saved.scope==scope and saved.state==state and saved.count==count and saved.result==truth,key+" exact cache")
		var n = Goal.calls
		var copy = host.presentation_goal(state.duplicate(true))
		copy.issues.append("probe")
		copy.is_goal = not goal
		check(host.presentation_goal(state)==truth and Goal.calls==n,key+" isolated hit")
		if not previous.is_empty() and previous!=state:
			var oracle = Goal.is_goal(rt.get_level(),previous)
			n=Goal.calls
			check(host.presentation_goal(previous)==oracle and Goal.calls==n+1,key+" historical miss")
		check(not host.presentation_goal({}).ok,key+" invalid query")
		check(host._goal_read==saved and rt.get_state()==state,key+" cache preserved")
	previous = state.duplicate(true)
	last_scope = scope
	last_calls = Goal.calls

func play(route, prefix, finish):
	for i in route.size():
		var result = game.host.runtime.request_action(route[i])
		check(result.status==0,tag+" accepted "+str(route[i]))
		await settle(game.host)
		await sample(prefix+str(i),finish and i==route.size()-1)

func run():
	evidence = OS.get_environment("ART05")
	assert(evidence.begins_with("E:/godot/qa/mv72-quality03-"))
	assert(OS.get_user_data_dir().replace("\\","/").begins_with(evidence.get_base_dir()+"/profile/APPDATA/"))
	save_path="user://mv72_quality03/fresh.json"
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
	last_calls=Goal.calls
	for index in range(5,10):
		tag = "S0"+str(index-4)
		previous={}
		await action("next")
		await sample("start")
		check(shell.current_id==expected[index],tag+" entry")
		var initial = previous
		var w = Factory.witnesses(game.map_id)
		var route = w.get("solution",w.get("solution_after_loop",w.get("solution_east")))
		await play(route.slice(0,1),"pre",false)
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
		old_scope=last_scope
		shell.pause_game()
		await action("main")
		await frames(6)
		check(shell.adapter.level==null and not is_instance_valid(game),tag+" detached")
		await action("select")
		await action("level:"+expected[index])
		await sample("return")
		check(last_scope.session_id!=old_scope.session_id and previous==initial,tag+" fresh session")
		await play(w.get("solution_b",w.get("solution_south",route)),"again",true)
		check(shell.store.load_save().completed==expected.slice(0,index+1),tag+" progress")
	var report = {"rows":rows,"checks":checks,"failures":failures,"pid":OS.get_process_id(),
		"driver":RenderingServer.get_current_rendering_driver_name(),"method":RenderingServer.get_current_rendering_method(),
		"display":DisplayServer.get_name(),"user_dir":OS.get_user_data_dir()}
	FileAccess.open(evidence.path_join("shots.json"),FileAccess.WRITE).store_string(JSON.stringify(report))
	print("AUDIT_DONE")
	shell.call_deferred("request_quit")
