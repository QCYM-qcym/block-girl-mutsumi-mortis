extends "res://tests/beta_sprint/mv33_rt01/keys.gd"
## Real keys, HUD, overlays and goals. Only the private test slot is writable.
const SLOT := "user://mv82_ui07/hints.json"
const Goal = preload("res://foundation/rules/goal_evaluator.gd")
var goals := []
var view

func run() -> void:
	var profile := out.path_join("profile/APPDATA")
	if not out.begins_with("E:/godot/qa/mv82-ui07-") or not OS.get_user_data_dir().replace("\\","/").begins_with(profile+"/") \
			or OS.get_cmdline_user_args()!=PackedStringArray(["--shell-save="+SLOT]) or FileAccess.file_exists(SLOT):
		quit(2)
		return
	var catalog := Catalog.new()
	var store := Store.new(SLOT,catalog.first_id())
	var data := store.defaults()
	data.settings.game_feel = {"version":1,"hint_strength":2,"input_hints":true,"contrast":false,"reduced_motion":false}
	if catalog.entries.size()!=10 or not store.save(data):
		quit(2)
		return
	change_scene_to_file("res://game/shell/game_feel_shell.tscn")
	await scene_changed
	shell = current_scene
	view = shell.view
	root.size = Vector2i(960,720)
	await wait_frames(12)
	check(shell.save_path==SLOT and shell.progress.completed.is_empty(),"private fixture")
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
		levels += 1
		print(tag," checks=",checks," failures=",failures)
		shell.show_main_menu()
		await wait_frames(12)
	var report := {"levels":levels,"checks":checks,"failures":failures,"frames":frames,"rows":rows,"goals":goals,
		"gpu":RenderingServer.get_video_adapter_name(),"save":ProjectSettings.globalize_path(SLOT),
		"save_sha256":FileAccess.get_sha256(SLOT),"pid":OS.get_process_id()}
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	shell.call_deferred("request_quit")

func wait_frames(count:int) -> void:
	for i in count: await process_frame

# Authored teaching positions from mv65_ui07, then real keyboard routes to Goal.
# Each pair is split at the enhanced cue, before any pause framing is tried.
const ROUTES := {
	"L01":[[KEY_W,KEY_W,KEY_W],[KEY_SPACE,KEY_W,KEY_W,KEY_D,KEY_D,KEY_D,KEY_E,KEY_W,KEY_SPACE,KEY_W,KEY_W,KEY_W,KEY_W]],
	"L02":[[KEY_W,KEY_W,KEY_SPACE,KEY_W,KEY_W,KEY_D],[KEY_SPACE,KEY_D,KEY_D,KEY_D]],
	"L03":[[KEY_D,KEY_D,KEY_D],[KEY_E,KEY_W,KEY_W,KEY_W]],
	"L04":[[KEY_W,KEY_A,KEY_SPACE,KEY_W,KEY_W,KEY_D,KEY_D,KEY_D],[KEY_E,KEY_W,KEY_W,KEY_SPACE,KEY_W,KEY_A]],
	"L05":[[KEY_W,KEY_W,KEY_SPACE,KEY_W,KEY_D,KEY_SPACE,KEY_W,KEY_W,KEY_D,KEY_D],
		[KEY_SPACE,KEY_E,KEY_W,KEY_W,KEY_W,KEY_SPACE,KEY_W,KEY_W]],
	"S01":[[KEY_D],[KEY_SPACE,KEY_S]],
	"S02":[[KEY_D,KEY_S],[KEY_D]],
	"S03":[[KEY_D,KEY_S],[KEY_R,KEY_S,KEY_D,KEY_W,KEY_A,KEY_SPACE]],
	"S04":[[KEY_E,KEY_F],[KEY_A,KEY_Q,KEY_Q,KEY_D,KEY_E,KEY_F,KEY_D]],
	"S05":[[KEY_S,KEY_D,KEY_W,KEY_A],[KEY_SPACE,KEY_F,KEY_D]],
}

