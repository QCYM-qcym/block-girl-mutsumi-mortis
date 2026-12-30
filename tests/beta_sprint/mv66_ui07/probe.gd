extends "res://tests/beta_sprint/mv37_ui07/controls.gd"
## Real Shell and Goal events. Only the second private slot starts with nine clears.
const Catalog = preload("res://game/shell/level_catalog.gd")
const Store = preload("res://game/shell/save_store.gd")
const SIZES := [Vector2i(900,700),Vector2i(960,720),Vector2i(1280,720),Vector2i(1920,1080)]
var slot: String
var pages := []
var finale := false

func run() -> void:
	slot = "user://mv66_ui07/"+stage+".json"
	var profile := out.get_base_dir()+"/profile/APPDATA/"
	if not out.begins_with("E:/godot/qa/mv66-ui07-") or stage not in ["first","final"] \
			or not OS.get_user_data_dir().replace("\\","/").begins_with(profile) \
			or OS.get_cmdline_user_args()!=PackedStringArray(["--shell-save="+slot]) or FileAccess.file_exists(slot):
		quit(2)
		return
	finale = stage=="final"
	if finale:
		var catalog := Catalog.new()
		var store := Store.new(slot,catalog.first_id())
		var fixture := store.defaults()
		fixture.unlocked = catalog.entries.map(func(entry): return entry.id)
		fixture.completed = fixture.unlocked.slice(0,9)
		fixture.recent = fixture.unlocked.back()
		fixture.has_progress = true
		if not store.save(fixture):
			quit(2)
			return
	change_scene_to_file("res://game/shell/game_feel_shell.tscn")
	await scene_changed
	shell = current_scene
	view = shell.view
	host = shell.game_feel
	ui = host.ui
	root.size = SIZES[0]
	await frames(12)
	check(shell.store.path==slot and shell.store.last_error.is_empty(),"private save")
	view.action_requested.connect(func(action,id): actions.append(action+":"+id))
	shell.adapter.completed.connect(func(): goal_ids.append(shell.current_id))
	await click(view.buttons.continue if finale else view.buttons.new,16)
	game = shell.adapter.level
	await play()
	var report := {"checks":checks,"failures":failures,"pid":OS.get_process_id(),"shots":shots,
		"actions":actions,"trace":trace,"goals":goal_ids,"pages":pages,"timing":observed,
		"save":ProjectSettings.globalize_path(slot),"save_sha256":FileAccess.get_sha256(slot),
		"disk":shell.store.load_save(),"gpu":RenderingServer.get_video_adapter_name()}
	var file := FileAccess.open(out.path_join("report.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t"))
	file.close()
	game = null
	shell.call_deferred("request_quit")

func play() -> void:
	if finale:
		for code in [KEY_S,KEY_D,KEY_W,KEY_A,KEY_SPACE]: await press(code,false,54)
		check(game.get_presentation_world()==1,"reached inner fork")
		await click(view.pause_button,8)
	else:
		await move(Vector2i.UP)
		await press(KEY_ESCAPE)
	focus("resume")
	await inspect("pause")
	view.set_accessibility({"input_hints":false,"contrast":true,"reduced_motion":true})
	await frames(4)
	check(not view._footnote.visible and view.buttons.resume.has_focus(),"pause without input hints")
	await shot("pause_without_hints")
	view.set_accessibility(host.options)
	await frames(4)
	check(view._footnote.visible and view.buttons.resume.has_focus(),"restore hints and keep focus")
	await press(KEY_TAB)
	focus("reset")
	await press(KEY_DOWN)
	focus("settings")
	for i in 2:
		root.size = SIZES[i]
		await frames(6)
		await guard("apply" if i==0 else "cancel")
	root.size = SIZES[0]
	await frames(8)
	await press(KEY_ESCAPE,false,8)
	check(view.screen=="playing","resume")
	if finale:
		await press(KEY_F,false,62)
		check(game.host.runtime.get_state().player.location.cube_id==&"target_a","real fork landing")
	else:
		check(game.mover.cell==game.content.spawn+Vector2i.UP,"preserved move")
		await tap(KEY_R)
	var digest_before := FileAccess.get_sha256(slot)
	await barrier("lock","locked")
	if finale:
		await press(KEY_D,false,62)
	else:
		await route_l01("normal")
	await frames(18)
	check(goal_ids==[shell.current_id] and view.screen=="complete","natural completion")
	if view.screen!="complete":
		await barrier("release","released")
		return
	focus("select" if finale else "next")
	await inspect("failed")
	root.size = SIZES[0]
	view.set_accessibility({"contrast":true,"reduced_motion":true})
	await frames(8)
	check(view.status.visible and not is_instance_valid(view._journey_seal),"high contrast failure without seal")
	await shot("failed_contrast")
	view.set_accessibility(host.options)
	await frames(4)
	await press(KEY_UP)
	focus("retry_save")
	await press(KEY_ENTER,false,15)
	check(shell.dirty and FileAccess.get_sha256(slot)==digest_before,"blocked retry leaves slot intact")
	await barrier("release","released")
	await click(view.buttons.retry_save,36)
	check(not shell.dirty and shell.current_id in shell.store.load_save().completed,"retry persists")
	focus("select" if finale else "next")
	await inspect("saved")
	view.set_accessibility({"contrast":true,"reduced_motion":true})
	await frames(8)
	await shot("contrast")
	if finale:
		await press(KEY_TAB)
		focus("replay")
		await press(KEY_R,false,16)
		check(view.screen=="playing" and not is_instance_valid(view._journey_seal),"replay clears seal")
		await press(KEY_ESCAPE)
		await click(view.buttons.main,8)
		check(view.screen=="main" and not view._footnote.visible and not view._panel.visible
			and view.heading.text=="若叶睦" and not view._subtitle.has_theme_constant_override("line_spacing"),"mouse main")
	else:
		await press(KEY_ENTER,false,14)
		check(view.screen=="playing" and shell.current_id=="mutsumi_l02","keyboard next")
	check(goal_ids.size()==1,"no duplicate goal")

