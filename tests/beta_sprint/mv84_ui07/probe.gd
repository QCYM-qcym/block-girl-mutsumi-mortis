extends "res://tests/beta_sprint/mv82_ui07/probe.gd"
## The same runtime routes run first with the unchanged Shell and then with the private hookup.
const TEST_SLOT := "user://mv84_ui07/test.json"
var baseline := OS.get_environment("MV84_BASELINE") == "yes"
var framing
var cases := []

func run() -> void:
	var profile := out.path_join("profile/APPDATA")
	if not out.begins_with("E:/godot/qa/mv84-ui07-") or not OS.get_user_data_dir().replace("\\","/").begins_with(profile+"/") \
			or OS.get_cmdline_user_args()!=PackedStringArray(["--shell-save="+TEST_SLOT]) or FileAccess.file_exists(TEST_SLOT):
		quit(2)
		return
	var catalog := Catalog.new()
	var store := Store.new(TEST_SLOT,catalog.first_id())
	var data := store.defaults()
	data.settings.game_feel = {"version":1,"hint_strength":2,"input_hints":true,"contrast":false,"reduced_motion":false}
	if catalog.entries.size()!=10 or not store.save(data):
		quit(2)
		return
	change_scene_to_file("res://game/shell/game_feel_shell.tscn")
	await scene_changed
	shell = current_scene
	view = shell.view
	framing = shell.get("pause_framing")
	check(baseline == (framing == null),"test hookup")
	root.size = Vector2i(960,720)
	await wait_frames(12)
	check(shell.save_path==TEST_SLOT and shell.progress.completed.is_empty(),"private fixture")
	shell.adapter.completed.connect(func(): goals.append(shell.current_id))
	for i in catalog.entries.size():
		tag = ("L0" if i<5 else "S0")+str(i%5+1)
		check(catalog.entries[i].id in shell.progress.unlocked,"earned entry")
		if catalog.entries[i].id not in shell.progress.unlocked: break
		shell.start_level(catalog.entries[i].id)
		level = shell.adapter.level
		rt = level.host.runtime if i>=5 else null
		hud = level.hud if rt else level.approved_hud
		await settle()
		await wait_frames(10)
		check(shell.state==shell.State.PLAYING and hud.enhanced_hints,"formal HUD")
		await play()
		check(not active() and shell.result_framing.is_active()==(tag=="L03"),"exclusive result camera")
		levels += 1
		print(tag," checks=",checks," failures=",failures.size())
		shell.show_main_menu()
		await wait_frames(12)
	if levels==10 and view.screen=="main":
		await lifecycle(catalog)
	var report := {"levels":levels,"checks":checks,"failures":failures,"frames":frames,"rows":rows,"goals":goals,"cases":cases,
		"gpu":RenderingServer.get_video_adapter_name(),"save":ProjectSettings.globalize_path(TEST_SLOT),
		"save_sha256":FileAccess.get_sha256(TEST_SLOT),"pid":OS.get_process_id()}
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	if not shell._quit_requested: shell.call_deferred("request_quit")

func active() -> bool:
	return framing != null and framing.is_active()

func camera() -> Camera3D:
	return level.host.camera if rt else level.presenter.camera

func backdrop():
	return level.get_node("world_atmosphere") if rt else level._scenery

func snapshot() -> Dictionary:
	var cam := camera()
	return {"transform":var_to_str(cam.transform),"size":cam.size,"basis":var_to_str(cam.basis),
		"background":var_to_str(backdrop()._plane.global_transform),"phase":backdrop()._phase}

func record(label: String) -> void:
	await super.record(label)
	rows[-1].pose = snapshot()
	rows[-1].labels = labels()

func labels() -> Array:
	var list := []
	for item in level.find_children("*","Label3D",true,false):
		# Numbered actor faces stay visible during pause. Only guides retire.
		if item.is_visible_in_tree() and (not rt or level.host.geometry_root.is_ancestor_of(item)):
			list.append([item.text,str(item.global_position),str(item.offset),item.pixel_size])
	return list

func check_plane() -> void:
	var cam := camera()
	var plane: MeshInstance3D = backdrop()._plane
	var size := cam.get_viewport().get_visible_rect().size
	var middle := cam.unproject_position(plane.global_position)
	check(plane.is_visible_in_tree() and middle.distance_to(size*0.5)<0.1 and
		is_equal_approx(plane.scale.y,cam.size*1.02) and
		is_equal_approx(plane.scale.x,cam.size*1.02*size.x/size.y),"backdrop follows camera")

