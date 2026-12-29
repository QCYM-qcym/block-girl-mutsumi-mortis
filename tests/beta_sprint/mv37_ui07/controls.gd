extends "res://tests/playtest/test_batch_01_runtime.gd"
## Only GUI events drive the Shell. The real store owns every progress change.
const SAVE := "user://beta_sprint/mv37_ui07/controls.json"
const L01 := "mutsumi_l01"
const FIRST := "level:"+L01
const FIELDS := ["master","music","sfx","hint_strength","muted","fullscreen","reduced_motion","contrast","input_hints","apply","cancel"]
var shell
var view
var host
var ui
var out := OS.get_environment("MV37_OUT")
var stage := OS.get_environment("MV37_STAGE")
var trace: Array[Dictionary] = []
var shots: Array[Dictionary] = []
var actions: Array[String] = []
var goal_ids: Array[String] = []
var section := "boot"
var applied := 0
var cancelled := 0
var observed := {}

func run() -> void:
	var sandbox := OS.get_environment("APPDATA").replace("\\","/")
	var scene := str(ProjectSettings.get_setting("application/run/main_scene"))
	var shared := stage in ["menu","replay","new_960_earned"]
	var expected_root := out.get_base_dir() if shared else out
	check((shared or stage.get_slice("_",0) in ["new","apply","cancel"])
		and sandbox==expected_root.path_join("profile/APPDATA"),"private stage")
	check(sandbox.begins_with("E:/godot/qa/mv37-ui07-") and sandbox.ends_with("/profile/APPDATA")
		and OS.get_user_data_dir().replace("\\","/").begins_with(sandbox+"/"),"private profile")
	check(OS.get_cmdline_user_args() == PackedStringArray(["--shell-save="+SAVE]),"dedicated test slot")
	check(DisplayServer.get_name()=="Windows" and RenderingServer.get_current_rendering_method()=="forward_plus","Windows Forward+")
	check(scene=="res://game/shell/game_feel_shell.tscn","formal startup scene")
	check(FileAccess.file_exists(SAVE)==(stage=="replay" or stage.ends_with("earned")),"only test data from first process")
	if not failures.is_empty():
		quit(2)
		return
	var boot := digest()
	change_scene_to_file(scene)
	await scene_changed
	shell = current_scene
	view = shell.view
	host = shell.game_feel
	ui = host.ui
	var loaded: Dictionary = shell.progress.duplicate(true)
	check(shell.save_path==SAVE and shell.store.path==SAVE and shell.store.last_error.is_empty() and not shell.store.read_only,"clean primary load")
	view.action_requested.connect(func(action,id): actions.append(action+":"+id))
	ui.settings_apply.connect(func(_values): applied += 1)
	ui.settings_cancel.connect(func(): cancelled += 1)
	shell.adapter.completed.connect(func():
		check(shell.adapter.kind=="p01" and shell.adapter.level.graph.complete,"earned Goal")
		goal_ids.append(shell.current_id))
	await frames(5)
	focus("new")
	var finished := false
	match stage:
		"menu": finished = await menu()
		"replay": finished = await replay()
		_: finished = await double_click_probe()
	var info := {"checks":checks,"failures":failures,"finished":finished,"stage":stage,"pid":OS.get_process_id(),
		"shots":shots,"trace":trace,"actions":actions,"apply":applied,"cancel":cancelled,"goals":goal_ids,
		"save":ProjectSettings.globalize_path(SAVE),"boot_sha":boot,"end_sha":digest(),"loaded":loaded,
		"progress":shell.progress,"engine":Engine.get_version_info(),"observed":observed,"gpu":RenderingServer.get_video_adapter_name()}
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(info,"\t"))
	print("MV37 ",stage," checks=",checks," failures=",failures," finished=",finished)
	game = null
	# Only shutdown uses a Shell lifecycle request.
	shell.call_deferred("request_quit")

func digest() -> String:
	return FileAccess.get_sha256(SAVE) if FileAccess.file_exists(SAVE) else ""

func frames(n := 3) -> void:
	for i in n: await process_frame

