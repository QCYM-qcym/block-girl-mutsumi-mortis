extends "res://tests/beta_sprint/mv49_quality03/probe.gd"

const Maps = preload("res://experiments/spatial_puzzle_batch_01/maps/map_factory.gd")
const SIZES := [Vector2i(900,700),Vector2i(960,720),Vector2i(1280,720),Vector2i(1920,1080)]
var high := false

func run() -> void:
	var stage := out.get_file()
	var slot := "user://mv65_qa08/"+stage+".json"
	if not out.begins_with("E:/godot/qa/mv65-qa08-") or stage not in ["standard","contrast"] \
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
	high = stage=="contrast"
	var ui = shell.game_feel.ui
	await click(shell.view.buttons.settings)
	ui.sliders.hint_strength.grab_focus()
	await tap(KEY_RIGHT)
	if high:
		for i in 4: await tap(KEY_TAB)
		await tap(KEY_SPACE)
	await click(ui.buttons.apply)
	check(store.load_save().settings.game_feel.hint_strength==2,"enhanced")
	for i in range(5,10):
		shell.start_level(catalog.entries[i].id)
		await wait_frames(44)
		var level = shell.adapter.level
		var label := "S0"+str(i-4)
		await tap(KEY_H)
		await wait_frames(8)
		if i==6 or i==8: await sweep(level,label)
		else: await capture(level,label)
		if i in [5,6,9]:
			var routes := Maps.witnesses(level.map_id)
			var steps = routes.get("solution",routes.get("solution_a",routes.get("solution_east")))
			for j in (1 if i!=9 else 4):
				var result = level.host.runtime.request_action(steps[j])
				check(result.status==0,label+" accepted roll")
				await wait_frames(60)
				if i==9 and j==1: await capture(level,label+"_contact")
			await capture(level,label+"_rolled")
			if i!=6:
				await tap(KEY_SPACE)
				await wait_frames(60)
				check(level.get_presentation_world()==1,label+" shifted")
				if i==9: await sweep(level,label+"_inner")
				else: await capture(level,label+"_inner")
		shell.show_main_menu()
		await wait_frames(8)
	var file := FileAccess.open(out.path_join("report.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"failures":failures,"frames":frames,"rows":rows},"\t"))
	file.close()
	shell.call_deferred("request_quit")

func sweep(level,label: String) -> void:
	var first: int = level.host.runtime.get_state().camera_quadrant
	for i in 4:
		var facing: int = level.host.runtime.get_state().camera_quadrant
		check(facing==(first+i)%4,label+" rotation")
		await capture(level,label+"_q"+str(facing))
		await tap(KEY_E)
		await wait_frames(46)

func capture(level,label: String) -> void:
	# Adapted from mv64_quality03: compare rendered badge normals with support.
	var host = level.host
	var state = host.runtime.get_state()
	var hud = level.hud
	var pose = host.project_pose(state.player)
	var upper := 0
	var lower := 0
	if label.begins_with("S02") or label.begins_with("S03") or label.begins_with("S05"):
		for badge in host.actor.get_node("LocalFaceMarks").get_children():
			var dot: float = (-badge.global_basis.z.normalized()).dot(pose.support_normal)
			if dot > 0.999: upper = int(badge.get_meta("local_face"))+1
			if dot < -0.999: lower = int(badge.get_meta("local_face"))+1
		check(upper>0 and lower>0,label+" badge normals")
	var q: int = state.camera_quadrant
	for size in SIZES:
		root.size = size
		await wait_frames(7)
		var tag := str(size.x)+"_"+label
		var text: String = hud.world_label.text
		check(root.size==size and root.get_texture().get_size()==Vector2(size),tag+" actual size")
		check(hud.enhanced_hints and hud._contrast==high,tag+" settings")
		check(hud._strip.modulate.a>0.9 and not hud._strip.text.is_empty(),tag+" hint visible")
		if label in ["S01_rolled","S05_rolled"]:
			check(hud._strip.text.count("\n")==1,tag+" two-line guidance")
		check(hud._quadrant==q and ["北向","东向","南向","西向"][q] in text and text.begins_with(level.get_world_label()),tag+" direction")
		if upper:
			check(("朝上  %d"%upper) in text and text.ends_with("朝下  %d"%lower),tag+" faces")
		else: check("朝上" not in text and "朝下" not in text,tag+" no faces")
		var panels := [hud._header,shell.view.pause_button.get_global_rect()]
		for item in [hud.title_label,hud.world_label,hud.objective_label,hud._strip,hud.footer,hud.feedback_label]:
			if not item.is_visible_in_tree() or item.modulate.a<0.5 or item.text.is_empty(): continue
			check(item.get_visible_line_count()==item.get_line_count(),tag+" lines "+item.name)
			if item in [hud.title_label,hud.world_label,hud.objective_label]:
				check(hud._header.grow(1).encloses(item.get_global_rect()),tag+" header "+item.name)
			else: panels.append(item.get_global_rect())
		for i in panels.size():
			check(root.get_visible_rect().grow(1).encloses(panels[i]),tag+" bounds")
			for j in i: check(not panels[i].intersects(panels[j]),tag+" panel gap")
		rows.append({"tag":tag,"text":text,"badge":[upper,lower],"panels":panels,"hint":hud._strip.text,
			"alpha":hud._strip.modulate.a,"font":hud.world_label.get_theme_font_size("font_size")})
		await shot(tag)
