extends "res://tests/beta_sprint/ui_motion_native/test_hud.gd"

var level_node
var lab
var code_name: String
var trace := []

func play(steps: Array) -> void:
	for step in steps:
		var result: Dictionary = lab.runtime.request_action(step)
		trace.append(step)
		check(result.status == 0, "accepted "+str(step))
		await settle(lab)
		var deadline := Time.get_ticks_msec()+5000
		while (not lab._camera_motion.is_empty() or not lab._shift_identity.is_empty()) and Time.get_ticks_msec()<deadline:
			await process_frame
		await frames(3)
		check(lab.runtime.is_idle() and lab._camera_motion.is_empty(), "settled")

func observe(stage: String) -> void:
	var origin: int = lab.runtime.get_state().camera_quadrant
	for i in 4:
		var q := (origin+i)%4
		if i: await play([{"kind":9,"camera_quadrant":q}])
		var s: Dictionary = lab.runtime.get_state()
		check(shell.state==shell.State.PLAYING and s.camera_quadrant==q,"live quadrant")
		var cam: Camera3D = lab.camera
		var layout = level_node.get_node("marker_layout")
		var actor: Rect2 = layout._actor_bounds(lab.actor,cam)
		var labels := []
		for mark in lab.geometry_root.get_node("ActionMarkers").get_children():
			for child in mark.get_children():
				if child is Label3D and child.is_visible_in_tree():
					var box: Rect2 = layout._label_rect(child,cam,child.offset,layout._pixel_scale(child,cam))
					labels.append([child.text,str(mark.get_meta("face_id")),str(box),actor.intersects(box)])
		check(str(root.size.x)+"x"+str(root.size.y)==evidence.get_file(),"requested size")
		await shot("%s_%s_w%d_q%d"%[code_name,stage,s.player.location.layer,q])
		captures[-1].merge({"location":s.player.location,"actor":str(actor),"annotations":labels,"trace":trace.duplicate(true),"marks":level_node.get_node("mechanism_accents").snapshot().records})
	await play([{"kind":9,"camera_quadrant":origin}])

func restart() -> void:
	level_node.reset_level()
	trace.clear()
	await frames(8)

func finish_map() -> void:
	await frames(10)
	check(shell.state==shell.State.LEVEL_COMPLETE,"natural goal")
	await shot(code_name+"_complete")

func run() -> void:
	evidence=OS.get_environment("MV40_CAPTURE")
	if not evidence.begins_with("E:/godot/qa/mv40-art005-") or DisplayServer.get_name()=="headless":
		quit(2)
		return
	create_timer(250).timeout.connect(func(): quit(2))
	var catalog=load("res://game/shell/level_catalog.gd").new()
	var index:=0
	for entry in catalog.entries:
		if not entry.id.begins_with("spatial_"): continue
		index+=1
		code_name="S0"+str(index)
		trace.clear()
		shell=load("res://game/shell/game_feel_shell.tscn").instantiate()
		shell.save_path="user://mv40_art005/"+evidence.get_file()+entry.id+".json"
		check(not FileAccess.file_exists(shell.save_path),"fresh")
		shell.catalog_entries.assign([entry])
		root.add_child(shell)
		await frames()
		var dims:=evidence.get_file().split("x")
		root.size=Vector2i(int(dims[0]),int(dims[1]))
		await frames()
		shell.new_game()
		await frames()
		level_node=shell.adapter.level
		lab=level_node.host
		lab.toggle_hint()
		await delay(0.48)
		var route: Dictionary=Factory.witnesses(level_node.map_id)
		await observe("entry")
		if index in [3,5]:
			await play(route.wrong_face)
			await observe("wrong")
			await restart()
			await play(route.correct_face)
			await observe("matched")
			await play(route.solution.slice(2,4) if index==3 else route.solution_east.slice(2,4))
			await observe("unlocked")
			await play([{"kind":1}])
		if index==1:
			await play(route.solution.slice(0,1))
			await observe("gate")
			await play(route.solution.slice(1,2))
			await observe("inner")
			await play(route.solution.slice(2))
		if index==2:
			await play(route.solution_a.slice(0,2))
			await observe("corner")
			await play(route.solution_a.slice(2))
		if index in [4,5]:
			if index==5: await observe("inner")
			var offset:=5 if index==5 else 0
			await play(route.solution_south.slice(offset,offset+2))
			await observe("south_landing")
			await play(route.solution_south.slice(offset+2,offset+3))
			await observe("return")
			await restart()
			await play(route.solution_east.slice(0,offset+2))
			await observe("east_landing")
			await play(route.solution_east.slice(offset+2))
		await finish_map()
		print(code_name, " ",checks," ",failures.size())
		shell.show_main_menu()
		shell.queue_free()
		await frames()
	check(index==5,"five maps")
	FileAccess.open(evidence.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"captures":captures},"\t"))
	quit(0 if failures.is_empty() else 1)