func name_of(control: Control) -> String:
	if not is_instance_valid(control): return "none"
	if control==host.lab_entry: return "lab"
	if control==view.pause_button: return "pause"
	for group in [ui.sliders,ui.buttons,host.extra_controls,view.buttons]:
		var id = group.find_key(control)
		if id != null: return id
	if control.get_parent()==view._toolbar: return control.text
	return str(control.get_path())

func mark(label: String) -> void:
	var item := root.gui_get_focus_owner()
	trace.append({"step":section,"event":label,"frame":Engine.get_process_frames(),"ms":Time.get_ticks_msec(),
		"screen":view.screen,"overlay":shell.settings_open,"lab":host.lab_active,"focus":name_of(item),
		"rect":str(item.get_global_rect()) if item else "","hover":name_of(root.gui_get_hovered_control()),
		"window":str(root.size),"scroll":ui.settings_scroll.scroll_vertical if shell.settings_open else view._select_scroll.scroll_vertical,
		"apply":applied,"cancel":cancelled,"master":ui.sliders.master.value,"master_db":AudioServer.get_bus_volume_db(0),
		"recent":shell.progress.recent,"actions":actions.size()})

func focus(wanted: String) -> void:
	mark("expect "+wanted)
	var control := root.gui_get_focus_owner()
	var label := section+" expected "+wanted+", got "+name_of(control)
	check(name_of(control)==wanted,label)
	if control == null: return
	var clip := root.get_visible_rect()
	if ui.settings_scroll.is_ancestor_of(control):
		clip = ui.settings_scroll.get_global_rect()
	elif view._select_scroll.is_ancestor_of(control):
		clip = view._select_scroll.get_global_rect()
	check(control.is_visible_in_tree() and clip.grow(1).encloses(control.get_global_rect())
		and not (control is BaseButton and control.disabled),label+" usable within "+str(clip))
	if shell.settings_open: check(control in ui.focus_order,label+" stays in modal")

func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var name := label+".png"
	var path := out.path_join(name)
	check(image.get_size()==root.size and image.save_png(path)==OK,"native viewport "+label)
	mark(name)
	shots.append({"name":name,"size":str(image.get_size()),"sha256":FileAccess.get_sha256(path),"trace":trace.size()-1})

func press(code: int, shift := false, wait := 2) -> void:
	mark(("Shift+" if shift else "")+OS.get_keycode_string(code))
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.shift_pressed = shift
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
	await frames(wait)
	mark("released")

func motion(at: Vector2, held := false) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.relative = at-root.get_mouse_position()
	if held: event.button_mask = MOUSE_BUTTON_MASK_LEFT
	Input.parse_input_event(event)
	await process_frame
	mark("motion "+str(at))

func left(at: Vector2, down: bool, twice := false) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.double_click = twice
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	Input.parse_input_event(event)
	await process_frame
	mark(("double " if twice else "down " if down else "up ")+str(at))

func click_at(at: Vector2, wait := 2) -> void:
	await motion(at)
	await left(at,true)
	await left(at,false)
	await frames(wait)

func click(control: Control, wait := 2) -> void:
	var point := control.get_global_rect().get_center()
	check(control.is_visible_in_tree() and root.get_visible_rect().has_point(point),section+" click "+name_of(control))
	await click_at(point,wait)

func modal() -> bool:
	check(shell.settings_open and ui.settings_open and ui.settings_panel.is_visible_in_tree(),section+" settings visible")
	if not shell.settings_open: return false
	check(not view._toolbar.is_visible_in_tree() and not host.lab_entry.is_visible_in_tree()
		and not view._content.is_visible_in_tree(),section+" lower page hidden")
	focus("master")
	return true

func returned(page: String) -> bool:
	check(view.screen==page and not shell.settings_open and not ui.settings_open and not ui.settings_panel.is_visible_in_tree(),
		section+" settings dismissed to "+page)
	if view.screen!=page or shell.settings_open: return false
	focus("settings")
	check(host.lab_entry.is_visible_in_tree()==(page=="main") and view._toolbar.is_visible_in_tree()==(page in ["main","select"]),
		section+" restores proper shortcuts")
	return true

