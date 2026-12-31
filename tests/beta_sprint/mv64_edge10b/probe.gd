extends "res://tests/beta_sprint/mv63_edge10b/probe.gd"
## Use the MV63 private slot in a fresh isolated profile. No external input.
const NOTICE := "前方无路。"

func run() -> void:
	if not out.begins_with("E:/godot/qa/mv64-edge10b-") or not OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/") or OS.get_cmdline_user_args()!=PackedStringArray(["--shell-save="+SLOT]) or FileAccess.file_exists(SLOT):
		quit(2)
		return
	var catalog = load("res://game/shell/level_catalog.gd").new()
	var store = Store.new(SLOT,catalog.first_id())
	var data = store.defaults()
	data.unlocked = catalog.entries.map(func(item): return item.id)
	if not store.save(data):
		quit(2)
		return
	change_scene_to_file("res://game/shell/game_feel_shell.tscn")
	await scene_changed
	var shell = current_scene
	await wait_frames(12)
	check(shell.store.path==SLOT,"private slot")
	for item in catalog.entries:
		if not item.id.begins_with("spatial_"): continue
		shell.start_level(item.id)
		await wait_frames(10)
		root.size = Vector2i(960,720)
		await wait_frames(12)
		var level = shell.adapter.level
		await sample_level(level,item.id,true)
		await verify_notice(level,rows[-1])
		shell.show_main_menu()
		await wait_frames(8)
	var file := FileAccess.open(out.path_join("report.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"failures":failures,"frames":frames,"rows":rows,"profile":OS.get_user_data_dir()},"\t"))
	file.close()
	shell.call_deferred("request_quit")

func verify_notice(level, row: Dictionary) -> void:
	var hud = level.hud
	var id: String = row.id
	var code := KEY_W if row.key=="W" else KEY_A
	check(row.feedback.is_empty(),id+" default edge has no label")
	check(not row.reduced_pose_changed and row.reduced_feedback==NOTICE,id+" static alternative")
	await wait_frames(100)
	check(feedback(hud).is_empty(),id+" timeout")
	key(code,true)
	await wait_frames(9)
	key(code,false)
	check(feedback(hud)==NOTICE,id+" rearmed")
	key(KEY_SPACE,true)
	await wait_frames(2)
	key(KEY_SPACE,false)
	await wait_frames(7)
	row.replacement=feedback(hud)
	check(row.replacement==row.shift_feedback,id+" immediate native feedback priority")
	await shot(id+"_replacement")
	await wait_frames(45)
	check(feedback(hud)!=NOTICE,id+" no stale label")
	key(code,true)
	await wait_frames(9)
	key(code,false)
	check(feedback(hud)==NOTICE,id+" edge after Shift")
	level.reset_level()
	await wait_frames(3)
	check(feedback(hud).is_empty(),id+" reset clears")
	key(code,true)
	await wait_frames(9)
	key(code,false)
	level.set_reduced_motion(false)
	await wait_frames(3)
	check(feedback(hud).is_empty(),id+" disabling clears")