func guard(kind: String) -> void:
	await click(view.buttons.settings)
	if not modal(): return
	var rect: Rect2 = view.buttons.main.get_global_rect().intersection(ui.buttons[kind].get_global_rect())
	check(rect.has_area(),kind+" exercises overlap")
	var at := rect.get_center()
	await motion(at)
	await left(at,true)
	var release := Time.get_ticks_msec()
	await left(at,false)
	await frames(4)
	if not returned("pause"): return
	while Time.get_ticks_msec()-release<116: await process_frame
	var ms := Time.get_ticks_msec()-release
	var count := actions.size()
	await left(at,true)
	await left(at,false)
	await frames(4)
	check(ms<500 and view.screen=="pause" and count==actions.size(),kind+" same point guarded")
	observed[kind] = {"ms":ms,"point":str(at),"page":view.screen}

func barrier(request: String, ack: String) -> void:
	var file := FileAccess.open(out.path_join(request),FileAccess.WRITE)
	file.store_string(ProjectSettings.globalize_path(slot))
	file.close()
	var limit := Time.get_ticks_msec()+10000
	while not FileAccess.file_exists(out.path_join(ack)):
		if Time.get_ticks_msec()>limit:
			quit(2)
			return
		await process_frame

func inspect(phase: String) -> void:
	var pause := phase=="pause"
	var success := phase=="saved"
	for extent in SIZES:
		root.size = extent
		await frames(12)
		section = phase+"_"+str(extent.x)
		check(root.size==extent and view._world_layer==int(finale),section+" viewport and world")
		check(not view._toolbar.is_visible_in_tree() and view._content.is_visible_in_tree(),section+" overlay")
		var title: String = view._subtitle.text
		check(title.begins_with(shell.catalog.find(shell.current_id).title),section+" level")
		var sub: Label = view._subtitle
		check(sub.get_line_count()==(1 if pause else (3 if finale else 2))
			and sub.get_visible_line_count()==sub.get_line_count(),section+" subtitle fits")
		check(view.heading.get_line_count()==1 and not view.heading.get_global_rect().intersects(sub.get_global_rect()),
			section+" title spacing")
		if pause:
			check(view._footnote.visible and view._footnote.get_line_count()==1
				and not view._footnote.get_global_rect().intersects(sub.get_global_rect()),section+" hints spacing")
		if view.status.visible:
			check(view.status.get_visible_line_count()==view.status.get_line_count()
				and view.status.get_global_rect().end.y<=view._sheet_bottom,section+" status fits")
		var rects := {}
		for item in view.focus_order:
			var box: Rect2 = item.get_global_rect()
			rects[name_of(item)] = str(box)
			check(item.is_visible_in_tree() and root.get_visible_rect().encloses(box),section+" visible action")
			check(box.end.y<=view._sheet_bottom and not sub.get_global_rect().intersects(box),section+" action bounds")
			if not pause: check(view._select_scroll.get_global_rect().grow(1).encloses(box),section+" unclipped action")
			if view.status.visible: check(not view.status.get_global_rect().intersects(box),section+" status")
		if not pause:
			check(("进度已保存" in title)==success and ("重试保存" in title)!=success,section+" save copy")
			check(view.buttons.has("retry_save")!=success and view.status.visible!=success,section+" retry and reason")
			check(view.buttons.next.visible!=finale and ("10 / 10" in title)==finale,section+" progress")
			check(is_instance_valid(view._journey_seal)==(finale and success),section+" saved finale only")
			if finale and success:
				var seal = view._journey_seal
				check(seal.get_parent()==view.heading and seal.size==Vector2(48,48) and not seal.is_processing()
					and not seal.get_global_rect().intersects(view._subtitle.get_global_rect()),section+" seal bounds")
		pages.append({"name":section,"title":view.heading.text,"subtitle":title,"status":view.status.text,
			"world":view._world_layer,"buttons":rects,"focus":name_of(root.gui_get_focus_owner()),
			"bottom":view._sheet_bottom})
		await shot(section)