func menu() -> bool:
	check(view.buttons.continue.disabled and shell.progress.completed.is_empty(),"fresh profile")
	for size in [Vector2i(900,700),Vector2i(960,720),Vector2i(1280,720),Vector2i(1920,1080)]:
		root.size = size
		await frames(5)
		var tag := str(size.x)
		section = tag+" mixed"
		check(root.size==size and view.screen=="main","actual menu "+tag)
		var before := digest()
		var saved: Dictionary = shell.progress.duplicate(true)
		var world: int = 1-view._world_layer
		await click(view.world_buttons[world])
		check(view._world_layer==world and view.world_buttons[world].has_focus(),section+" mouse picks world")
		await press(KEY_TAB,true)
		if world==1: await press(KEY_TAB,true)
		focus("quit")
		await press(KEY_UP)
		focus("settings")
		var lab_point: Vector2 = host.lab_entry.get_global_rect().get_center()
		await motion(lab_point)
		focus("settings")
		check(host.lab_entry.is_hovered(),section+" mouse over lab")
		await press(KEY_ENTER)
		if not modal(): return false
		var count := actions.size()
		await click_at(lab_point)
		check(shell.settings_open and not host.lab_active and actions.size()==count,section+" covered lab cannot activate")
		await press(KEY_TAB)
		focus("music")
		await press(KEY_LEFT)
		check(ui.sliders.music.value<100 and shell.progress==saved,section+" keyboard preview only")
		var slider: Rect2 = ui.sliders.master.get_global_rect()
		var start := slider.get_center()
		var end := start-Vector2(slider.size.x*0.21,0)
		await motion(start)
		await left(start,true)
		var intermediate: float = ui.sliders.master.value
		await motion(end,true)
		await left(end,false)
		focus("master")
		var value: float = ui.sliders.master.value
		check(value>0 and value<intermediate and intermediate<100,section+" pointer drag adjusts gain")
		await press(KEY_RIGHT)
		check(ui.sliders.master.value==value+1 and is_equal_approx(AudioServer.get_bus_volume_db(0),linear_to_db((value+1)/100)),
			section+" keyboard adjusts dragged value on real bus")
		for i in range(1,FIELDS.size()):
			await press(KEY_TAB)
			focus(FIELDS[i])
			if FIELDS[i]=="muted":
				await press(KEY_SPACE)
				check(AudioServer.is_bus_mute(0),section+" live mute")
			if FIELDS[i]=="contrast":
				await click(host.extra_controls.contrast)
				check(host.options.contrast,section+" contrast preview")
		await shot(tag+"_cancel")
		await press(KEY_TAB)
		focus("master")
		await press(KEY_TAB,true)
		focus("cancel")
		var was := cancelled
		await press(KEY_ESCAPE)
		if not returned("main"): return false
		check(cancelled==was+1 and digest()==before and shell.progress==saved and not host.options.contrast
			and not AudioServer.is_bus_mute(0) and is_equal_approx(AudioServer.get_bus_volume_db(0),linear_to_db(saved.settings.master)),
			section+" Esc rolls back previews without writing")
		await shot(tag+"_escape")
		section = tag+" held mouse"
		await press(KEY_ENTER)
		if not modal(): return false
		var held_point: Vector2 = ui.buttons.apply.get_global_rect().get_center()
		var already_applied := applied
		await press(KEY_LEFT)
		await motion(held_point)
		await left(held_point,true)
		await press(KEY_ESCAPE)
		await left(held_point,false)
		await frames()
		if not returned("main"): return false
		check(applied==already_applied and not shell._quit_requested and digest()==before
			and shell.progress==saved,section+" Esc consumes pending Apply without click-through")
		section = tag+" rapid"
		await click(view.buttons.settings)
		if not modal(): return false
		await press(KEY_LEFT)
		var draft: float = ui.sliders.master.value/100.0
		var prior := applied
		# Send a new Enter on the first frame after releasing Apply.
		await click(ui.buttons.apply,0)
		mark("first frame after apply")
		await press(KEY_ENTER)
		check(applied==prior+1 and shell.settings_open,section+" one apply and immediate keyboard reopen")
		if not shell.settings_open and view.screen=="main": await click(view.buttons.settings)
		if not modal(): return false
		check(draft<saved.settings.master and is_equal_approx(shell.progress.settings.master,draft)
			and is_equal_approx(ui.sliders.master.value,draft*100) and is_equal_approx(shell.store.load_save().settings.master,draft),
			section+" reopened value matches saved value")
		await press(KEY_TAB,true)
		await press(KEY_TAB,true)
		focus("apply")
		await press(KEY_ENTER,false,0)
		await press(KEY_UP)
		check(applied==prior+2 and not shell.settings_open and view.screen=="main",section+" keyboard apply once")
		focus("select")
		await shot(tag+"_quick_up")
		if view.screen!="main": return false
		await click(view.buttons.settings)
		if not modal(): return false
		await press(KEY_LEFT)
		await click(ui.buttons.cancel)
		if not returned("main"): return false
		check(is_equal_approx(shell.progress.settings.master,draft) and view._world_layer==world,section+" mouse cancel")
	section = "lab"
	root.size = Vector2i(960,720)
	await frames()
	var prior_save := digest()
	await press(KEY_DOWN)
	focus("quit")
	for text in ["表","里","转","倾"]:
		await press(KEY_TAB)
		focus(text)
		var caption: String = view._preview_caption_line.text
		var world_name := "表世界" if view._world_layer == 0 else "里世界"
		if text in ["表","里"]:
			var target: String = text+"世界"
			check(caption==(target if target==world_name else "切换到"+target),"focus describes world "+text)
		else:
			var motion := "轻转身" if text=="转" else "侧倾回正"
			check(caption==("已减少动态效果" if view._reduced_motion else motion),"focus describes motion "+text)
	await press(KEY_RIGHT)
	focus("lab")
	check(view._preview_caption_line.text==("表世界" if view._world_layer==0 else "里世界"),"restore current world")
	await motion(view._toolbar.get_child(3).get_global_rect().get_center())
	await frames()
	check(view._preview_caption_line.text==("已减少动态效果" if view._reduced_motion else "侧倾回正"),"pointer describes lean")
	await motion(view.buttons.new.get_global_rect().get_center())
	await frames()
	check(view._preview_caption_line.text==("表世界" if view._world_layer==0 else "里世界"),"pointer leaves preview")
	await shot("lab_focus")
	await press(KEY_ENTER)
	if not await lab_pause(true): return false
	await click(host.lab_entry)
	if not await lab_pause(false): return false
	check(digest()==prior_save and not shell.progress.has_progress and goal_ids.is_empty(),"lab never changes campaign")
	return true

