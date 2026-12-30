extends "res://tests/beta_sprint/mv49_quality03/probe.gd"

## Reuse mv65_qa08 isolated HUD capture and mv65_ui07 keyboard paths.
const SIZES := [Vector2i(900,700),Vector2i(960,720)]
var high := false

func run() -> void:
	var stage := out.get_file()
	var slot := "user://mv68_qa08/"+stage+".json"
	if not out.begins_with("E:/godot/qa/mv68-qa08-") or stage not in ["standard","enhanced"] \
			or not OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/") \
			or OS.get_cmdline_user_args()!=PackedStringArray(["--shell-save="+slot]) or FileAccess.file_exists(slot):
		quit(2)
		return
	var catalog = load("res://game/shell/level_catalog.gd").new()
	var store := Store.new(slot,catalog.first_id())
	var data := store.defaults()
	data.unlocked = catalog.entries.map(func(item): return item.id)
	if not store.save(data):
		quit(2)
		return
	change_scene_to_file("res://game/shell/game_feel_shell.tscn")
	await scene_changed
	shell = current_scene
	await wait_frames(12)
	high = stage=="enhanced"
	if high:
		await click(shell.view.buttons.settings)
		shell.game_feel.ui.sliders.hint_strength.grab_focus()
		await tap(KEY_RIGHT)
		await click(shell.game_feel.ui.buttons.apply)
	root.size = SIZES[0]
	await wait_frames(8)
	for i in 10:
		shell.start_level(catalog.entries[i].id)
		await wait_frames(30)
		var level = shell.adapter.level
		var tag := ("L0" if i<5 else "S0")+str(i%5+1)
		var hud = level.hud if i>=5 else level.approved_hud
		if i>=5: await tap(KEY_H)
		await sample(level,hud,tag+"_spawn")
		# Spatial edge notices are only emitted in reduced-motion mode.
		if i>=5: level.apply_accessibility({"reduced_motion":true})
		for code in [KEY_A,KEY_W,KEY_S,KEY_D]:
			await tap(code)
			await wait_frames(5)
			if hud.feedback_label.visible:
				await sample(level,hud,tag+"_edge_"+OS.get_keycode_string(code))
				break
			await wait_frames(45)
			await reset_probe(level,i)
		if i>=5: level.apply_accessibility({"reduced_motion":false})
		await reset_probe(level,i)
		if i in [1,3,4]:
			await tap(KEY_W)
			await wait_frames(45)
		await tap(KEY_SPACE)
		await wait_frames(6)
		await sample(level,hud,tag+"_space")
		await wait_frames(42)
		await reset_probe(level,i)
		var routes := [[KEY_W,KEY_W,KEY_W],[KEY_W,KEY_W,KEY_SPACE,KEY_W,KEY_W,KEY_D],[KEY_D,KEY_D,KEY_D],
			[KEY_W,KEY_A,KEY_SPACE,KEY_W,KEY_W,KEY_D,KEY_D,KEY_D],
			[KEY_W,KEY_W,KEY_SPACE,KEY_W,KEY_D,KEY_SPACE,KEY_W,KEY_W,KEY_D,KEY_D],
			[KEY_D],[KEY_D,KEY_S],[KEY_D,KEY_S],[KEY_E,KEY_F],[KEY_S,KEY_D,KEY_W,KEY_A]]
		for code in routes[i]:
			await tap(code)
			await wait_frames(45)
		await sample(level,hud,tag+"_route")
		var attempt: int = [KEY_W,KEY_D,KEY_D,KEY_W,KEY_D,KEY_A,KEY_SPACE,KEY_SPACE,KEY_W,KEY_F][i]
		if i>=5: level.apply_accessibility({"reduced_motion":true})
		await tap(attempt)
		await wait_frames(5)
		await sample(level,hud,tag+"_try_"+OS.get_keycode_string(attempt))
		print(tag," ",rows.size()," ",failures.size())
		shell.show_main_menu()
		await wait_frames(8)
	var file := FileAccess.open(out.path_join("report.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"failures":failures,"frames":frames,"rows":rows},"\t"))
	file.close()
	shell.call_deferred("request_quit")

func reset_probe(level,index: int) -> void:
	await tap(KEY_R)
	await wait_frames(32)
	if index>=5 and not level.get_hint_presentation().hint_visible: await tap(KEY_H)

func sample(level,hud,tag: String) -> void:
	for size in SIZES:
		root.size = size
		await wait_frames(5)
		var name := tag+"_"+str(size.x)
		check(root.get_texture().get_size()==Vector2(size) and hud.enhanced_hints==high,name+" mode")
		var actor: Rect2
		if level.has_method("get_hint_presentation"):
			actor = level.get_node("marker_layout")._actor_bounds(level.host.actor,level.host.camera)
		else:
			actor = shell.result_framing._mesh_rect(level.presenter.actor,level.presenter.camera)
		check(actor.has_area(),name+" actor")
		var panels := [hud._header,shell.view.pause_button.get_global_rect()]
		var texts := {}
		for item in [hud.footer,hud.feedback_label,hud._strip]:
			if not item.is_visible_in_tree() or item.modulate.a<=0 or item.text.is_empty(): continue
			var rect: Rect2 = item.get_global_rect()
			var key := "footer" if item==hud.footer else ("cue" if item==hud._strip else "feedback")
			texts[key] = item.text
			check(root.get_visible_rect().encloses(rect) and item.get_line_count()==item.get_visible_line_count(),name+" clipped "+key)
			for other in panels: check(not other.intersects(rect),name+" HUD overlap "+key)
			check(not actor.intersects(rect),name+" actor vs "+key)
			panels.append(rect)
		var same: bool = texts.has("feedback") and texts.has("cue") and absf(hud._strip.get_global_rect().get_center().y-hud.feedback_label.get_global_rect().get_center().y)<2
		rows.append({"tag":name,"texts":texts,"same":same,"actor":actor,"panels":panels})
		await shot(name)
