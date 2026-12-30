extends "res://tests/beta_sprint/mv33_rt01/keys.gd"
## Sample settled HUD text after real in-engine keys, using the temporary catalog only.
const SLOT := "user://mv65_ui07/hints.json"
const Extra = preload("res://game/shell/visual_02/extra_hint.gd")
const SIZES := [Vector2i(900,700), Vector2i(960,720), Vector2i(1280,720), Vector2i(1920,1080)]

func run() -> void:
	var profile := out.path_join("profile/APPDATA")
	if not out.begins_with("E:/godot/qa/mv65-ui07-") or not OS.get_user_data_dir().replace("\\","/").begins_with(profile+"/") \
			or OS.get_cmdline_user_args()!=PackedStringArray(["--shell-save="+SLOT]) or FileAccess.file_exists(SLOT):
		quit(2)
		return
	var catalog := Catalog.new()
	var store := Store.new(SLOT,catalog.first_id())
	var data := store.defaults()
	data.unlocked = catalog.entries.map(func(item): return item.id)
	data.settings.game_feel = {"version":1,"hint_strength":2,"input_hints":true,"contrast":false,"reduced_motion":false}
	if catalog.entries.size()!=10 or not store.save(data):
		quit(2)
		return
	change_scene_to_file("res://game/shell/game_feel_shell.tscn")
	await scene_changed
	shell = current_scene
	await resize_to(SIZES[0])
	check(shell.save_path==SLOT and shell.game_feel.options.hint_strength==2,"isolated enhanced profile")
	for i in catalog.entries.size():
		tag = ("L0" if i<5 else "S0") + str(i%5+1)
		shell.start_level(catalog.entries[i].id)
		level = shell.adapter.level
		rt = level.host.runtime if i>=5 else null
		hud = level.hud if rt else level.approved_hud
		await settle()
		check(shell.state==shell.State.PLAYING and hud.enhanced_hints,"formal HUD")
		if rt: await tap(KEY_H)
		await observe("spawn")
		if rt:
			await spatial_route()
			check(level.host.host_issues.is_empty(),"clean spatial host")
		else:
			await classic_route()
		levels += 1
		print("MV65 ",tag," rows=",rows.size()," checks=",checks," failures=",failures.size())
		shell.show_main_menu()
		await process_frame
	var report := {"levels":levels,"checks":checks,"failures":failures,"frames":frames,"rows":rows,
		"gpu":RenderingServer.get_video_adapter_name(),"save":ProjectSettings.globalize_path(SLOT),
		"save_sha256":FileAccess.get_sha256(SLOT),"pid":OS.get_process_id()}
	var file := FileAccess.open(out.path_join("report.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t"))
	file.close()
	shell.call_deferred("request_quit")

func resize_to(size: Vector2i) -> void:
	root.size = size
	for i in 7: await process_frame
	check(root.size==size,"actual viewport")

func observe(label: String, enhanced := false, gallery := false) -> void:
	if rt and not level.get_hint_presentation().hint_visible: await tap(KEY_H)
	var before := state()
	var page := guidance()
	var raw: String = level.get_hint_presentation().hint if rt else level.hints.text
	var line := Extra.describe(level,rt!=null,before.world,raw)
	check(enhanced == (not line.is_empty()),label+" expected trigger")
	check(page.feedback.is_empty() and hud.visible,label+" stable HUD")
	if enhanced:
		check(page.cue.ends_with("\n"+line) and page.cue.count("\n")==1,label+" second line")
		check(line.length()<=18 and line not in page.objective and line not in page.cue.get_slice("\n",0),label+" short and distinct")
		if rt:
			await tap(KEY_H)
			check(guidance().cue.is_empty() and line not in hud._strip.text,label+" H hides clue")
			await tap(KEY_H)
			check(guidance().cue==page.cue,label+" H restores clue")
		else:
			# The chapter-one HUD owns the visibility of automatic clues.
			for strength in [1,0,2]:
				level.apply_accessibility({"hint_strength":strength})
				await process_frame
				var actual := str(guidance().cue)
				var expected: String = ["",page.cue.get_slice("\n",0),page.cue][strength]
				check(actual==expected,label+" strength "+str(strength))
	else:
		check("\n" not in page.cue,label+" no stale second line")
	var marks := []
	if tag in ["L03","L04","L05"]:
		for mark in level.presenter.get_node("EndpointPair")._marks:
			marks.append(mark.joined)
		check(marks==([true] if before.link else [false,false]),label+" rendered endpoint count and state")
		if enhanced:
			match tag:
				"L03": check("合二为一" in line and "看似重合" not in line,label+" separate endpoints")
				"L04": check("菱形" in line and "半环" not in line,label+" current artwork")
				"L05": check("能否接通" in line and "视角" in line,label+" shift alone is conditional")
	rows.append({"tag":tag,"stage":label,"state":before,"hud":page,"extra":line,"joined":marks})
	for size in (SIZES if gallery else [SIZES[0]]):
		if root.size!=size: await resize_to(size)
		check(guidance().cue==page.cue and state()==before,label+" presentation preserves state")
		if not page.cue.is_empty():
			var strip: Label = hud._strip
			var box := strip.get_global_rect()
			check(root.get_visible_rect().encloses(box) and not box.intersects(hud.footer.get_global_rect()),label+" visible")
			check(strip.get_visible_line_count()==strip.get_line_count() and strip.get_line_count()<=2,label+" lines")
		await capture(label+"_"+str(size.x))
	if root.size!=SIZES[0]: await resize_to(SIZES[0])

