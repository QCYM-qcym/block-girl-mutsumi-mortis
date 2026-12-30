extends "res://tests/beta_sprint/mv49_quality03/probe.gd"

func run() -> void:
	var stage := out.get_file()
	var slot := "user://mv61_content06/"+stage+".json"
	if not out.begins_with("E:/godot/qa/mv61-content06-") or stage not in ["900","960"] \
			or not OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/") \
			or OS.get_cmdline_user_args()!=PackedStringArray(["--shell-save="+slot]) or FileAccess.file_exists(slot):
		quit(2)
		return
	var size := Vector2i(900,700) if stage=="900" else Vector2i(960,720)
	root.size = size
	await wait_frames(8)
	check(root.size == size, "window")
	var first := await exercise(&"face_lock_lab", "S03")
	var last := await exercise(&"rubik_spatial_puzzle_01", "S05")
	check(first.objective != last.objective, "distinct objectives")
	check(first.hint != last.hint, "distinct hints")
	var report := {"rows":rows,"checks":checks,"failures":failures,"frames":frames,"size":str(size)}
	var f := FileAccess.open(out.path_join("report.json"),FileAccess.WRITE)
	f.store_string(JSON.stringify(report,"\t"))
	f.close()
	quit(0 if failures.is_empty() else 1)


const Maps = preload("res://experiments/spatial_puzzle_batch_01/maps/map_factory.gd")


func exercise(id: StringName, tag: String) -> Dictionary:
	var level = load("res://game/levels/mutsumi/spatial_chapter/" + id + ".tscn").instantiate()
	root.add_child(level)
	level.apply_accessibility({"hint_strength":2})
	await wait_frames(20)
	var initial: Dictionary = level.get_hint_presentation()
	check(not initial.hint_visible and "Space" not in initial.objective, tag+" locked")
	if tag == "S05":
		check("解锁" in initial.objective and "转换点" in initial.objective, "gate purpose")
	await tap(KEY_H)
	await wait_frames(10)
	check(level.get_hint_presentation().hint_visible, tag+" H")
	await inspect_hud(level.hud, tag+"_entry")
	await tap(KEY_H)
	check(not level.get_hint_presentation().hint_visible, tag+" hide")
	await tap(KEY_H)
	level.apply_accessibility({"hint_strength":0})
	var disabled: Dictionary = level.get_hint_presentation()
	check(not disabled.hint_visible and "H：" not in disabled.controls, tag+" disabled")
	level.apply_accessibility({"hint_strength":2})
	var paths := Maps.witnesses(id)
	for action in paths.wrong_face:
		await advance(level, action)
	check("重新" in level.get_hint_presentation().objective, tag+" retry")
	await inspect_hud(level.hud, tag+"_retry")
	await tap(KEY_R)
	await wait_frames(12)
	var reset: Dictionary = level.get_hint_presentation()
	check(reset.objective == initial.objective and reset.hint == initial.hint, tag+" reset")
	if not reset.hint_visible:
		await tap(KEY_H)
	await inspect_hud(level.hud, tag+"_reset")
	for action in paths.get("solution", paths.get("solution_east")):
		await advance(level, action)
		var info: Dictionary = level.get_hint_presentation()
		var cube: StringName = level.host.runtime.get_state().player.location.cube_id
		if cube == &"corner":
			check("已激活" in info.objective, tag+" latched")
			await inspect_hud(level.hud, tag+"_latched")
		elif cube == &"source":
			check("Space" in info.objective, tag+" ready")
			await inspect_hud(level.hud, tag+"_ready")
		elif cube == &"inner_source" and action.kind == 1:
			check("落点" in info.objective and "感应" not in info.hint, "fork")
			await inspect_hud(level.hud, tag+"_fork")
	var goal: Dictionary = level.get_hint_presentation()
	check(level._completed and goal.hint.is_empty() and not goal.hint_visible and "H：" not in goal.controls, tag+" goal")
	await inspect_hud(level.hud, tag+"_goal")
	level.queue_free()
	await wait_frames()
	return initial


func advance(level, action: Dictionary) -> void:
	var runtime = level.host.runtime
	var count: int = runtime.get_commit_count()
	if action.kind == 9 and action.camera_quadrant == runtime.get_state().camera_quadrant:
		# The scene can already face east. Exercise a real camera change first.
		await advance(level, {"kind":9, "camera_quadrant":0})
		count = runtime.get_commit_count()
	var result: Dictionary = runtime.request_action(action)
	await wait_frames(55)
	check(result.status == 0 and runtime.is_idle() and runtime.get_commit_count() == count+1, str(action))
	var info: Dictionary = level.get_hint_presentation()
	check(("Space" in info.controls) == level.host.show_shift_key, "controls "+str(action))
	var offer: bool = level.get_presentation_world() == 0 and bool(level.host.show_shift_key)
	check(("Space" in info.objective) == offer, "gate "+str(action))
	rows.append({"action":action, "location":runtime.get_state().player.location, "guide":info})


func inspect_hud(hud,label: String) -> void:
	var items := []
	for item in [hud.title_label,hud.world_label,hud.objective_label,hud._strip,hud.footer,hud.feedback_label]:
		if not item.is_visible_in_tree() or item.modulate.a<0.5 or item.text.is_empty(): continue
		var rect: Rect2 = item.get_global_rect()
		check(root.get_visible_rect().grow(1).encloses(rect),label+" viewport "+item.name)
		check(item.get_visible_line_count()==item.get_line_count(),label+" lines "+item.name)
		items.append({"rect":str(rect),"text":item.text,"font":item.get_theme_font_size("font_size")})
	rows.append({"tag":label,"items":items})
	await shot(label)
