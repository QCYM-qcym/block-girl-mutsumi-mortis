extends "res://tests/beta_sprint/spatial_formal/shell_lifecycle.gd"
## Reuse real campaign progression and mv64_quality03 spatial projection.
const CYCLE := [Vector2i(960,720),Vector2i(900,700),Vector2i(1920,1080),Vector2i(1280,720),Vector2i(960,720)]
var rows := []
var hashes := {}
var initial := Vector2i(960,720)
var audit := {}

func run() -> void:
	evidence = OS.get_environment("MV67_OUT")
	save_path = "user://mv67_qa08/"+evidence.get_file()+".json"
	if not evidence.begins_with("E:/godot/qa/mv67-qa08-") or FileAccess.file_exists(save_path) \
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
	check(rows.size()==50 and shell.store.load_save().completed==expected,"ten complete")
	var f := FileAccess.open(evidence.path_join("report.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify({"audit":audit,"frames":hashes,"checks":checks,"failures":failures,"rows":rows,"goals":completions},"\t"))
	f.close()
	game = null
	shell.call_deferred("request_quit")

func action(id: String) -> void:
	if id=="next":
		await result_frames()
		await hit(shell.view.buttons.next)
	else:
		await super.action(id)
	if id in ["new","next"] and shell.current_id in [expected[0],expected[9]]:
		await pause_cycle("L01" if id=="new" else "S05")

func menu_capacity() -> void:
	await result_frames()
	await hit(shell.view.buttons.select)
	check(shell.view.screen=="select","terminal select")

func hover(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.relative = at-root.get_mouse_position()
	Input.parse_input_event(event)
	await process_frame

func hit(control: Control) -> void:
	var at := control.get_global_rect().get_center()
	await hover(at)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.global_position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		Input.parse_input_event(event)
		await process_frame
	for i in 6: await process_frame

func pause_cycle(tag: String) -> void:
	for i in 20: await process_frame
	var view = shell.view
	var ui = shell.game_feel.ui
	var original = shell.adapter.level
	await hit(view.pause_button)
	check(view.screen=="pause",tag+" paused")
	for size in CYCLE:
		await resize_to(size)
		await capture(tag+"_pause",size)
	await hit(view.buttons.settings)
	check(shell.settings_open,tag+" settings")
	for size in CYCLE:
		await resize_to(size)
		await capture(tag+"_settings",size,true)
		ui.buttons.reduced_motion.grab_focus()
		for i in 5: await process_frame
		await capture(tag+"_switches",size,true)
		ui.sliders.master.grab_focus()
		for i in 5: await process_frame
	await hit(ui.buttons.cancel)
	check(view.screen=="pause" and not shell.settings_open and view.buttons.settings.has_focus(),tag+" cancel")
	await hit(view.buttons.resume)
	check(shell.adapter.level==original and shell.state==shell.State.PLAYING,tag+" resumed")

func capture(tag: String,size: Vector2i,settings := false) -> String:
	var label := tag+"_"+str(size.x)
	if hashes.has(label): label += "_restored"
	var view = shell.view
	var ui = shell.game_feel.ui
	var buttons: Dictionary = ui.buttons.duplicate() if settings else view.buttons
	if settings: buttons.merge(ui.sliders)
	var panel: Rect2 = (ui.settings_panel if settings else view._panel).get_global_rect()
	var data := {"panel":str(panel),"buttons":{}}
	var area := root.get_visible_rect()
	check(area.size==Vector2(size) and area.encloses(panel),label+" bounds")
	if not settings:
		var sub: Label = view._subtitle
		data.subtitle = sub.text
		data.rect = str(sub.get_global_rect())
		check(sub.get_visible_line_count()==sub.get_line_count() and area.encloses(sub.get_global_rect()),label+" subtitle")
	for id in buttons:
		var button = buttons[id]
		if not button.is_visible_in_tree(): continue
		var rect: Rect2 = button.get_global_rect()
		if settings and ui.settings_scroll.is_ancestor_of(button):
			var shown: bool = ui.settings_scroll.get_global_rect().encloses(rect)
			if (button is CheckButton)==tag.ends_with("switches"):
				check(shown,label+" scrolled "+id)
			if not shown: continue
		check(area.encloses(rect),label+" "+id+" onscreen")
		if not settings: check(not rect.intersects(view._subtitle.get_global_rect()),label+" subtitle vs "+id)
		data.buttons[id] = str(rect)
		if button is BaseButton and button.disabled: continue
		await hover(rect.get_center())
		var target := root.gui_get_hovered_control()
		check(target==button or (target!=null and button.is_ancestor_of(target)),label+" hover "+id)
	await RenderingServer.frame_post_draw
	audit[label] = data
	var image := root.get_texture().get_image()
	var path := evidence.path_join(label+".png")
	check(image.get_size()==size and image.save_png(path)==OK,label+" viewport")
	hashes[label] = FileAccess.get_sha256(path)
	return label

func resize_to(size: Vector2i) -> void:
	root.size = size
	for i in 12: await process_frame
	await RenderingServer.frame_post_draw

func result_frames() -> void:
	var index := expected.find(shell.current_id)
	var level = shell.adapter.level
	var tag := ("L" if index<5 else "S")+"0"+str(index%5+1)
	check(shell.view.screen=="complete" and completions.back().real_goal,tag+" Goal")
	for size in CYCLE:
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
		var label := await capture(tag,size)
		check(panel.has_area() and actor.has_area() and goal.has_area(),label+" geometry")
		rows.append({"label":label,"panel":panel.end.x,"actor":str(actor),"goal":str(goal),"labels":labels,
			"actor_gap":actor.position.x-panel.end.x,"goal_gap":goal.position.x-panel.end.x})
		print(label," ",actor.position.x-panel.end.x," ",goal.position.x-panel.end.x)