func play() -> void:
	for code in ROUTES[tag][0]: await tap(code)
	if rt and not level.get_hint_presentation().hint_visible: await tap(KEY_H)
	await wait_frames(5)
	check(guidance().cue.count("\n")==1 and guidance().feedback=="","enhanced clue")
	await record("hint")
	await pause_pair("surface" if state().world==0 else "inner")
	for i in ROUTES[tag][1].size():
		await tap(ROUTES[tag][1][i])
		if i==0 and tag in ["L01","S01"]:
			check(state().world==1,"entered inner")
			await wait_frames(12)
			await record("inner")
			await pause_pair("inner")
	await wait_frames(25)
	var goal: bool = Goal.is_goal(rt.get_level(),rt.get_state()).is_goal if rt else level.graph.complete
	check(goal and shell.current_id in goals and view.screen=="complete","real Goal")
	if view.screen!="complete": return
	check(shell.current_id in shell.store.load_save().completed and not shell.dirty,"saved")
	var target := "select" if tag=="S05" else "next"
	check(view.buttons[target].has_focus() and not hud.visible,"completion focus")
	await record("complete")

func settled() -> bool:
	# The hidden classic HUD stops fading hints once the goal suspends play.
	return shell.state!=shell.State.PLAYING or super.settled()

func pause_pair(world: String) -> void:
	var before := state()
	var save := FileAccess.get_sha256(SLOT)
	await tap(KEY_ESCAPE)
	await wait_frames(22)
	check(view.screen=="pause" and not hud.visible and view.buttons.resume.has_focus(),"pause and focus")
	for size in [Vector2i(960,720),Vector2i(900,700),Vector2i(1280,720),Vector2i(1920,1080)]:
		if root.size!=size:
			root.size = size
			await wait_frames(10)
		check(root.size==size,"native window")
		await compare(world+"_"+str(size.x))
	root.size = Vector2i(960,720)
	await wait_frames(10)
	check(save==FileAccess.get_sha256(SLOT) and state()==before,"no pause writes or moves")
	await tap(KEY_ESCAPE)
	await wait_frames(12)
	check(view.screen=="playing" and hud.visible and state()==before,"resume preserves pose")

# Borrow ResultFraming's eight-corner projection. Never bind it or touch its L03 lifetime.
func measure() -> Dictionary:
	var host = level.host if rt else level.presenter
	var camera: Camera3D = host.camera
	var actor: Rect2 = shell.result_framing._mesh_rect(host.actor,camera)
	check(actor.has_area(),"projected actor")
	var sheet := Rect2(10,14,view._panel.size.x-20,view._sheet_bottom-14)
	var row := {"actor":box(actor),"sheet":box(sheet),"overlap":actor.intersection(sheet).get_area()/actor.get_area(),
		"zoom":camera.size,"gap":actor.position.x-sheet.end.x,"viewport":str(camera.get_viewport().get_visible_rect().size)}
	# Some inner layers do not have an exit. Only fit currently visible objects.
	var bounds := actor
	if rt:
		for block in host.geometry_root.get_children():
			if block is MeshInstance3D and block.mesh!=null and block.is_visible_in_tree():
				for corner in 8:
					bounds = bounds.expand(camera.unproject_position(block.global_transform*block.get_aabb().get_endpoint(corner)))
	else:
		for asset in host.assets:
			if asset.node.is_visible_in_tree():
				var rect: Rect2 = shell.result_framing._mesh_rect(asset.node,camera)
				if rect.has_area(): bounds = bounds.merge(rect)
	row.bounds = box(bounds)
	return row

func box(r: Rect2) -> Array:
	return [r.position.x,r.position.y,r.end.x,r.end.y]

func pause_controls() -> Dictionary:
	var result := {}
	for id in view.buttons:
		var button = view.buttons[id]
		if button.is_visible_in_tree():
			result[id] = [button.text,button.display_text,button.disabled,box(button.get_global_rect())]
	return result

