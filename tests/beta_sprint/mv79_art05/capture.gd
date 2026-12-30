extends SceneTree
var game
var light
var folder
var failures := 0
var blocked := 0
var switching := 0
var turning := 0
var rows := PackedStringArray(["step,action,frame,world,view,busy,shift,occlusion,visible,state,goal"])

func _initialize():
	call_deferred("run")

func run():
	var out = OS.get_environment("ART05")
	var method = OS.get_environment("METHOD")
	assert(OS.get_user_data_dir().replace("\\","/").begins_with(out+"/profile/APPDATA/"))
	assert(RenderingServer.get_current_rendering_method()==method)
	folder = out.path_join(method)
	game = load("res://game/levels/mutsumi/batch_02/l05_gate_home.tscn").instantiate()
	root.add_child(game)
	await process_frame
	root.size = Vector2i(960,720)
	game.layout()
	for child in game.get_children():
		if child.get_script()==game.GateLight:
			light=child
	assert(light!=null)
	var sequence = ".UUXURXUURREXRRRXREEEER."
	for step in sequence.length():
		var action = sequence[step]
		print(step," ",action," ",game.mover.cell," ",game.mover.world)
		match action:
			"E": assert(game.view.request_rotate_right())
			"X": assert(game.mover.shift())
			"U","R":
				var axis = 0 if action=="U" else 1
				game.mover.press(1,posmod(axis-game.view.current,4))
				game.mover.release(1)
				assert(game.mover.moving)
		for frame in 36:
			await RenderingServer.frame_post_draw
			var p = game.presenter
			var item = light._veils[0]
			var occ = p.occlusion.get(item.key,false)
			var seen = item.node.is_visible_in_tree()
			var want = item.gate.is_visible_in_tree() and item.gate.state_id in ["available","complete"] and not p.shift_active and not occ
			if seen!=want or (game.mover.world==1 and seen):
				failures+=1
				print("MISMATCH ",step," ",frame)
			for other in light._veils:
				if other.world==1 and other.node.is_visible_in_tree():
					failures+=1
			if occ: blocked+=1
			if p.shift_active: switching+=1
			if game.view.busy: turning+=1
			rows.append("%d,%s,%d,%d,%d,%s,%s,%s,%s,%s,%s"%[step,action,frame,game.mover.world,game.view.current,game.view.busy,p.shift_active,occ,seen,item.gate.state_id,game.graph.complete])
			if (step>=16 or action in ["X","E"]) and frame in [0,5,10,15,20,35]:
				assert(root.get_texture().get_image().save_png(folder.path_join("%02d_%s_%02d.png"%[step,action,frame]))==OK)
		assert(not game.view.busy and game.mover.phase==("complete" if game.graph.complete else "idle"))
	assert(game.graph.complete and game.mover.cell==game.content.goal)
	assert(light._veils[0].gate.state_id=="complete")
	var weak_light = weakref(light)
	game.queue_free()
	await process_frame
	await RenderingServer.frame_post_draw
	assert(weak_light.get_ref()==null)
	assert(root.get_texture().get_image().save_png(folder.path_join("unload.png"))==OK)
	var file=FileAccess.open(folder.path_join("states.csv"),FileAccess.WRITE)
	file.store_string("\n".join(rows))
	file.close()
	print("GOAL_OK mismatches=",failures," occluded=",blocked," shift=",switching," turn=",turning)
	quit(1 if failures or not blocked or not switching or not turning else 0)
