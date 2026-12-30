extends "res://tests/beta_sprint/mv66_ui07/probe.gd"
## Drive the formal Shell through native Godot GUI events on a disposable profile.
const ORDER := ["resume","reset","settings","select","main"]
var baseline := OS.get_environment("MV69_SOURCE")=="base"

func run() -> void:
	slot = "user://mv69_ui07/"+stage+".json"
	var profile := out.get_base_dir()+"/profile/APPDATA/"
	if not out.begins_with("E:/godot/qa/mv69-ui07-") or stage not in ["first","final"] \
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
	if finale:
		await click(view.world_buttons[1],18)
	await frames(16)
	await shot("main")
	await click(view.buttons.select,16)
	check(view.screen=="select","opened level list")
	await shot("catalog")
	await press(KEY_ESCAPE,false,12)
	await click(view.buttons.continue if finale else view.buttons.new,24)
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
	else:
		await move(Vector2i.UP)
	var before := FileAccess.get_sha256(slot)
	for extent in SIZES:
		root.size = extent
		await frames(15)
		section = "pause_"+str(extent.x)
		if extent==SIZES[0]: await shot("hud")
		if finale: await click(view.pause_button,12)
		else: await press(KEY_ESCAPE,false,12)
		await sample_pause(false)
		await press(KEY_TAB,true)
		focus("main")
		await press(KEY_UP)
		focus("select")
		await motion(view.buttons.settings.get_global_rect().get_center())
		await frames(11)
		focus("select")
		check(view.buttons.settings.is_hovered(),section+" independent pointer")
		await shot("mixed_"+str(extent.x))
		await press(KEY_DOWN)
		focus("main")
		var amount: float = view.buttons.main._focus_amount
		check(amount>0.0 and amount<1.0 and is_zero_approx(view.buttons.settings._focus_amount),
			section+" keyboard focus animates independently of hover")
		if extent==SIZES[0]: await shot("transition")
		await press(KEY_DOWN)
		focus("resume")
		await press(KEY_ENTER,false,14)
		check(view.screen=="playing" and not view._world_label.is_visible_in_tree() and game.can_process(),
			section+" keyboard resume")
		focus("none")
	check(FileAccess.get_sha256(slot)==before,"all navigation without write")
	root.size = SIZES[0]
	await frames(12)
	await press(KEY_ESCAPE,false,10)
	await drag_off(false)
	await guard("apply")
	root.size = SIZES[1]
	await frames(8)
	await guard("cancel")
	await accessibility()
	if view.screen!="playing": return
	if finale:
		await press(KEY_F,false,62)
		await press(KEY_D,false,62)
	else:
		check(game.mover.cell==game.content.spawn+Vector2i.UP,"preserved move")
		await press(KEY_ESCAPE)
		await press(KEY_DOWN)
		focus("reset")
		await press(KEY_ENTER,false,18)
		check(game.mover.cell==game.content.spawn,"reset")
		await route_l01("normal")
	await frames(36)
	check(goal_ids==[shell.current_id] and view.screen=="complete" and not shell.dirty,"natural completion")
	check(not view._world_label.visible and not view._footnote.visible,"pause controls gone")
	await shot("result")
	if view.screen!="complete": return
	await press(KEY_R,false,24)
	await press(KEY_ESCAPE,false,10)
	if finale:
		check(view._world_layer==0,"replay returns to surface")
		await check_header()
		await shot("after_replay")
	await click(view.buttons.select,16)
	check(view.screen=="select" and not view._world_label.visible,"pause to catalog")
	await press(KEY_ESCAPE,false,12)
	check(view.screen=="main" and not view._footnote.visible,"no hints leaking onto main")
	if not finale:
		await click(host.lab_entry,16)
		await lab_pause(true)

func check_header() -> void:
	await RenderingServer.frame_post_draw
	var world: Label = view._world_label
	if baseline:
		check(not world.is_visible_in_tree(),section+" original header")
		return
	var inner: bool = view._world_layer==1
	check(world.is_visible_in_tree() and world.text==("里世界" if inner else "表世界")
		and view._pause_icons.has("moon" if inner else "sun"),section+" actual world marker")
	check(world.get_visible_line_count()==1 and world.mouse_filter==Control.MOUSE_FILTER_IGNORE
		and not world.get_global_rect().intersects(view.heading.get_global_rect()),section+" world label fits")