func compare(label: String) -> void:
	var a := measure()
	var before := state()
	var focus: Control = root.gui_get_focus_owner()
	var spot := focus.get_global_rect()
	var sample := {"tag":tag,"sample":"pause_"+label,"a":a,"focus":str(spot),
		"heading":view.heading.text,"subtitle":view._subtitle.text,"world":view._world_label.text,
		"controls":pause_controls()}
	check(sample.controls.size()==5 and view.buttons.resume==focus,"pause controls")
	rows.append(sample)
	await capture("pause_"+label)
	# Keep unobstructed views identical, including the spatial controls.
	if a.overlap<=0: return
	var p = level.host if rt else level.presenter
	var atmosphere = level.get_node("world_atmosphere") if rt else level._scenery
	var cam: Camera3D = p.camera
	var size := cam.get_viewport().get_visible_rect().size
	var native := cam.transform
	var zoom := cam.size
	check(size==Vector2(root.size) and cam.projection==Camera3D.PROJECTION_ORTHOGONAL and
		cam.keep_aspect==Camera3D.KEEP_HEIGHT and not shell.result_framing.is_active(),"matching orthographic viewport")
	# Test-only A/B while the game is paused. Minimum shift, no orbit or UI change.
	var left: float = view._panel.size.x+20
	var right := size.x-20
	var factor := maxf(1.0,(a.bounds[2]-a.bounds[0])/(right-left))
	var shift: float = left-(size.x*0.5+(a.bounds[0]-size.x*0.5)/factor)
	cam.size = zoom*factor
	cam.transform = Transform3D(native.basis,native.origin-native.basis.x*shift*cam.size/size.y)
	atmosphere._sync_plane(p)
	await wait_frames(3)
	sample.b = measure()
	sample.shift = shift
	sample.scale = 1.0/factor
	await capture("proposal_"+label)
	check(sample.b.gap>=29.9 and sample.b.overlap==0,"actor clears sheet")
	check(sample.b.bounds[0]>=left-0.1 and sample.b.bounds[2]<=right+0.1 and
		sample.b.bounds[1]>=0 and sample.b.bounds[3]<=size.y,"visible scene fits")
	check(sample.controls==pause_controls() and sample.a.sheet==sample.b.sheet and
		view.heading.text==sample.heading and view._subtitle.text==sample.subtitle and
		view._world_label.text==sample.world and before==state(),"same panel, buttons and pose")
	check(view.buttons.resume==focus and focus.has_focus() and focus.get_global_rect()==spot,"same focus and target")
	cam.transform = native
	cam.size = zoom
	atmosphere._sync_plane(p)
	await wait_frames(3)
	sample.restored = measure()
	await capture("restored_"+label)
	check(cam.transform.is_equal_approx(native) and is_equal_approx(cam.size,zoom) and
		is_equal_approx(sample.restored.gap,a.gap) and before==state(),"restore same camera and pose")

func record(label: String) -> void:
	var row := {"tag":tag,"sample":label,"screen":view.screen,"size":str(root.size),"layer":view._world_layer}
	if view.screen=="playing":
		row.header = str(hud._header)
		row.strip = str(hud._strip.get_global_rect())
		row.footer = str(hud.footer.get_global_rect())
		if label=="hint":
			var strip: Label = hud._strip
			check(root.get_visible_rect().encloses(strip.get_global_rect()) and not
				strip.get_global_rect().intersects(hud.footer.get_global_rect()),"clue and footer separate")
			check(strip.get_line_count()==strip.get_visible_line_count() and strip.get_line_count()<=2,"cue fits")
			check(not hud._header.intersects(view.pause_button.get_global_rect()),"pause clears title")
	else:
		row.panel = str(view._panel.get_global_rect())
		row.heading = view.heading.text
		row.subtitle = view._subtitle.text
		row.focus = view.buttons.find_key(root.gui_get_focus_owner())
		check("已保存" in row.subtitle,"saved message")
		check(view.buttons.next.visible==(tag!="S05"),"next only when present")
	rows.append(row)
	await capture(label)
