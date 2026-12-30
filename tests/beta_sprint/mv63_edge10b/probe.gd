extends SceneTree
## Real catalog and game inputs. Only progression unlocks are seeded in a private save.
const Store = preload("res://game/shell/save_store.gd")
const SLOT = "user://mv63_edge10b/960.json"
var out := OS.get_environment("EDGE_OUT")
var checks := 0
var failures := []
var rows := []
var frames := {}
var cues := []

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures.append(label)

func wait_frames(n: int) -> void:
	for i in n: await process_frame

func key(code: int, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	root.push_input(event, true)

func shot(label: String) -> void:
	await RenderingServer.frame_post_draw
	var path := out.path_join(label + ".png")
	check(root.get_texture().get_image().save_png(path) == OK, label)
	frames[label] = FileAccess.get_sha256(path)

func feedback(hud) -> String:
	return hud.feedback_label.text if hud.feedback_label.is_visible_in_tree() else ""

func sample_level(level, id: String, spatial: bool) -> void:
	var hud = level.hud if spatial else level.approved_hud
	var actor: Node3D = level.host.actor if spatial else level.presenter.actor
	var host = level.host if spatial else null
	cues.clear()
	if spatial:
		host.presenter._edge.cue.connect(func(tag, _scope): cues.append(tag))
	var row := {"id":id,"initial_feedback":feedback(hud),"attempts":[]}
	rows.append(row)
	await shot(id+"_start")
	for code in [KEY_A, KEY_W, KEY_S, KEY_D]:
		var before: Transform3D = actor.transform
		var state = host.runtime.get_state() if spatial else level.mover.cell
		var offset: int = host.events.size() if spatial else 0
		key(code,true)
		await wait_frames(2)
		var event: Dictionary = host.events[-1] if spatial and host.events.size()>offset else {}
		var denied: bool = event.get("semantic")=="MOVE_REJECTED_EDGE" if spatial else (level.mover.held.has(code) and level.mover.phase=="idle" and level.mover.message.begins_with("前方无可用边"))
		row.attempts.append([OS.get_keycode_string(code),event.get("semantic") if spatial else level.mover.phase])
		if not denied:
			key(code,false)
			await wait_frames(55)
			level.reset_level()
			await wait_frames(8)
			continue
		row.key = OS.get_keycode_string(code)
		row.reason = event.reason_category if spatial else level.mover.message
		row.phase = host.presenter.snapshot().phase if spatial else level.mover.phase
		var peak := 0.0
		for i in 58:
			var angle := rad_to_deg(before.basis.get_rotation_quaternion().angle_to(actor.basis.get_rotation_quaternion()))
			peak = maxf(peak,angle)
			if i==7:
				row.feedback=feedback(hud)
				if not spatial: check(row.feedback=="此处无法通过。",id+" blocked attempt reaches HUD")
				await shot(id+"_edge")
			await process_frame
		key(code,false)
		row.peak_degrees=peak
		row.edge_cues=cues.duplicate()
		check(actor.transform.is_equal_approx(before),id+" rest")
		check(state==(host.runtime.get_state() if spatial else level.mover.cell),id+" stationary")
		if spatial:
			check(peak>10 and peak<13 and cues==["EdgeLeanStart","EdgeBlocked","EdgeRecoilEnd"],id+" single lean")
		break
	check(row.has("key"),id+" denied move observed")
	if not spatial:
		await wait_frames(18)
		check(feedback(hud).is_empty(),id+" held notice expires")
		key(KEY_A,true)
		await wait_frames(5)
		check(feedback(hud)=="此处无法通过。",id+" release rearms feedback")
		key(KEY_A,false)
		level.reset_level()
		await wait_frames(3)
		check(feedback(hud).is_empty(),id+" reset clears blocked notice")
	if id in ["mutsumi_l02","mutsumi_l04","mutsumi_l05"]:
		# One real roll reaches a Surface-only tile on each of these maps.
		key(KEY_W,true)
		await wait_frames(2)
		key(KEY_W,false)
		await wait_frames(28)
		check(level.mover.moves==1 and level.mover.phase=="idle",id+" approach")
	var count := cues.size()
	var first: int = host.events.size() if spatial else 0
	key(KEY_SPACE,true)
	await wait_frames(2)
	key(KEY_SPACE,false)
	await wait_frames(7)
	row.shift_feedback=feedback(hud)
	if spatial:
		check(host.events.size()>first,id+" native shift feedback")
		row.shift_reason=host.events[-1].reason_category
		row.shift_code=host.events[-1].result.rejection_code
		check(not row.shift_feedback.is_empty() and host.presenter.snapshot().phase=="IDLE",id+" distinct shift response")
	else:
		row.shift_reason="accepted" if level.mover.phase=="shift" else level.mover.message
		if id in ["mutsumi_l02","mutsumi_l04","mutsumi_l05"]:
			check("无法切换" in row.shift_feedback,id+" denied shift HUD")
	check(count==cues.size(),id+" Shift never starts edge")
	if row.shift_reason=="MECHANISM_LOCKED":
		check("机关" in row.shift_feedback and row.shift_feedback!=row.get("feedback"),id+" distinct lock")
	await shot(id+"_shift")
	await wait_frames(28)
	if spatial:
		level.reset_level()
		level.set_reduced_motion(true)
		await wait_frames(6)
		var base: Transform3D=actor.transform
		var edge_key := KEY_W if row.key=="W" else KEY_A
		key(edge_key,true)
		await wait_frames(9)
		row.reduced_phase=host.presenter.snapshot().phase
		row.reduced_pose_changed=not base.is_equal_approx(actor.transform)
		row.reduced_feedback=feedback(hud)
		check(row.reduced_phase=="EDGE",id+" reduced mode real edge")
		await shot(id+"_reduced")
		key(edge_key,false)
		await wait_frames(32)
	print(row)

func run() -> void:
	if not out.begins_with("E:/godot/qa/mv63-edge10b-") or not OS.get_user_data_dir().replace("\\","/").begins_with(out.get_base_dir()+"/profile/APPDATA/") or OS.get_cmdline_user_args()!=PackedStringArray(["--shell-save="+SLOT]) or FileAccess.file_exists(SLOT):
		quit(2)
		return
	var catalog = load("res://game/shell/level_catalog.gd").new()
	var store = Store.new(SLOT,catalog.first_id())
	var data = store.defaults()
	data.unlocked = catalog.entries.map(func(item): return item.id)
	if not store.save(data):
		quit(2)
		return
	change_scene_to_file("res://game/shell/game_feel_shell.tscn")
	await scene_changed
	var shell = current_scene
	await wait_frames(12)
	check(shell.store.path==SLOT and catalog.entries.size()==10,"private ten-level catalog")
	for item in catalog.entries:
		shell.start_level(item.id)
		await wait_frames(10)
		root.size=Vector2i(960,720)
		await wait_frames(12)
		check(shell.current_id==item.id and root.size==Vector2i(960,720),item.id+" loaded")
		await sample_level(shell.adapter.level,item.id,item.adapter!="p01")
		shell.show_main_menu()
		await wait_frames(8)
	var file := FileAccess.open(out.path_join("report.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify({"checks":checks,"failures":failures,"frames":frames,"rows":rows,"profile":OS.get_user_data_dir()},"\t"))
	file.close()
	shell.call_deferred("request_quit")
