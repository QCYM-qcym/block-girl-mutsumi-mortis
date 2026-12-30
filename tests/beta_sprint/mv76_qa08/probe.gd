extends "res://tests/beta_sprint/spatial_formal/shell_lifecycle.gd"
## MV66 isolated campaign with timed HUD captures. X means Space.
var tag := ""
var spatial := false
var rows := []
var hashes := {}

func run() -> void:
	evidence = OS.get_environment("MV76_OUT")
	save_path = "user://mv76_qa08/"+evidence.get_file()+".json"
	if not evidence.begins_with("E:/godot/qa/mv76-qa08-") or FileAccess.file_exists(save_path) \
			or not OS.get_user_data_dir().replace("\\","/").begins_with(evidence.get_base_dir()+"/profile/APPDATA/") \
			or OS.get_cmdline_user_args()!=PackedStringArray(["--shell-save="+save_path]):
		quit(2)
		return
	for id in Factory.ids(): expected.append("spatial_"+str(id))
	change_scene_to_file("res://game/shell/game_feel_shell.tscn")
	await scene_changed
	shell = current_scene
	check(shell.store.path==save_path,"slot")
	shell.adapter.completed.connect(observe_completion)
	root.size = Vector2i(900,700)
	await delay(0.4)
	await action("new")
	for i in 10:
		if i: await action("next")
		await delay(0.5)
		game = shell.adapter.level
		tag = ("L0" if i<5 else "S0")+str(i%5+1)
		spatial = i>=5
		check(shell.current_id==expected[i],tag+" entry")
		await sample("spawn")
		await strengths()
		if spatial:
			await chapter()
		else:
			await classic(["WWWXWWDDDEWWWXWW","WWXWWDXDDD","DDDDEWEAA","WAXWWDDDEWWXWA","WWXWDXWWDDXEWWWXWW"][i])
		check(shell.state==shell.State.LEVEL_COMPLETE and completions.back().real_goal,tag+" goal")
		print(tag," ",rows.size()," ",failures.size())
		if shell.state!=shell.State.LEVEL_COMPLETE: break
		game=null
	check(shell.store.load_save().completed==expected,"ten complete")
	var f := FileAccess.open(evidence.path_join("report.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"frames":hashes,"checks":checks,"failures":failures,"rows":rows,"goals":completions},"\t"))
	f.close()
	game = null
	shell.call_deferred("request_quit")

func strengths() -> void:
	game.apply_accessibility({"input_hints":false})
	await delay(0.1)
	await sample("keys_off")
	game.apply_accessibility({"input_hints":true})
	for value in [0,2]:
		game.apply_accessibility({"hint_strength":value})
		await delay(0.1)
		await sample("hint"+str(value))

func classic(route: String) -> void:
	for letter in route:
		var code: int = {"X":KEY_SPACE,"W":KEY_W,"A":KEY_A,"D":KEY_D,"E":KEY_E}[letter]
		await key(code,true)
		await key(code,false)
		await delay(0.08)
		if shell.state==shell.State.PLAYING: await sample(letter+"_moving")
		await delay(0.55)
		if shell.state!=shell.State.PLAYING: break
		await sample(letter)
		if letter=="E" or (tag in ["L01","L05"] and game.mover.cell==game.graph.PLATE):
			await strengths()

func chapter() -> void:
	if not game.get_hint_presentation().hint_visible: await tap(KEY_H)
	await sample("hint_on")
	if tag in ["S03","S05"]:
		await tap(KEY_D)
		await tap(KEY_S)
		await sample("wrong")
		await tap(KEY_R)
		if not game.get_hint_presentation().hint_visible: await tap(KEY_H)
		await sample("reset")
	var recipes: Dictionary = Factory.witnesses(game.map_id)
	var route: Array = recipes.get("solution",recipes.get("solution_a",recipes.get("solution_south",[])))
	for i in route.size():
		var result: Dictionary = game.host.runtime.request_action(route[i])
		check(result.status==0,tag+str(route[i]))
		await settle(game.host)
		await delay(0.12)
		if shell.state!=shell.State.PLAYING: break
		await sample("step"+str(i),route[i])
		if (tag=="S04" and i==4) or (tag=="S05" and i==9):
			var before = game.host.runtime.get_state().duplicate(true)
			await tap(KEY_H)
			await sample("north_without_hint")
			await key(KEY_F,true)
			await key(KEY_F,false)
			await delay(0.1)
			await sample("north_F")
			await delay(0.75)
			check(before==game.host.runtime.get_state(),tag+" north F must not advance")
			await tap(KEY_H)
			await sample("north_help")
		if i==1:
			await tap(KEY_H)
			await sample("toggle")
			await tap(KEY_H)
			await sample("restore")

func sample(event: String,step: Dictionary={}) -> void:
	await RenderingServer.frame_post_draw
	var label := tag+"_%03d_"%rows.size()+event
	var hud = game.hud if spatial else game.approved_hud
	var state := {}
	if spatial:
		var snapshot = game.host.runtime.get_state()
		state = {"id":snapshot.player.location.cube_id,"mechanisms":snapshot.mechanism_states}
	else:
		state = {"cell":game.mover.cell,"plate":game.graph.plate_pressed,"door":game.graph.door_open,
			"link":game.graph.link.active,"view":game.view.current,"phase":game.mover.phase}
	var shown := {}
	for key_name in ["title_label","world_label","objective_label","_strip","footer","feedback_label"]:
		var item: Label = hud.get(key_name)
		if item and item.is_visible_in_tree() and item.modulate.a>0 and not item.text.is_empty():
			shown[key_name] = item.text
			check(root.get_visible_rect().grow(1).encloses(item.get_global_rect()),label+" bounds "+key_name)
			check(item.get_visible_line_count()>=item.get_line_count(),label+" lines "+key_name)
	var world: int = game.get_presentation_world()
	check(shown.get("world_label","").begins_with("表世界" if world==0 else "里世界"),label+" world")
	check(not shown.get("objective_label","").is_empty(),label+" objective")
	if event=="hint0": check(not shown.has("_strip"),label+" hidden")
	if event=="keys_off": check(not shown.has("footer"),label+" footer")
	if tag=="L03" and event=="W":
		check(shown.objective_label.contains("已到达另一端") and not shown.footer.contains("通过连接"),label+" crossed")
	if spatial:
		var info: Dictionary = game.get_hint_presentation()
		check(shown.has("_strip")==info.hint_visible,label+" hint toggle")
		if tag in ["S03","S05"] and event in ["wrong","step1"]:
			var latched: bool = state.mechanisms.contact_lock=="latched"
			check(latched==(event=="step1") and shown.objective_label.contains("已激活")==latched,label+" face lock")
	elif event=="X" and tag in ["L01","L05"] and game.mover.cell==game.graph.PLATE:
		check(state.plate and state.door and shown.objective_label.contains("门已打开"),label+" plate")
	var path := evidence.path_join(label+".png")
	check(root.size==Vector2i(900,700) and root.get_texture().get_image().save_png(path)==OK,label)
	hashes[label]=FileAccess.get_sha256(path)
	rows.append({"label":label,"state":state,"shown":shown,"step":step,
		"world":game.get_presentation_world(),"content":game.get_hint_presentation().duplicate(true) if spatial else {}})
