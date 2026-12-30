extends "res://tests/beta_sprint/mv37_ui07/controls.gd"

var rows := []
var captures := {}
var actor
var stream: FileAccess
var slot := "user://mv72_inter001/"+stage+".json"
var quiet := stage == "reduced"

func run() -> void:
	if not out.begins_with("E:/godot/qa/mv72-inter001-") or stage not in ["standard","reduced","wide"] or not OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/") or OS.get_cmdline_user_args()!=PackedStringArray(["--shell-save="+slot]) or FileAccess.file_exists(slot):
		quit(2)
		return
	change_scene_to_file("res://game/shell/game_feel_shell.tscn")
	await scene_changed
	shell = current_scene
	view = shell.view
	host = shell.game_feel
	ui = host.ui
	root.size = Vector2i(1280,720) if stage=="wide" else Vector2i(900,700)
	await frames(12)
	if quiet:
		await click(view.buttons.settings,10)
		ui.buttons.reduced_motion.button_pressed = true
		await click(ui.buttons.apply,16)
		check(shell.store.load_save().settings.game_feel.reduced_motion,"saved reduced")
	actor = view.backdrop
	check(actor._reduced == quiet and shell.store.path == slot,"isolated mode")
	stream = FileAccess.open(out+"/frames.rgb",FileAccess.WRITE)
	var lean = view._toolbar.get_child(3)
	var turn = view._toolbar.get_child(2)
	await motion(Vector2(450,100))
	await frames(12)
	await record("idle",480 if stage=="standard" else 90)
	await record("lean",130,lean)
	await record("inner",40,view.world_buttons[1])
	await record("rest",120)
	await record("tilt",130,lean)
	await record("turn",130,turn)
	await record("interrupt",26,lean)
	await record("surface",45,view.world_buttons[0])
	stream.close()
	var controls := {}
	for control in [view._toolbar,view._preview_caption_line,host.lab_entry,view._content]:
		controls[str(control.name)] = str(control.get_global_rect())
	var report := {"checks":checks,"failures":failures,"frames":captures,"rows":rows,"controls":controls,"size":str(root.size)}
	FileAccess.open(out+"/report.json",FileAccess.WRITE).store_string(JSON.stringify(report))
	shell.call_deferred("request_quit")

func record(tag: String, count: int, button = null) -> void:
	var peak := 0.0
	for i in count:
		if button and i < 3:
			var point: Vector2 = button.get_global_rect().get_center()
			if i == 0: await motion(point)
			else: await left(point,i==1)
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var layer: int = actor._layer
		var pose: Vector3 = actor._character.rotation_degrees
		var frame := Engine.get_frames_drawn()
		if not rows.is_empty():
			check(frame == rows.back().frame+1,"draw "+str(frame))
		check(view._world_layer == layer and actor._can_render(),"world "+str(frame))
		peak = maxf(peak,actor._angles.length())
		rows.append({"tag":tag,"i":i,"frame":frame,"layer":layer,"phase":actor._phase,"yaw":pose.y,"lean":pose.z,"y":actor._character.position.y,"gesture":actor._angles.length()})
		if i in [0,25,count-1] or (i in [1,2,3,4,5] and tag in ["surface","inner"]) or (i in [37,48,63] and tag in ["lean","tilt","turn"]) or i==220:
			var label := tag+str(i)
			var path := out+"/"+label+".png"
			check(image.save_png(path)==OK,label)
			captures[label] = FileAccess.get_sha256(path)
		image.convert(Image.FORMAT_RGB8)
		image.resize(224,144,Image.INTERPOLATE_BILINEAR)
		stream.store_buffer(image.get_data())
	if tag in ["lean","turn","tilt","interrupt"]:
		check(peak==0 if quiet else peak>0.09,tag+" amplitude")
	if tag != "interrupt":
		check(actor._angles==Vector2.ZERO,tag+" settled")
	check(actor._layer==int(tag in ["inner","rest","tilt","turn","interrupt"]),tag+" layer")