func pause_pair(world: String) -> void:
	var before := state()
	var save := FileAccess.get_sha256(TEST_SLOT)
	var native := snapshot()
	await tap(KEY_ESCAPE)
	await wait_frames(22)
	check(view.screen=="pause" and not hud.visible and view.buttons.resume.has_focus(),"pause and focus")
	for size in [Vector2i(960,720),Vector2i(900,700),Vector2i(1280,720),Vector2i(1920,1080),Vector2i(960,720)]:
		if root.size!=size:
			root.size = size
			await wait_frames(10)
		check(root.size==size,"native window")
		var label := "pause_"+world+"_"+str(size.x)
		if size.x==960 and frames[-1].file.ends_with("1920.png"): label += "_back"
		var metrics := measure()
		var pose := snapshot()
		check(pose.phase==native.phase and pose.basis==native.basis,"paused angle and backdrop phase")
		check(not shell.result_framing.is_active(),"no result fit")
		check(not rt or not level.get_node("chapter_framing").can_process(),"chapter fit suspended")
		check_fit(metrics)
		check_plane()
		rows.append({"tag":tag,"sample":label,"active":active(),"pose":pose,"metrics":metrics,
			"controls":pause_controls(),"world":view._world_label.text,"subtitle":view._subtitle.text})
		await capture(label)
		check(snapshot()==pose and view.buttons.resume.has_focus(),"no drift or focus loss")
		check(labels().is_empty(),"level annotations suspended")
	check(save==FileAccess.get_sha256(TEST_SLOT) and state()==before,"no pause writes or moves")
	send_key(KEY_ESCAPE)
	check(not active() and view.screen=="playing","released at resume")
	rows[-1].immediate_resume = snapshot()
	await settle()
	await wait_frames(12)
	check(view.screen=="playing" and hud.visible and state()==before,"resume preserves pose")
	check_plane()
	await record("resumed_"+world)

func check_fit(metrics: Dictionary) -> void:
	if baseline: return
	check(metrics.overlap==0.0,"actor clears panel")
	if active():
		check(metrics.bounds[0]>=metrics.sheet[2]+21.9 and metrics.bounds[2]<=root.size.x-11.9 and
			metrics.bounds[1]>=11.9 and metrics.bounds[3]<=root.size.y-11.9,"visible geometry fits")

# GUI events are confined to this Godot instance. No OS input or direct callbacks.
func click(control: Control) -> void:
	var point := control.get_global_rect().get_center()
	check(control.is_visible_in_tree() and root.get_visible_rect().has_point(point),"visible hit target")
	var motion := InputEventMouseMotion.new()
	motion.position = point
	Input.parse_input_event(motion)
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		Input.parse_input_event(event)
		await process_frame
	await wait_frames(10)

func stage(catalog, i: int) -> void:
	tag = ("L0" if i<5 else "S0")+str(i%5+1)
	shell.start_level(catalog.entries[i].id)
	level = shell.adapter.level
	rt = level.host.runtime if i>=5 else null
	hud = level.hud if rt else level.approved_hud
	await settle()
	await wait_frames(18)
	check(not active() and view.screen=="playing","clean entry")

func approach() -> void:
	for code in ROUTES[tag][0]: await tap(code)
	await wait_frames(28)

func mark(label: String) -> void:
	check_plane()
	check(not shell.result_framing.is_active(),"result owner idle")
	var item := {"tag":tag,"sample":label,"screen":view.screen,"settings":shell.settings_open,
		"pose":snapshot(),"active":active(),"labels":labels()}
	if view.screen=="pause" and not shell.settings_open:
		item.metrics = measure()
		check(item.labels.is_empty(),"guides hidden")
		check_fit(item.metrics)
	elif not baseline:
		check(not active(),"no camera outside pause")
	rows.append(item)
	await capture(label)

func suspend_motion(key: int, label: String) -> void:
	send_key(key)
	await wait_frames(3)
	check(not rt.is_idle() if rt else level.mover.phase!="idle" or level.view.busy,"live motion "+label)
	var pose := snapshot()
	var location := state()
	send_key(KEY_ESCAPE)
	await wait_frames(15)
	check(view.screen=="pause" and location==state(),"motion held "+label)
	await mark(label+"_paused")
	send_key(KEY_ESCAPE)
	check(snapshot()==pose and not active(),"exact immediate release "+label)
	await settle()
	await wait_frames(25)
	check(view.screen=="playing" and hud.visible,"finished "+label)
	await mark(label+"_resumed")
	cases.append(label)

func options_and_reset(catalog, i: int) -> void:
	await stage(catalog,i)
	var start := state()
	await approach()
	var location := state()
	var old := snapshot()
	var markers := labels()
	var save := FileAccess.get_sha256(TEST_SLOT)
	await click(view.pause_button)
	check(view.screen=="pause" and (baseline or active()),"mouse pause on overlap")
	await mark("mouse_pause")
	var applied := snapshot()
	# The simulated pointer can take a frame to reach the target. Freeze
	# phase starts at the actual press, after the last gameplay draw.
	old.phase = applied.phase
	await click(view.buttons.settings)
	check(shell.settings_open and not active() and snapshot()==old,"native during settings")
	await mark("settings")
	await tap(KEY_ESCAPE)
	await wait_frames(15)
	check(not shell.settings_open and view.screen=="pause" and snapshot()==applied,"settings cancel returns to fit")
	check(FileAccess.get_sha256(TEST_SLOT)==save,"cancel did not save")
	await mark("cancel")
	await click(view.buttons.resume)
	await wait_frames(12)
	check(not active() and state()==location and labels()==markers,"native labels after resume")
	check(snapshot().transform==old.transform and camera().size==old.size,"restore native camera "+tag)
	await mark("mouse_resume")
	await tap(KEY_ESCAPE)
	await wait_frames(10)
	await click(view.buttons.reset)
	await wait_frames(28)
	check(state()==start and view.screen=="playing" and not active(),"reset from fit")
	await mark("reset")
	cases.append(tag+"_settings_reset")

