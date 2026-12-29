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
		var tag := "%s_%s_q%d"%[code_name,stage,q]
		var stamp: MeshInstance3D
		for node in lab.get_node("MechanismAccents").get_children():
			if node.get_meta("kind","")=="MOVE_EDGE" and not node.get_meta("branching",true):
				stamp=node.get_node("Inlay")
		check(is_instance_valid(stamp) and stamp.visible,"actual single-edge inlay")
		var face: String = stamp.get_parent().get_meta("face_id")
		check(face==("corner/TOP" if code_name=="S02" else "return/TOP"),"correct support")
		var before: Transform3D = lab.camera.global_transform
		var center: Vector2 = lab.camera.unproject_position(stamp.global_position)
		var zoom: float = root.size.y/lab.camera.size
		var records: Array = level_node.get_node("mechanism_accents").snapshot().records
		await shot(tag)
		captures[-1].merge({"center":[center.x,center.y],"zoom":zoom,"face":face,"marks":records,"world":s.player.location.layer,"pose":str(lab.actor.global_transform),"camera":str(before),"priority":stamp.material_override.render_priority})
		# Isolate the single decal in the private fixture only.
		stamp.hide()
		await frames(2)
		await shot(tag+"_control")
		stamp.show()
		await frames(2)
		check(lab.runtime.get_state()==s and lab.camera.global_transform==before,"same-state control")
	await play([{"kind":9,"camera_quadrant":origin}])

func run() -> void:
	evidence=OS.get_environment("MV41_CAPTURE")
	if not evidence.begins_with("E:/godot/qa/mv41-art005-") or DisplayServer.get_name()=="headless":
		quit(2)
		return
	create_timer(250).timeout.connect(func(): quit(2))
	var catalog=load("res://game/shell/level_catalog.gd").new()
	var index:=0
	for entry in catalog.entries:
		if not entry.id.begins_with("spatial_"): continue
		index+=1
		if index not in [2,4,5]: continue
		code_name="S0"+str(index)
		trace.clear()
		shell=load("res://game/shell/game_feel_shell.tscn").instantiate()
		shell.save_path="user://mv41_art005/"+evidence.get_file()+entry.id+".json"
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
		if index==5:
			await play(route.solution_east.slice(0,5))
			check(level_node.get_presentation_world()==1,"natural Inner")
		await observe("free")
		if index==2: await play(route.solution_a.slice(0,2))
		else:
			var offset:=5 if index==5 else 0
			await play(route.solution_south.slice(offset,offset+3))
		check(str(lab.runtime.get_state().player.location.cube_id)==("corner" if index==2 else "return"),"occupied")
		await observe("occupied")
		print(code_name,checks,failures.size())
		shell.show_main_menu()
		shell.queue_free()
		await frames()
	check(captures.size()==48,"three maps, two supports, four directions with controls")
	FileAccess.open(evidence.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"captures":captures},"\t"))
	quit(0 if failures.is_empty() else 1)
