extends "res://tests/beta_sprint/spatial_formal/shell_lifecycle.gd"
## Reuse real campaign progression and mv64_quality03 spatial projection.
const SIZES := [Vector2i(900,700),Vector2i(960,720),Vector2i(1280,720),Vector2i(1920,1080)]
var rows := []
var hashes := {}
var initial := Vector2i(960,720)
var sweep := false

func run() -> void:
	evidence = OS.get_environment("MV66_OUT")
	sweep = evidence.get_file()=="results"
	for size in SIZES:
		if str(size.x)==evidence.get_file(): initial=size
	save_path = "user://mv66_qa08/"+evidence.get_file()+".json"
	if not evidence.begins_with("E:/godot/qa/mv66-qa08-") or FileAccess.file_exists(save_path) \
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
	await resize_to(initial)
	await fresh_process()
	check(rows.size()==(40 if sweep else 10) and shell.store.load_save().completed==expected,"ten complete")
	var f := FileAccess.open(evidence.path_join("report.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"frames":hashes,"checks":checks,"failures":failures,"rows":rows,"goals":completions},"\t"))
	f.close()
	game = null
	shell.call_deferred("request_quit")

func action(id: String) -> void:
	if id=="next": await result_frames()
	await super.action(id)

func menu_capacity() -> void:
	await result_frames()

func resize_to(size: Vector2i) -> void:
	root.size = size
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw

func result_frames() -> void:
	var index := expected.find(shell.current_id)
	var level = shell.adapter.level
	var tag := ("L" if index<5 else "S")+"0"+str(index%5+1)
	check(shell.view.screen=="complete" and completions.back().real_goal,tag+" Goal")
	for size in ([SIZES[1],SIZES[0],SIZES[2],SIZES[3]] if sweep else [initial]):
		await resize_to(size)
		var panel: Rect2 = shell.view._panel.get_global_rect()
		var actor: Rect2
		var goal: Rect2
		var labels := []
		if index<5:
			var p = level.presenter
			actor = shell.result_framing._mesh_rect(p.actor,p.camera)
			goal = shell.result_framing._mesh_rect(p.mechanisms[level.mover.world]["exit"],p.camera)
		else:
			var host = level.host
			var layout = level.get_node("marker_layout")
			var camera = host.camera
			actor = layout._actor_bounds(host.actor,camera)
			var id = host.runtime.get_state().player.location.cube_id
			for block in host.geometry_root.get_children():
				if block is MeshInstance3D and block.is_visible_in_tree() and block.get_meta("cube_id")==id:
					goal = layout._mesh_bounds(block,camera)
			for marker in host.geometry_root.get_node("ActionMarkers").get_children():
				for item in marker.get_children():
					if item is Label3D and item.is_visible_in_tree() and item.text=="终点":
						var rect: Rect2 = layout._label_rect(item,camera,item.offset,layout._pixel_scale(item,camera))
						labels.append({"rect":str(rect),"gap":rect.position.x-panel.end.x})
		var label := tag+"_"+str(size.x)
		check(panel.has_area() and actor.has_area() and goal.has_area(),label+" geometry")
		var image := root.get_texture().get_image()
		var path := evidence.path_join(label+".png")
		check(image.get_size()==size and image.save_png(path)==OK,label+" viewport")
		hashes[label] = FileAccess.get_sha256(path)
		rows.append({"label":label,"panel":panel.end.x,"actor":str(actor),"goal":str(goal),"labels":labels,
			"actor_gap":actor.position.x-panel.end.x,"goal_gap":goal.position.x-panel.end.x})
		print(label," ",actor.position.x-panel.end.x," ",goal.position.x-panel.end.x)
	if sweep: await resize_to(initial)