func resize_resume() -> void:
	var before := state()
	send_key(KEY_ESCAPE)
	await wait_frames(12)
	check(baseline or active(),"resize starts in fit")
	root.size = Vector2i(900,700)
	send_key(KEY_ESCAPE)
	check(not active() and view.screen=="playing","resume in resize frame")
	await wait_frames(18)
	check(state()==before and hud.visible,"stable after resize")
	await mark("resize_resume")
	send_key(KEY_ESCAPE)
	await wait_frames(14)
	await mark("resize_pause")
	await click(view.buttons.settings)
	root.size = Vector2i(960,720)
	await wait_frames(10)
	check(shell.settings_open and not active(),"settings resize")
	await tap(KEY_ESCAPE)
	await wait_frames(10)
	await mark("resize_cancel")
	send_key(KEY_ESCAPE)
	await wait_frames(16)
	check(not active() and view.screen=="playing" and state()==before,"resume after settings resize")
	await mark("resize_restored")
	cases.append(tag+"_resize")

func lifecycle(catalog) -> void:
	await options_and_reset(catalog,0)
	await approach()
	await resize_resume()
	await suspend_motion(KEY_SPACE,"classic_shift")
	await tap(KEY_ESCAPE)
	await wait_frames(15)
	check(baseline or active(),"active before direct change")
	await options_and_reset(catalog,8)
	await approach()
	await resize_resume()
	await suspend_motion(KEY_A,"spatial_roll")
	await suspend_motion(KEY_Q,"spatial_orbit")
	await stage(catalog,2)
	await approach()
	await suspend_motion(KEY_E,"classic_orbit")
	await stage(catalog,5)
	await approach()
	await suspend_motion(KEY_SPACE,"spatial_shift")
	await stage(catalog,8)
	await tap(KEY_E)
	await suspend_motion(KEY_F,"spatial_fall")
	await tap(KEY_ESCAPE)
	await wait_frames(20)
	check(baseline or active(),"active before select")
	await click(view.buttons.select)
	check(not active() and shell.adapter.level==null and view.screen=="select","select unload")
	await tap(KEY_ESCAPE)
	check(view.screen=="main","return main")
	cases.append("select_main")
	await click(shell.game_feel.lab_entry)
	check(shell.game_feel.lab_active,"lab entered")
	var lab_camera: Camera3D = shell.adapter.level.camera
	var original := lab_camera.transform
	var size := lab_camera.size
	await tap(KEY_ESCAPE)
	await wait_frames(12)
	check(view.screen=="pause" and not active() and lab_camera.transform==original and lab_camera.size==size,"lab unaffected")
	await click(view.buttons.main)
	check(view.screen=="main" and not shell.game_feel.lab_active,"lab closed")
	cases.append("lab_ignored")
	await stage(catalog,0)
	await approach()
	await tap(KEY_ESCAPE)
	await wait_frames(15)
	await click(view.buttons.settings)
	var ui = shell.game_feel.ui
	for item in [ui.buttons.reduced_motion,shell.game_feel.extra_controls.contrast,ui.buttons.apply]:
		for move in ui.focus_order.size():
			if item.has_focus(): break
			await tap(KEY_TAB)
		check(item.has_focus(),"settings tab")
		await tap(KEY_ENTER if item==ui.buttons.apply else KEY_SPACE)
	await wait_frames(16)
	check(not shell.settings_open and view._contrast and view._reduced_motion and (baseline or active()),"apply accessibility")
	await mark("reduced_contrast")
	await tap(KEY_ESCAPE)
	await wait_frames(14)
	for i in 3:
		var old := snapshot()
		send_key(KEY_ESCAPE)
		await wait_frames(3)
		check(baseline or active(),"fast pause")
		send_key(KEY_ESCAPE)
		check(not active() and snapshot()==old,"fast resume")
		await wait_frames(3)
	await mark("fast_resume")
	cases.append("reduced_contrast_fast")
	await tap(KEY_ESCAPE)
	await wait_frames(8)
	await click(view.buttons.main)
	check(not active() and view.screen=="main" and shell.adapter.level==null,"main unload")
	await stage(catalog,8)
	await approach()
	await tap(KEY_ESCAPE)
	await wait_frames(18)
	check(view._contrast and view._reduced_motion and (baseline or active()),"spatial reduced pause")
	await mark("quit_paused")
	shell.request_quit()
	check(shell._quit_requested and not active() and shell.adapter.level==null,"quit unload")
	cases.append("quit_unload")