func lab_pause(keyboard: bool) -> bool:
	section = "lab_key" if keyboard else "lab_mouse"
	check(host.lab_active and view.screen=="playing" and shell.adapter.level.runtime.is_loaded(),section+" lab entered")
	if not host.lab_active: return false
	focus("none")
	await press(KEY_ESCAPE)
	focus("resume")
	check(view.screen=="pause" and shell.adapter.level.runtime.is_paused(),section+" lab paused")
	if view.screen!="pause": return false
	await click(view.buttons.settings)
	if not modal(): return false
	await press(KEY_LEFT)
	await press(KEY_ESCAPE)
	if not returned("pause"): return false
	check(shell.adapter.level.runtime.is_paused(),section+" cancel does not unpause")
	await shot(section+"_return")
	if keyboard:
		await press(KEY_DOWN)
		await press(KEY_DOWN)
		focus("main")
		await press(KEY_ENTER)
	else:
		await click(view.buttons.main)
	check(view.screen=="main" and not host.lab_active and shell.adapter.level==null,section+" main restored")
	focus("new")
	return view.screen=="main"

func replay() -> bool:
	root.size = Vector2i(900,700)
	await frames(5)
	section = "cold menu"
	check(not shell.progress.has_progress and not digest().is_empty() and shell.progress.completed.is_empty()
		and view.buttons.continue.disabled,"settings-only save keeps Continue locked")
	await click(view.buttons.settings)
	if not modal(): return false
	check(is_equal_approx(ui.sliders.master.value,96.0) and is_equal_approx(AudioServer.get_bus_volume_db(0),linear_to_db(0.96)),
		"cold slider and actual Master bus restore the four applied steps")
	await press(KEY_ESCAPE)
	if not returned("main"): return false
	await press(KEY_UP)
	focus("select")
	await press(KEY_ENTER)
	if view.screen!="select": return false
	focus(FIRST)
	await press(KEY_DOWN)
	focus("main")
	await press(KEY_DOWN)
	focus("settings")
	await press(KEY_ENTER)
	if not modal(): return false
	await press(KEY_ESCAPE)
	if not returned("select"): return false
	await press(KEY_ESCAPE)
	focus("new")
	if view.screen!="main": return false
	section = "earn L01"
	await click(view.buttons.new)
	if view.screen!="playing" or shell.current_id!=L01: return false
	focus("none")
	game = shell.adapter.level
	await route_l01("normal")
	await frames()
	check(view.screen=="complete" and goal_ids==[L01] and shell.progress.completed==[L01],"only L01 completed")
	if view.screen!="complete": return false
	focus("next")
	await motion(view.buttons.replay.get_global_rect().get_center())
	await press(KEY_DOWN)
	focus("select")
	await press(KEY_ENTER)
	if view.screen!="select": return false
	focus(FIRST)
	check(view.buttons[FIRST].completed and view.buttons[FIRST].recent,"recent replay marked")
	await shot("recent_after_goal")
	section = "earned select"
	await press(KEY_TAB)
	focus("level:mutsumi_l02")
	await press(KEY_TAB)
	focus("main")
	await press(KEY_TAB)
	focus("settings")
	await click(view.buttons.settings)
	if not modal(): return false
	await press(KEY_TAB,true)
	await press(KEY_TAB,true)
	focus("apply")
	await press(KEY_ENTER,false,0)
	await press(KEY_UP)
	focus("main")
	await shot("select_quick_up")
	if view.screen!="select": return false
	await press(KEY_DOWN)
	focus("settings")
	await press(KEY_ENTER)
	if not modal(): return false
	await press(KEY_ESCAPE)
	if not returned("select"): return false
	await shot("select_cancel")
	await press(KEY_TAB,true)
	focus("main")
	await press(KEY_UP)
	focus("level:mutsumi_l02")
	await press(KEY_UP)
	focus(FIRST)
	await click(view.buttons[FIRST])
	if view.screen!="playing" or shell.current_id!=L01: return false
	game = shell.adapter.level
	check(game.mover.cell==game.content.spawn and not game.graph.complete,"mouse replays L01 from spawn")
	focus("none")
	section = "replay pause"
	await click(view.pause_button)
	if view.screen!="pause": return false
	focus("resume")
	await press(KEY_DOWN)
	await press(KEY_DOWN)
	focus("settings")
	await press(KEY_ENTER)
	if not modal(): return false
	await click(ui.buttons.apply)
	if not returned("pause"): return false
	await press(KEY_DOWN)
	focus("select")
	await press(KEY_ENTER)
	if view.screen!="select": return false
	focus(FIRST)
	await shot("recent_after_replay")
	await press(KEY_ENTER)
	check(view.screen=="playing" and shell.current_id==L01,"keyboard replays same level")
	if view.screen!="playing": return false
	focus("none")
	await press(KEY_ESCAPE)
	if view.screen!="pause": return false
	await click(view.buttons.main)
	if view.screen!="main": return false
	focus("new")
	check(not view.buttons.continue.disabled and host.lab_entry.visible,"menu shortcuts restored")
	section = "confirmation"
	var before := digest()
	await press(KEY_ENTER)
	if view.screen!="confirm_new": return false
	focus("cancel_new")
	await shot("confirm")
	await press(KEY_ESCAPE)
	focus("new")
	check(view.screen=="main" and before==digest(),"new game cancelled without rewriting progress")
	await press(KEY_TAB)
	focus("continue")
	await press(KEY_ENTER)
	check(view.screen=="playing" and shell.current_id==L01 and goal_ids==[L01],"Continue from replay history")
	if view.screen!="playing": return false
	await press(KEY_ESCAPE)
	if view.screen!="pause": return false
	await click(view.buttons.select)
	if view.screen!="select": return false
	focus(FIRST)
	await press(KEY_ESCAPE)
	focus("new")
	check(view.screen=="main" and shell.store.load_save().completed==[L01] and shell.progress.completed==[L01],
		"return preserves the sole earned completion")
	return true

