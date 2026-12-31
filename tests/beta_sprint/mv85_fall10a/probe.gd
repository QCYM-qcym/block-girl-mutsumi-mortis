extends "res://tests/beta_sprint/mv84_fall10a/probe.gd"
## Reuse 10A's marker and platform bounds checks with actual viewport events.
const View = preload("res://foundation/game_feel/view_contract.gd")
var stops := []

func press(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.physical_keycode = code
		event.keycode = code
		event.pressed = down
		root.push_input(event,true)

func run() -> void:
	for id in [&"perspective_fork_lab",&"rubik_spatial_puzzle_01"]:
		for reduced in [false,true]:
			await exercise(id,reduced)
	for i in 10: await process_frame
	var report := {"checks":checks,"failures":failures,"turns":summary,"stops":stops,"frames":rows,"profile":OS.get_user_data_dir(),"viewport":str(root.get_visible_rect().size),"output":str(root.size)}
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report))
	print("checks ",checks," failures ",failures.slice(0,8)," frames ",rows.size()," turns ",summary.size()," stops ",stops.size())
	quit(0 if failures.is_empty() else 1)

func capture(tag: String) -> void:
	check(root.get_texture().get_image().save_png(out.path_join(tag+".png"))==OK,tag+" capture")

func exercise(id: StringName,reduced: bool) -> void:
	var level = Level.new()
	level.map_id = id
	root.add_child(level)
	level.set_reduced_motion(reduced)
	var h = level.host
	h.audio_bridge.close()
	var tag := ("04" if id==&"perspective_fork_lab" else "05")+("R" if reduced else "N")
	for i in 5: await RenderingServer.frame_post_draw
	var original: Transform3D = h.camera.transform
	var size0: float = h.camera.size
	var state: Dictionary = h.runtime.get_state()
	var actions: Array = Maps.witnesses(id).solution_south
	for action in actions.slice(0,3 if id==&"perspective_fork_lab" else 8):
		var count: int = h.runtime.get_commit_count()
		if action.kind == 9: press(KEY_E)
		else: h.runtime.request_action(action)
		for i in 120:
			await RenderingServer.frame_post_draw
			if h.runtime.is_idle() and h.presenter.snapshot().phase=="IDLE": break
		check(h.runtime.get_commit_count()==count+1,tag+" approach")
		if action.kind==1:
			for i in 24: await RenderingServer.frame_post_draw
	check(h.runtime.get_state().camera_quadrant==2,tag+" at south ledge")
	for code in [KEY_E,KEY_E,KEY_Q,KEY_E,KEY_E,KEY_E,KEY_Q,KEY_Q]:
		await turn(level,tag,code)
	# Now north. Interrupt the reverse Q halfway, then immediately try again.
	var north: Transform3D = h.camera.transform
	var north_size: float = h.camera.size
	var commits: int = h.runtime.get_commit_count()
	press(KEY_Q)
	for i in 7: await RenderingServer.frame_post_draw
	check(not h._camera_motion.is_empty(),tag+" active before cancel")
	h.runtime.interrupt("CANCEL")
	await RenderingServer.frame_post_draw
	check(h._camera_motion.is_empty() and h.camera.transform.is_equal_approx(north) and is_equal_approx(h.camera.size,north_size) and h.runtime.get_commit_count()==commits,tag+" cancel restore")
	stops.append([tag,"cancel",str(h.camera.transform),h.camera.size])
	await turn(level,tag,KEY_Q)
	press(KEY_E)
	for i in 7: await RenderingServer.frame_post_draw
	var frozen: Transform3D = h.camera.transform
	var frozen_size: float = h.camera.size
	level.set_level_paused(true)
	press(KEY_Q)
	for i in 4: await RenderingServer.frame_post_draw
	check(h.camera.transform.is_equal_approx(frozen) and is_equal_approx(h.camera.size,frozen_size),tag+" freeze")
	level.set_level_paused(false)
	press(KEY_R)
	for i in 22:
		await RenderingServer.frame_post_draw
		check(h._camera_motion.is_empty() and h.camera.transform.is_equal_approx(original) and is_equal_approx(h.camera.size,size0) and h.runtime.get_state()==state,tag+" reset frame "+str(i))
	capture(tag+"_reset")
	stops.append([tag,"reset",str(h.camera.transform),h.camera.size])
	await turn(level,tag,KEY_Q)
	level.free()
	await process_frame

func turn(level: Node,tag: String,code: Key) -> void:
	var h = level.host
	var start: int = h.runtime.get_state().camera_quadrant
	var goal := posmod(start+(1 if code==KEY_E else -1),4)
	var label := tag+"_"+str(summary.size())+"_"+str(start)+str(goal)
	var count: int = h.runtime.get_commit_count()
	var first := sample(h)
	var before := first
	press(code)
	check(not h._camera_motion.is_empty(),label+" started")
	var minimum: float = first.size
	var peak := 0.0
	for frame in range(1,35):
		await RenderingServer.frame_post_draw
		var now := sample(h)
		minimum = minf(minimum,now.size)
		peak = maxf(peak,now.pixel.distance_to(before.pixel))
		rows.append([label,frame,now.size,now.pixel.x,now.pixel.y])
		check(first.pos==now.pos,label+" fixed actor")
		var prior := failures.size()
		inspect(level,label+"_"+str(frame))
		if failures.size()>prior or (frame==7 and start+goal==3):
			capture(label+"_"+str(frame))
		if frame==4:
			press(KEY_Q if code==KEY_E else KEY_E)
			press(code)
		before = now
		if h.runtime.is_idle(): break
	check(h._camera_motion.is_empty() and h.runtime.get_commit_count()==count+1 and h.runtime.get_state().camera_quadrant==goal and h.camera.basis.is_equal_approx(View.basis(goal)),label+" one commit")
	if start+goal==3: check(minimum>=minf(first.size,h.camera.size)-0.001,label+" no zoom overshoot")
	summary.append([label,first.size,minimum,h.camera.size,peak])
