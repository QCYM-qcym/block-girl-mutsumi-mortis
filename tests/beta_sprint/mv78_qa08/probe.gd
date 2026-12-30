extends "res://tests/beta_sprint/mv37_ui07/controls.gd"
## MV77 Art005 vertex projection, applied to the live menu without camera or pose overrides.
const SLOT := "user://mv78_qa08/menu.json"
const WIDTHS := [900,940,980,1024,1080,1100,1130,1152,1200,1240,1256,1280]
var samples := []

func run() -> void:
	if not out.begins_with("E:/godot/qa/mv78-qa08-") or stage!="menu" \
			or not OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/") \
			or OS.get_cmdline_user_args()!=PackedStringArray(["--shell-save="+SLOT]) or FileAccess.file_exists(SLOT):
		quit(2)
		return
	change_scene_to_file("res://game/shell/game_feel_shell.tscn")
	await scene_changed
	shell = current_scene
	view = shell.view
	host = shell.game_feel
	ui = host.ui
	check(shell.store.path==SLOT,"isolated")
	await frames(12)
	for width in WIDTHS:
		root.size=Vector2i(width,900)
		await frames(12)
		check(root.size==Vector2i(width,900),"viewport")
		for layer in [0,1]:
			section = str(width)+"_"+str(layer)
			await click(view.world_buttons[layer],8)
			await motion(Vector2(width-8,8))
			await frames(6)
			check(view.screen=="main" and view.buttons.continue.disabled and view._world_layer==layer,section)
			await record("idle")
			await gesture(2,35,"turn")
			await gesture(3,27,"lean")
			await click(view.buttons.select,12)
			focus(FIRST)
			await record("catalog")
			await press(KEY_TAB,false,14)
			focus("main")
			await record("catalog_bottom")
			await press(KEY_TAB,true,14)
			focus(FIRST)
			await gesture(2,35,"catalog_turn")
			await gesture(3,27,"catalog_lean")
			await press(KEY_ESCAPE,false,15)
			check(view.screen=="main",section+" return")
		print("WIDTH ",width," ",samples.size()," ",failures.size())
	var hashes := {}
	for entry in shots: hashes[entry.name.get_basename()]=entry.sha256
	var data := {"checks":checks,"failures":failures,"samples":samples,"frames":hashes,"trace":trace}
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(data,"\t"))
	shell.call_deferred("request_quit")

func gesture(index: int, count: int, id: String) -> void:
	await click(view._toolbar.get_child(index),count-1)
	await record(id)
	await frames(51)

func record(id: String) -> void:
	var tag := section+"_"+id
	var v = view.backdrop
	await shot(tag)
	check(v._viewport.size==root.size and v._can_render(),tag+" rendered")
	var angle: Vector3 = v._character.rotation_degrees
	if id.ends_with("lean"): check(angle.z>7.5,tag+" lean")
	if id.ends_with("turn"): check(angle.y>9,tag+" turn")
	var low := Vector2.INF
	var high := -Vector2.INF
	for node in v._character.find_children("*","MeshInstance3D",true,false):
		if not node.is_visible_in_tree(): continue
		for surface in node.mesh.get_surface_count():
			for vertex in node.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				var point: Vector2 = v._camera.unproject_position(node.global_transform*vertex)
				low=low.min(point)
				high=high.max(point)
	var texts := []
	for row in view._rows:
		var item = row.node
		if not item.has_method("_text_end"): continue
		for label in [item._title,item._detail]:
			if not label.is_visible_in_tree(): continue
			var rect: Rect2 = label.get_global_rect()
			var width: float = label.get_theme_font("font").get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x
			texts.append([label.text,rect.end.x,rect.end.y,rect.size.x-width,label.get_line_count(),label.get_visible_line_count()])
	var panel: float = view._panel.size.x
	samples.append({"name":tag,"screen":view.screen,"left":low.x,"panel":panel,"gap":low.x-panel,
		"right":root.size.x-high.x,"top":low.y,"bottom":root.size.y-high.y,"yaw":angle.y,"lean":angle.z,
		"scroll":view._select_scroll.scroll_vertical,"labels":texts})