func walk(keys: Array) -> void:
	for key in keys:
		await tap(key)

func classic_route() -> void:
	match tag:
		"L01":
			await walk([KEY_W,KEY_W,KEY_W])
			await observe("gap",true)
			await tap(KEY_SPACE)
			await observe("shifted")
			return
		"L02":
			await walk([KEY_W,KEY_W])
			await observe("first_shore")
			await walk([KEY_SPACE,KEY_W,KEY_W,KEY_D])
			await observe("second_shore",true)
			await tap(KEY_SPACE)
			await observe("shifted")
			return
		"L03":
			await walk([KEY_D,KEY_D,KEY_D])
		"L04":
			await walk([KEY_W,KEY_A,KEY_SPACE,KEY_W,KEY_W,KEY_D,KEY_D,KEY_D])
		"L05":
			await walk([KEY_W,KEY_W,KEY_SPACE,KEY_W,KEY_D,KEY_SPACE,KEY_W,KEY_W,KEY_D,KEY_D])
			check(state().world==0 and state().q==0 and not state().link,"unaligned surface")
			await observe("wrong_world",true,true)
			await tap(KEY_SPACE)
			check(state().world==1 and state().q==0 and not state().link,"same view, still unconnected")
	check(level.mover.cell==level.content.link_a and not state().link,"at entrance")
	await observe("open",tag!="L05",true)
	if tag=="L03":
		await tap(KEY_Q)
		await observe("west",true)
		await tap(KEY_Q)
		await observe("south",true)
		await tap(KEY_Q)
	else:
		await tap(KEY_E)
	check(state().link,"connected")
	await observe("joined",false,true)
	if tag=="L05":
		await tap(KEY_SPACE)
		check(not state().link and state().world==0 and state().q==1,"aligned but wrong world")
		await observe("aligned_surface",true)
		await tap(KEY_SPACE)
		check(state().link and state().world==1 and state().q==1,"same view, different world")
		await observe("aligned_inner")
	await tap(KEY_W)
	check(level.mover.cell==level.content.link_b,"crossed")
	await observe("across")

func spatial_route() -> void:
	match tag:
		"S01":
			await tap(KEY_D)
			await observe("gate",true)
			await tap(KEY_SPACE)
			await observe("shifted")
			return
		"S02":
			await walk([KEY_D,KEY_S])
			await observe("route_a",true)
			var first: int = level.get_hint_presentation().contact_face
			await walk([KEY_R,KEY_S,KEY_D])
			await observe("route_b",true)
			check(first!=level.get_hint_presentation().contact_face,"different rolls, different faces")
			return
		"S03","S05":
			await walk([KEY_D,KEY_S])
			check(state().lock=="idle","wrong face")
			await observe("wrong",tag=="S03")
			await walk([KEY_R,KEY_S,KEY_D])
			check(state().lock=="latched","lock")
			await observe("latched")
			await walk([KEY_W,KEY_A])
			await observe("unlocked",tag=="S05")
			if tag=="S03": return
			await tap(KEY_SPACE)
			await observe("inner")
	await walk([KEY_E,KEY_F])
	check(state().at=="target_b","detour")
	await observe("branch",tag=="S04")
	await walk([KEY_A,KEY_Q,KEY_Q])
	await observe("return")
	await walk([KEY_D,KEY_E])
	await observe("source")
	await tap(KEY_F)
	check(state().at=="target_a","destination")
	await observe("landed")
