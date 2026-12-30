extends "res://tests/beta_sprint/mv37_ui07/controls.gd"
## State and geometry are driven by Godot events on an isolated desktop.
const SLOT := "user://beta_sprint/mv74_ui07/preview.json"
const WINDOWS := [Vector2i(900,700),Vector2i(960,720),Vector2i(1280,720),Vector2i(1920,1080)]
var positions: Array[Dictionary] = []
var original := OS.get_environment("MV74_BASE")=="1"

func run() -> void:
	var sandbox := out.get_base_dir().path_join("profile/APPDATA")
	var scene := str(ProjectSettings.get_setting("application/run/main_scene"))
	check(OS.get_environment("MV74_PRIVATE")=="1" and stage in ["preview","restart"]
		and out.begins_with("E:/godot/qa/mv74-ui07-") and OS.get_environment("APPDATA").replace("\\","/")==sandbox
		and OS.get_user_data_dir().replace("\\","/").begins_with(sandbox+"/"),"isolated profile")
	check(OS.get_cmdline_user_args()==PackedStringArray(["--shell-save="+SLOT]) and FileAccess.file_exists(SLOT)==(stage=="restart"),"fresh slot")
	check(scene=="res://game/shell/game_feel_shell.tscn" and DisplayServer.get_name()=="Windows"
		and RenderingServer.get_current_rendering_method()=="forward_plus","official graphical scene")
	if not failures.is_empty():
		quit(2)
		return
	change_scene_to_file(scene)
	await scene_changed
	shell = current_scene
	view = shell.view
	host = shell.game_feel
	ui = host.ui
	await frames(10)
	check(shell.store.path==SLOT and not shell.store.read_only,"primary slot")
	ui.settings_apply.connect(func(_draft): applied+=1)
	ui.settings_cancel.connect(func(): cancelled+=1)
	var boot := digest_slot()
	if stage=="preview":
		for size in WINDOWS:
			root.size = size
			await frames(6)
			for world in [0,1]:
				section = str(size.x)+("_inner" if world else "_surface")
				await click(view.world_buttons[world],12)
				check(root.size==size and view._world_layer==world,section+" size and palette")
				await inspect(world)
		check(not FileAccess.file_exists(SLOT),"all cancelled previews leave the slot empty")
		await pause_and_apply()
	else:
		await restore()
	var report := {"stage":stage,"checks":checks,"failures":failures,"finished":true,"pid":OS.get_process_id(),
		"shots":shots,"trace":trace,"positions":positions,"save":ProjectSettings.globalize_path(SLOT),
		"boot_sha":boot,"end_sha":digest_slot(),"progress":shell.progress,"apply":applied,"cancel":cancelled,
		"gpu":RenderingServer.get_video_adapter_name()}
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	shell.call_deferred("request_quit")

func digest_slot() -> String:
	return FileAccess.get_sha256(SLOT) if FileAccess.file_exists(SLOT) else ""

func capture(id: String) -> void:
	await frames(10)
	var boxes := {}
	if shell.settings_open:
		for item in ui.focus_order:
			boxes[name_of(item)] = str(item.get_global_rect())
			if item is CheckButton:
				var font: Font = item.get_theme_font("font")
				var caption := font.get_string_size(item.text,HORIZONTAL_ALIGNMENT_LEFT,-1,item.get_theme_font_size("font_size"))
				var width: float = item.get_theme_icon("checked").get_width()
				check(item.size.x>=caption.x+width+28 and item.size.y>=44,section+" switch fits "+item.text)
		check(ui.focus_order.map(name_of)==FIELDS,section+" focus order")
		check(root.get_visible_rect().encloses(ui.settings_panel.get_global_rect()),section+" drawer inside window")
		if not original: check_status()
	positions.append({"name":section+"_"+id,"fields":boxes,"focus":name_of(root.gui_get_focus_owner()),
		"scroll":ui.settings_scroll.scroll_vertical,"panel":str(ui.settings_panel.get_global_rect()),
		"mute":ui.buttons.muted.button_pressed,"gain":ui.sliders.master.value,"contrast":host.options.contrast,
		"reduced":host.options.reduced_motion})
	await shot(section+"_"+id)

func check_status() -> void:
	var badge: Label = ui._sound_status
	var muted: bool = ui.buttons.muted.button_pressed
	var zero: bool = ui.sliders.master.value==0
	check(badge.is_visible_in_tree()==(muted or zero),section+" persistent mute cue")
	if not badge.visible: return
	check(badge.text==("已静音" if muted else "总音量 0%"),section+" correct silent state")
	var font := badge.get_theme_font("font")
	var size := font.get_string_size(badge.text,HORIZONTAL_ALIGNMENT_LEFT,-1,badge.get_theme_font_size("font_size"))
	check(badge.size.x>=size.x and badge.size.y>=size.y and badge.get_line_count()==1,section+" sound text fits")
	var bounds := badge.get_rect().grow_individual(27,0,8,0)
	check(bounds.position.x>=70 and bounds.end.x<=ui._heading.size.x-32,section+" clear heading ornaments")
	check(badge.mouse_filter==Control.MOUSE_FILTER_IGNORE and badge.focus_mode==Control.FOCUS_NONE,section+" passive")

func mute_state(expected: bool) -> void:
	check(ui.buttons.muted.button_pressed==expected and shell.preview_settings.muted==expected,section+" mute preview")
	check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Master"))==(expected or ui.sliders.master.value==0),
		section+" master bus mute")
	for id in ["master","music","sfx"]:
		check(ui._slider_rows[id].amount.text=="%d%%"%roundi(ui.sliders[id].value),section+" readout "+id)