func double_click_probe() -> bool:
	var parts := stage.split("_")
	section = stage
	var kind := parts[0]
	var width := int(parts[1])
	var height := 1080 if width==1920 else 700 if width==900 else 720
	root.size = Vector2i(width,height)
	await frames(5)
	if kind=="new":
		if not shell.progress.has_progress:
			await click(view.buttons.new)
			if view.screen!="playing": return false
			await press(KEY_ESCAPE)
			if view.screen!="pause": return false
			await click(view.buttons.main)
		if view.screen!="main" or not shell.progress.has_progress: return false
	else:
		await click(view.buttons.settings)
		if not modal(): return false
		await press(KEY_LEFT)
	var source: Control = view.buttons.new if kind=="new" else ui.buttons[kind]
	check(root.size==Vector2i(width,height),"actual probe resolution")
	var source_rect := source.get_global_rect()
	var at := source_rect.get_center()
	if stage.ends_with("_lower"): at.y += floorf(source_rect.size.y/4)
	check(source_rect.has_point(at),"within original button")
	var prior: Dictionary = shell.progress.duplicate(true)
	var initial_sha := digest()
	var starting_actions := actions.size()
	await motion(at)
	await shot("source")
	var t0 := Time.get_ticks_msec()
	await left(at,true)
	await left(at,false)
	var next: String = "confirm_new" if kind=="new" else "quit"
	check(view.screen==("confirm_new" if kind=="new" else "main") and not shell.settings_open,"first click transitioned")
	if not view.buttons.has(next): return false
	var target: Rect2 = view.buttons[next].get_global_rect()
	var before_second := digest()
	check((kind!="apply" or applied==1) and (kind!="cancel" or cancelled==1),"first click only applies or cancels once")
	check((kind!="new" or (shell.progress==prior and view.buttons.cancel_new.has_focus())) and not shell._quit_requested,
		"first click alone never clears progress or quits")
	if kind=="new" and stage.ends_with("earned"):
		check(before_second==initial_sha,"first click does not rewrite original file")
		check(prior.completed==[L01] and prior.unlocked==[L01,"mutsumi_l02"],"earned progress at risk")
	check(actions.size()==starting_actions+(1 if kind=="new" else 0),"first press produces only intended action")
	await RenderingServer.frame_post_draw
	mark("destination.png")
	var target_index := trace.size()-1
	var destination := root.get_texture().get_image()
	# The new page is visible. No pointer movement between the two clicks.
	while Time.get_ticks_msec()-t0<130: await process_frame
	var elapsed := Time.get_ticks_msec()-t0
	await left(at,true,true)
	await left(at,false)
	var path := out.path_join("destination.png")
	check(destination.get_size()==root.size and destination.save_png(path)==OK,"native page before second press")
	shots.append({"name":"destination.png","size":str(destination.get_size()),"sha256":FileAccess.get_sha256(path),"trace":target_index})
	check(elapsed<=350,"second press within double click interval")
	check(not shell._quit_requested and "quit:" not in actions, "a double click must not exit the game")
	check(not "confirm_new:" in actions and (kind!="new" or shell.progress==prior),
		"a double click must not confirm a reset")
	check(actions.size()==starting_actions+(1 if kind=="new" else 0),"one intended action only")
	observed={"source":kind,"source_rect":str(source_rect),"at":str(at),"target":next,"target_rect":str(target),"overlap":target.has_point(at),
		"interval_ms":elapsed,"quit":shell._quit_requested,"before":prior,"after":shell.progress.duplicate(true),
		"before_second_sha":before_second,"actions":actions.slice(starting_actions),"double_click":true}
	return true