func sample_pause(reduced: bool) -> void:
	focus("resume")
	await check_header()
	check(view.screen=="pause" and not game.can_process() and view._world_layer==int(finale),section+" suspended")
	check(view._footnote.visible!=reduced and view._contrast==reduced,section+" hint and contrast")
	check(view.heading.get_line_count()==1 and view._subtitle.get_line_count()==1,section+" header fits")
	if not reduced: check(view._footnote.get_line_count()==1,section+" hint fits")
	check(view.focus_order.size()==ORDER.size() and not view._toolbar.is_visible_in_tree(),section+" actions only")
	var rects := {}
	for i in ORDER.size():
		var item = view.focus_order[i]
		var box: Rect2 = item.get_global_rect()
		if reduced:
			check(not item._focus_tween or not item._focus_tween.is_valid(),section+" no focus tween")
		check(item==view.buttons[ORDER[i]] and item.is_visible_in_tree(),section+" action order")
		check(item.glyph!=null and item.reduced_motion==reduced,section+" icon and motion")
		check(root.get_visible_rect().encloses(box) and box.end.y<=view._sheet_bottom,section+" button fits")
		var label: Label = item._title
		var font := label.get_theme_font("font")
		var width := font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x
		check(width<=label.size.x and label.get_visible_line_count()==1,section+" text fits")
		rects[ORDER[i]] = [str(box),item.text,item.tooltip_text]
	pages.append({"name":section,"buttons":rects,"world":view._world_layer,"bottom":view._sheet_bottom})
	await shot(section)

func drag_off(reduced: bool) -> void:
	var count := actions.size()
	var at: Vector2 = view.buttons.settings.get_global_rect().get_center()
	await motion(at)
	await left(at,true)
	await frames(8)
	check(is_equal_approx(view.buttons.settings._press_amount,0.0 if reduced else 2.0),"press displacement")
	if reduced:
		var tween: Tween = view.buttons.settings._press_tween
		check(not tween or not tween.is_valid(),"no press tween")
	await shot("held_reduced" if reduced else "held")
	var outside := Vector2(750,420)
	await motion(outside,true)
	await left(outside,false)
	await frames(10)
	check(actions.size()==count and not shell.settings_open and view.screen=="pause","drag cancellation")
	check(is_zero_approx(view.buttons.settings._press_amount),"release clears displacement")
	focus("settings")
	if reduced: await shot("released_reduced")

func accessibility() -> void:
	await press(KEY_ENTER)
	if not modal(): return
	check(not view._world_label.is_visible_in_tree(),"world label hidden under settings")
	await shot("settings")
	for id in FIELDS.slice(1,9):
		await press(KEY_TAB)
		focus(id)
		if id in ["reduced_motion","contrast","input_hints"]: await press(KEY_SPACE)
	await press(KEY_TAB)
	focus("apply")
	await press(KEY_ENTER,false,10)
	if not returned("pause"): return
	await press(KEY_ESCAPE,false,8)
	for extent in [SIZES[1],SIZES[0]]:
		root.size = extent
		await frames(10)
		section = "reduced_"+str(extent.x)
		await click(view.pause_button,4)
		await sample_pause(true)
		await press(KEY_DOWN,false,0)
		focus("reset")
		check(view.buttons.reset._focus_amount==1.0 and view.buttons.resume._focus_amount==0.0,section+" immediate")
		await shot("snap_"+str(extent.x))
		await press(KEY_UP)
		if extent==SIZES[0]: await drag_off(true)
		await click(view.buttons.resume,10)
		check(view.screen=="playing" and game.can_process(),section+" mouse resume")
	await press(KEY_ESCAPE)
	await click(view.buttons.settings)
	if not modal(): return
	for id in FIELDS.slice(1,9):
		await press(KEY_TAB)
		if id in ["reduced_motion","contrast","input_hints"]: await press(KEY_SPACE)
	await click(ui.buttons.apply,10)
	if not returned("pause"): return
	check(not view._reduced_motion and not view._contrast and view._footnote.visible,"restored settings")
	await shot("returned")
	await press(KEY_ESCAPE,false,10)