func inspect(world: int) -> void:
	var small := root.size.x==900
	if small: await capture("main")
	await click(view.buttons.settings,6)
	if not modal(): return
	await motion(Vector2(root.size.x-40,80))
	check(ui._presentation_world==world,section+" actual palette")
	mute_state(false)
	await capture("top")
	for i in 4: await press(KEY_TAB)
	focus("muted")
	if small: await capture("off")
	var hit: Rect2 = ui.buttons.muted.get_global_rect()
	var point := Vector2(hit.end.x-22,hit.get_center().y)
	await motion(point)
	if small:
		await capture("hover")
		await left(point,true)
		await capture("pressed")
		await motion(Vector2(600,120),true)
		await left(Vector2(600,120),false)
		await frames()
		mute_state(false)
	await click_at(point)
	mute_state(true)
	await capture("on")
	if small:
		await left(point,true)
		await capture("on_held")
		await left(point,false)
		await frames()
		mute_state(false)
		await press(KEY_SPACE)
		mute_state(true)
	await press(KEY_TAB)
	focus("fullscreen")
	await motion(Vector2(root.size.x-40,80))
	if small: await capture("blur")
	await press(KEY_TAB)
	await press(KEY_SPACE)
	focus("reduced_motion")
	check(host.options.reduced_motion,section+" reduced motion")
	for i in 3: await press(KEY_TAB)
	focus("apply")
	await capture("footer")
	if small:
		var target: Rect2 = ui.buttons.apply.get_global_rect()
		await motion(target.get_center())
		await capture("apply_hover")
		await left(target.get_center(),true)
		await capture("apply_down")
		check(ui.buttons.apply._press_amount==0 and ui.buttons.apply.get_global_rect()==target,section+" stationary button")
		await motion(Vector2(600,120),true)
		await left(Vector2(600,120),false)
		await frames()
		check(applied==0 and shell.settings_open,section+" drag off does not save")
		if not shell.settings_open: return
	for i in 9: await press(KEY_TAB,true)
	focus("master")
	await press(KEY_LEFT)
	mute_state(true)
	await capture("muted_gain")
	await press(KEY_ESCAPE)
	if not returned("main"): return
	check(not host.options.reduced_motion and not AudioServer.is_bus_mute(0),section+" cancel restores preview")

func pause_and_apply() -> void:
	section = "pause"
	root.size = Vector2i(960,720)
	await frames(8)
	await click(view.buttons.new,30)
	await press(KEY_ESCAPE,false,10)
	focus("resume")
	await capture("menu")
	await click(view.buttons.settings,6)
	if not modal(): return
	await motion(Vector2(800,80))
	await capture("drawer")
	await press(KEY_HOME)
	check(ui.sliders.master.value==0,section+" zero master")
	mute_state(false)
	await capture("zero")
	for i in 4: await press(KEY_TAB)
	await press(KEY_SPACE)
	mute_state(true)
	await capture("both")
	await press(KEY_SPACE)
	mute_state(false)
	await capture("zero_again")
	for i in 4: await press(KEY_TAB,true)
	await press(KEY_END)
	await press(KEY_ESCAPE)
	if not returned("pause"): return
	await press(KEY_ESCAPE,false,12)
	await press(KEY_SPACE,false,48)
	check(shell.adapter.level.get_presentation_world()==1,"inner world in level")
	await press(KEY_ESCAPE,false,10)
	focus("resume")
	await capture("inner_menu")
	await click(view.buttons.settings,6)
	if not modal(): return
	check(ui._presentation_world==1,"pause settings use level world")
	await motion(Vector2(800,80))
	await capture("inner_drawer")
	await press(KEY_LEFT)
	for i in 4: await press(KEY_TAB)
	focus("muted")
	await press(KEY_SPACE)
	mute_state(true)
	for i in 2: await press(KEY_TAB)
	await press(KEY_SPACE)
	await press(KEY_TAB)
	await press(KEY_SPACE)
	check(host.options.reduced_motion and host.options.contrast,"accessibility preview")
	await capture("contrast")
	await click(ui.buttons.apply,8)
	if not returned("pause"): return
	check(applied==1 and shell.progress.settings.muted and not digest_slot().is_empty(),"saved mute from pause")
	var saved := digest_slot()
	await press(KEY_ENTER,false,6)
	if not modal(): return
	mute_state(true)
	await capture("reopened")
	await press(KEY_ESCAPE)
	returned("pause")
	check(saved==digest_slot() and applied==1,"reopen keeps saved draft and mute")

func restore() -> void:
	section = "cold"
	root.size = Vector2i(900,700)
	await frames(8)
	check(shell.progress.settings.muted and host.options.contrast and host.options.reduced_motion,"cold state")
	var saved := digest_slot()
	await click(view.buttons.settings,8)
	if not modal(): return
	mute_state(true)
	check(ui.sliders.master.value==99,"cold master gain")
	await capture("restored")
	for i in 4: await press(KEY_TAB)
	await press(KEY_SPACE)
	mute_state(false)
	await capture("unmuted")
	for i in 4: await press(KEY_TAB,true)
	await capture("restored_gain")
	await press(KEY_TAB,true)
	focus("cancel")
	var target: Vector2 = ui.buttons.cancel.get_global_rect().get_center()
	await motion(target)
	await capture("cancel_hover")
	await left(target,true)
	await capture("cancel_down")
	await left(target,false)
	await frames(8)
	returned("main")
	check(digest_slot()==saved and AudioServer.is_bus_mute(0),"cancel restores persisted mute")
