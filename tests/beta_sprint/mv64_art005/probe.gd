extends "res://tests/beta_sprint/mv33_rt01/keys.gd"
const Pair = preload("res://game/levels/mutsumi/batch_01/levels_3d/endpoint_pair.gd")
var pair
var fonts := []

func run() -> void:
	create_timer(220).timeout.connect(func(): printerr("KEY PROBE TIMEOUT"); quit(2))
	var profile := out.path_join("profile/APPDATA")
	if not out.begins_with("E:/godot/qa/mv64-art005-") or not OS.get_user_data_dir().replace("\\","/").begins_with(profile + "/"):
		printerr("Expected private user data directory")
		quit(2)
		return
	var catalog := Catalog.new()
	var store := Store.new(SAVE, catalog.first_id())
	var fixture := store.defaults()
	fixture.unlocked = catalog.entries.map(func(entry): return entry.id)
	if FileAccess.file_exists(SAVE) or FileAccess.file_exists(SAVE + ".bak") or catalog.entries.size() != 10 or not store.save(fixture):
		printerr("Expected clean test-only save for direct level selection")
		quit(2)
		return
	shell = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path = SAVE
	root.add_child(shell)
	await process_frame
	check(shell.progress.unlocked == fixture.unlocked and shell.progress.completed.is_empty(), "selection fixture loaded")
	check(root.size == Vector2i(1280,900), "formal window")
	for i in range(2,5):
		tag = ("L0" if i < 5 else "S0") + str(i % 5 + 1)
		var entry: Dictionary = catalog.entries[i]
		print("PROBE ", tag, " ", entry.id)
		shell.start_level(entry.id)
		level = shell.adapter.level
		hud = level.approved_hud
		await settle()
		initial = state()
		var p = level.presenter
		fonts = [p.link_markers[0].node.font,p.link_markers[1].node.font]
		pair = p.get_node("EndpointPair")
		check(pair is Pair, "production endpoint pair")
		await sample("spawn")
		var prefix: Array = {"L03":[KEY_D,KEY_D,KEY_D],"L04":[KEY_W,KEY_A,KEY_SPACE,KEY_W,KEY_W,KEY_D,KEY_D,KEY_D],"L05":[KEY_W,KEY_W,KEY_SPACE,KEY_W,KEY_D,KEY_SPACE,KEY_W,KEY_W,KEY_D,KEY_D,KEY_SPACE]}[tag]
		for key in prefix: await tap(key)
		check(level.mover.cell==level.content.link_a,"approach")
		await sample("cue")
		send_key(KEY_E)
		await process_frame
		await process_frame
		check(level.view.busy,"turning")
		await capture("turn")
		await settle()
		check(state().link,"connected")
		await sample("east")
		shell.pause_game()
		await process_frame
		check(not pair.visible and not p.link_markers[0].node.visible and not p.link_markers[1].node.visible,"pause hides annotations")
		shell.resume_game()
		await process_frame
		check(pair.visible and pair._marks.size()==1, "resume restores connected pair")
		await tap(KEY_W)
		check(level.mover.cell==level.content.link_b,"crossed")
		await sample("crossed")
		for q in [2,3,0]:
			await tap(KEY_E)
			check(level.view.current==q,"rotated")
			await sample("q"+str(q))
		await tap(KEY_R)
		check(state()==initial,"reset")
		pair.bind(null)
		for row in p.link_markers:
			check(row.node.offset==Vector2.ZERO and is_equal_approx(row.node.pixel_size,0.007),"restore")
		shell.show_main_menu()
		root.size=Vector2i(1280,900)
		await process_frame
		print(tag,checks, failures.size())
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"frames":frames,"rows":rows},"\t"))
	quit(0 if failures.is_empty() else 1)

func sample(stage: String) -> void:
	for extent in [Vector2i(960,720),Vector2i(1280,720),Vector2i(1920,1080),Vector2i(1280,900)]:
		root.size=extent
		for i in 5: await process_frame
		var p=level.presenter
		var connected: bool=p.graph.link.active and not p.view.busy
		var centers := []
		for i in 2:
			var row=p.link_markers[i]
			var label: Label3D=row.node
			var at: Vector3=p.displayed_position(row.anchor.position(),row.anchor.platform)+Vector3.UP*row.lift
			check(label.position.is_equal_approx(at) and label.font==fonts[i],"anchor font")
			check(label.text==("连接成立" if connected else "未连接") and label.visible==level.graph.can_stand(row.anchor.node,level.mover.world),"content")
			if label.visible:
				centers.append(p.camera.unproject_position(label.global_position)+label.offset*Vector2(1,-1)*label.pixel_size*extent.y/p.camera.size)
		if centers.size()==2:
			check((centers[0].distance_to(centers[1])<0.1)==connected,"projection")
			check(pair._marks.size()==(1 if connected else 2),"marks "+stage+str(extent))
		else: check(pair._marks.is_empty(),"single")
		rows.append([tag,stage,str(extent),str(centers),str(pair._marks)])
		await capture(stage+"_"+str(extent.x)+"x"+str(extent.y))
