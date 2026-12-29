extends "res://tests/beta_sprint/mv37_ui07/controls.gd"
## Actual Shell, scroll and live settings. No direct assignment to controls or save.
const SLOT := "user://beta_sprint/mv41_ui07/focus.json"
const SIZES := [Vector2i(960,720),Vector2i(1280,720),Vector2i(1920,1080)]
const KEYS := ["master","music","sfx","hint_strength"]
const MODES := ["最少","情境","加强"]
var measurements: Array[Dictionary] = []

func run() -> void:
	var scene := str(ProjectSettings.get_setting("application/run/main_scene"))
	check(out.begins_with("E:/godot/qa/mv41-ui07-") and stage in ["focus","cold"],"private run")
	check(OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/"),"isolated profile")
	if not failures.is_empty():
		quit(2)
		return
	check(OS.get_cmdline_user_args()==PackedStringArray(["--shell-save="+SLOT]) and FileAccess.file_exists(SLOT)==(stage=="cold"),"private slot")
	check(scene=="res://game/shell/game_feel_shell.tscn" and DisplayServer.get_name()=="Windows"
		and RenderingServer.get_current_rendering_method()=="forward_plus","formal graphical scene")
	if not failures.is_empty():
		quit(2)
		return
	var boot := FileAccess.get_sha256(SLOT) if stage=="cold" else ""
	change_scene_to_file(scene)
	await scene_changed
	shell = current_scene
	view = shell.view
	host = shell.game_feel
	ui = host.ui
	var loaded: Dictionary = shell.progress.duplicate(true)
	check(shell.store.path==SLOT and not shell.store.read_only and shell.store.last_error.is_empty(),"primary settings")
	await frames(8)
	var finished := await inspect() if stage=="focus" else await cold()
	var info := {"stage":stage,"checks":checks,"failures":failures,"finished":finished,"pid":OS.get_process_id(),
		"shots":shots,"trace":trace,"measurements":measurements,"save":ProjectSettings.globalize_path(SLOT),
		"boot_sha":boot,"end_sha":FileAccess.get_sha256(SLOT) if FileAccess.file_exists(SLOT) else "",
		"loaded":loaded,"progress":shell.progress,"engine":Engine.get_version_info(),"gpu":RenderingServer.get_video_adapter_name()}
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(info,"\t"))
	print("MV41 ",stage," checks=",checks," failures=",failures.size()," finished=",finished)
	shell.call_deferred("request_quit")

func current(key: String) -> String:
	var v := roundi(ui.sliders[key].value)
	return MODES[v] if key=="hint_strength" else "%d%%" % v

func inspect_field(key: String, label: String) -> void:
	await frames()
	focus(key)
	var slider: HSlider = ui.sliders[key]
	var panel: Control = slider.get_parent().get_parent()
	var amount := panel.find_child("CurrentValue",true,false) as Label
	check(amount!=null and amount.text==current(key),label+" actual value "+current(key))
	var clip: Rect2 = ui.settings_scroll.get_global_rect()
	var bar: VScrollBar = ui.settings_scroll.get_v_scroll_bar()
	var row: Rect2 = panel.get_global_rect() if amount else slider.get_parent().get_global_rect()
	check(clip.grow(1).encloses(row),label+" full slider row visible")
	if bar.visible:
		check(slider.get_global_rect().end.x+6<=bar.get_global_rect().position.x,label+" grabber clear of scrollbar")
	if amount:
		var caption: Label = amount.get_parent().get_child(0)
		check(amount.mouse_filter==Control.MOUSE_FILTER_IGNORE and amount.focus_mode==Control.FOCUS_NONE,label+" passive readout")
		check(not amount.get_global_rect().intersects(caption.get_global_rect()) and amount.get_line_count()==1
			and caption.get_line_count()==1 and row.encloses(amount.get_global_rect()),label+" separate name and value")
		for id in KEYS:
			var group: Control = ui.sliders[id].get_parent().get_parent()
			var number: Label = group.find_child("CurrentValue",true,false)
			check(number.text==current(id),label+" no stale value "+id)
			var box := group.get_theme_stylebox("panel") as StyleBoxFlat
			check(box!=null and (box.border_width_left>=2)==(id==key),label+" unique row highlight "+id)
	await shot(label)
	var img := Image.load_from_file(out.path_join(label+".png"))
	# Sample a central run on the top and bottom edges, away from the
	# thumb, the corners, both labels and the vertical scrollbar.
	var start := Vector2i(row.position)
	var end := Vector2i(row.end)
	var pixels := 0
	var length := end.x-start.x-32
	for x in range(start.x+16,end.x-16):
		for y in [start.y+1,end.y-2]:
			var pixel := img.get_pixel(x,y)
			if pixel.r>0.44 and pixel.g>0.58 and pixel.b>0.62: pixels += 1
	var coverage := float(pixels)/maxi(1,length*2)
	check(coverage>0.90,label+" visible top/bottom outline")
	var edge := img.get_pixel(start.x+120,start.y+1).srgb_to_linear().get_luminance()
	var fill := img.get_pixel(start.x+120,start.y+4).srgb_to_linear().get_luminance()
	var ratio := (maxf(edge,fill)+0.05)/(minf(edge,fill)+0.05)
	check(ratio>=3.0,label+" outline against row background")
	measurements.append({"name":label,"key":key,"row":str(row),"clip":str(clip),"value":current(key),
		"coverage":coverage,"ratio":ratio,"slider":str(slider.get_global_rect()),"world":view._world_layer,"contrast":host.options.contrast})

