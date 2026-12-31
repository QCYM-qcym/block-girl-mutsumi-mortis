extends "res://tests/beta_sprint/mv37_ui07/controls.gd"
const Palette = preload("res://game/shell/visual_02/palette.gd")
const Catalog = preload("res://game/shell/level_catalog.gd")
const Store = preload("res://game/shell/save_store.gd")
var rows := []
var reduced := false
var hud
var slot := "user://mv71_inter001/"+stage+".json"

func run() -> void:
	if not out.begins_with("E:/godot/qa/mv71-inter001-") or stage not in ["standard","reduced"] or not OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/") or OS.get_cmdline_user_args()!=PackedStringArray(["--shell-save="+slot]) or FileAccess.file_exists(slot):
		quit(2)
		return
	var catalog := Catalog.new()
	var store := Store.new(slot,catalog.first_id())
	var fixture := store.defaults()
	fixture.unlocked = catalog.entries.map(func(entry): return entry.id)
	reduced = stage=="reduced"

	if not store.save(fixture):
		quit(2)
		return
	change_scene_to_file("res://game/shell/game_feel_shell.tscn")
	await scene_changed
	shell = current_scene
	view = shell.view
	host = shell.game_feel
	ui = host.ui
	root.size = Vector2i(900,700) if reduced else Vector2i(960,720)
	await frames(12)
	if reduced:
		await click(view.buttons.settings,10)
		ui.buttons.reduced_motion.button_pressed = true
		await click(ui.buttons.apply,16)
		check(shell.store.load_save().settings.game_feel.reduced_motion,"saved reduced")
	check(shell.store.path==slot and view._reduced_motion==reduced,"isolated mode")
	for index in [0,5]:
		section = "L01" if index==0 else "S01"
		await click(view.buttons.select,10)
		var item = view.buttons["level:"+catalog.entries[index].id]
		item.grab_focus()
		await frames(10)
		await press(KEY_ENTER,false,24)
		game = shell.adapter.level
		hud = game.approved_hud if index==0 else game.hud
		check(view.screen=="playing" and game.get_presentation_world()==0,section+" playing")
		await motion(Vector2(450,400))
		await frames(6)
		await shot(section+"_surface")
		await pause_cycle(false)
		for code in ([KEY_W,KEY_W,KEY_W] if index==0 else [KEY_D]):
			await press(code,false,45)
		await crossing(0)
		await pause_cycle(true)
		await crossing(1)
		await press(KEY_ESCAPE,false,10)
		await click(view.buttons.main,16)
		focus("new")
		game = null
		hud = null
	await click(view.world_buttons[1],12)
	var prior := FileAccess.get_sha256(slot)
	await click(host.lab_entry,18)
	check(host.lab_active and view.screen=="playing","lab")
	var layer: int = shell.adapter.level.runtime.get_state().player.location.layer
	check(view._world_layer==layer and view.pause_button.presentation_colors.accent==Palette.colors(layer).accent,"lab palette")
	await shot("lab")
	await click(view.pause_button,10)
	focus("resume")
	await shot("lab_pause")
	await click(view.buttons.main,14)
	check(not host.lab_active and not view.pause_button.visible and host.lab_entry.visible,"leave lab")
	focus("new")
	await shot("menu_return")
	await click(view.buttons.continue,20)
	check(shell.current_id==catalog.entries[5].id and view.pause_button.visible,"restore S01")
	check(view.pause_button.presentation_colors.accent==Palette.colors(shell.adapter.level.get_presentation_world()).accent,"restored palette")
	await shot("restored")
	check(FileAccess.get_sha256(slot)==prior,"no lab save change")
	var hashes := {}
	for frame in shots: hashes[frame.name.get_basename()]=frame.sha256
	var report := {"checks":checks,"failures":failures,"frames":hashes,"rows":rows,"trace":trace}
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	shell.call_deferred("request_quit")

func pause_cycle(mouse: bool):
	var chip = view.pause_button
	var before := FileAccess.get_sha256(slot)
	var world: int = game.get_presentation_world()
	check(chip.is_visible_in_tree() and chip.reduced_motion==reduced,section+" chip")
	check(chip.get_global_rect()==Rect2(root.size.x-164,20,144,44),section+" bounds")
	if mouse:
		await motion(chip.get_global_rect().get_center())
		await frames(10)
		check(chip.is_hovered(),section+" hover")
		await shot(section+"_hover")
		await click(chip,12)
	else:
		await press(KEY_ESCAPE,false,12)
	check(view.screen=="pause" and not chip.is_visible_in_tree() and view._world_layer==world,section+" pause")
	focus("resume")
	await press(KEY_DOWN)
	focus("reset")
	await press(KEY_UP)
	focus("resume")
	await shot(section+"_pause_"+str(world))
	if mouse: await press(KEY_ENTER,false,14)
	else: await click(view.buttons.resume,14)
	focus("none")
	check(view.screen=="playing" and chip.visible and game.get_presentation_world()==world,section+" resume")
	check(FileAccess.get_sha256(slot)==before,section+" no pause write")
	await motion(Vector2(450,400))
	await frames(10)

func crossing(source: int):
	var tag := section+"_"+str(source)
	var commit := -1
	for tick in 46:
		if tick in [1,2]:
			var event := InputEventKey.new()
			event.keycode = KEY_SPACE
			event.physical_keycode = KEY_SPACE
			event.pressed = tick==1
			Input.parse_input_event(event)
		await RenderingServer.frame_post_draw
		var world: int = game.get_presentation_world()
		if commit<0 and world!=source: commit=tick
		var chip = view.pause_button
		var image := root.get_texture().get_image()
		var pixel := image.get_pixel(root.size.x-89,28)
		var ink: Color = chip.presentation_colors.accent
		rows.append({"case":tag,"tick":tick,"draw":Engine.get_frames_drawn(),"world":world,"hud":hud.world_layer,"text":hud.world_label.text,"view":view._world_layer,"accent":ink.to_html(false),"pixel":pixel.to_html(false)})
		check(chip.visible and not chip.has_focus(),tag+" no stolen focus")
		if tick==0 or tick==commit or (commit>=0 and tick==commit+1) or tick==45:
			var path := out.path_join(tag+"_"+str(tick)+".png")
			check(image.save_png(path)==OK,tag+" capture")
			shots.append({"name":path.get_file(),"sha256":FileAccess.get_sha256(path)})
	check(commit>0 and game.get_presentation_world()==1-source,tag+" transition")
	print(tag," commit ",commit)