func inspect() -> bool:
	for size in SIZES:
		root.size = size
		await frames(8)
		for world in [0,1]:
			section = ("surface_" if world==0 else "inner_")+str(size.x)
			await click(view.world_buttons[world])
			await click(view.buttons.settings,6)
			if not modal(): return false
			check(root.size==size and ui._presentation_world==world,section+" actual size and palette")
			check(ui.focus_order.map(name_of)==FIELDS,section+" unchanged keyboard order")
			await motion(Vector2(size.x-30,100))
			for i in KEYS.size():
				if i>0: await press(KEY_TAB)
				var id: String = KEYS[i]
				await inspect_field(id,section+"_"+id)
				var initial: float = ui.sliders[id].value
				await press(KEY_LEFT)
				check(ui.sliders[id].value==initial-1,section+" keyboard decrement "+id)
				var amount := ui.sliders[id].get_parent().get_parent().find_child("CurrentValue",true,false) as Label
				check(amount!=null and amount.text==current(id),section+" live keyboard readout "+id)
				if id=="hint_strength":
					await inspect_field(id,section+"_minimum")
					await press(KEY_RIGHT)
					await press(KEY_RIGHT)
					await inspect_field(id,section+"_strong")
				else:
					await press(KEY_RIGHT)
					check(ui.sliders[id].value==100,section+" keyboard maximum "+id)
			for i in range(4,10):
				await press(KEY_TAB)
				focus(FIELDS[i])
			await shot(section+"_apply")
			for id in KEYS:
				var panel: Control = ui.sliders[id].get_parent().get_parent()
				var box := panel.get_theme_stylebox("panel") as StyleBoxFlat
				check(box!=null and box.border_width_left==0,section+" clear outline on Apply "+id)
			for i in range(8,-1,-1):
				await press(KEY_TAB,true)
				focus(FIELDS[i])
			# Pointer changes focus from Master to the actual SFX slider.
			var rail: Rect2 = ui.sliders.sfx.get_global_rect()
			var at := rail.get_center()
			var to := at-Vector2(rail.size.x*0.24,0)
			await motion(at)
			await left(at,true)
			var center: float = ui.sliders.sfx.value
			await motion(to,true)
			await left(to,false)
			check(ui.sliders.sfx.value<center and center<100,section+" pointer drag")
			await inspect_field("sfx",section+"_drag")
			await press(KEY_ESCAPE)
			if not returned("main"): return false
			check(not FileAccess.file_exists(SLOT) and shell.progress.settings.sfx==1 and host.options.hint_strength==1,
				section+" cancel retains saved state")
	return await apply_preview()

func apply_preview() -> bool:
	section = "apply"
	root.size = Vector2i(960,720)
	await frames(8)
	await click(view.buttons.settings)
	if not modal(): return false
	for key in KEYS:
		var rail: Rect2 = ui.sliders[key].get_global_rect()
		var ratio: float = {"master":0.75,"music":0.50,"sfx":0.01,"hint_strength":0.99}[key]
		await click_at(Vector2(rail.position.x+rail.size.x*ratio,rail.get_center().y))
		focus(key)
	check(ui.sliders.sfx.value==0 and ui.sliders.hint_strength.value==2,"click endpoints")
	await inspect_field("hint_strength","selected")
	for i in range(4,8): await press(KEY_TAB)
	focus("contrast")
	await press(KEY_SPACE)
	for i in 7: await press(KEY_TAB,true)
	check(host.options.contrast,"contrast applied")
	await inspect_field("master","contrast_inner")
	await click(ui.buttons.apply)
	if not returned("main"): return false
	check(FileAccess.file_exists(SLOT) and shell.progress.settings.sfx==0 and shell.progress.settings.game_feel.hint_strength==2,
		"real settings saved")
	return true

func cold() -> bool:
	section = "cold"
	root.size = Vector2i(960,720)
	await frames(6)
	await click(view.buttons.settings)
	if not modal(): return false
	check(host.options.contrast and ui.sliders.hint_strength.value==2 and ui.sliders.sfx.value==0,"cold controls restore")
	for id in KEYS:
		var saved: Dictionary = shell.progress.settings
		var expected := int(saved.game_feel.hint_strength) if id=="hint_strength" else roundi(saved[id]*100.0)
		check(ui.sliders[id].value==expected,"cold settings match "+id)
	await inspect_field("master","contrast_surface")
	await press(KEY_TAB)
	await inspect_field("music","music")
	await press(KEY_TAB)
	await inspect_field("sfx","zero")
	await press(KEY_ESCAPE)
	return returned("main")
