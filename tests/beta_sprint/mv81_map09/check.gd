extends SceneTree
const Level=preload("res://game/levels/mutsumi/spatial_chapter/spatial_level.gd")
const Maps=preload("res://experiments/spatial_puzzle_batch_01/maps/map_factory.gd")
const Goal=preload("res://foundation/rules/goal_evaluator.gd")
var out:=OS.get_environment("MV79_SPACE009")
var checks:=0
var failures:Array=[]
var frames:Array=[]
func _initialize():call_deferred("run")
func check(ok:bool,label:String):
	checks+=1
	if not ok:failures.append(label);printerr("FAIL: ",label)
func settle(h):
	var deadline:=Time.get_ticks_msec()+8000
	while not h.runtime.is_idle() or h.presenter.snapshot().phase!="IDLE" or not h._camera_motion.is_empty() or not h._shift_identity.is_empty():
		await process_frame
		if Time.get_ticks_msec()>deadline:check(false,"timeout");break
	for i in 30:await process_frame
func action(h,a):
	check(h.runtime.request_action(a).status==0,"native action accepted")
	await settle(h)
func capture(level,stage):
	var h=level.host
	var before:Dictionary=h.runtime.get_state().duplicate(true)
	var baked:Dictionary=h.runtime.get_level().duplicate(true)
	for q in 4:
		if h.runtime.get_state().camera_quadrant!=q:await action(h,{"kind":9,"camera_quadrant":q})
		await settle(h)
		check_layout(level)
		await RenderingServer.frame_post_draw
		var state:Dictionary=h.runtime.get_state().duplicate(true)
		var file:="%s_%s_w%d_q%d.png"%[level.map_id,stage,state.player.location.layer,q]
		check(root.get_texture().get_image().save_png(out.path_join(file))==OK,"screenshot")
		var blocks:Array=[]
		for b in h.geometry_root.get_children():
			if b is MeshInstance3D:
				blocks.append({"cube":str(b.get_meta("cube_id","")),"visible":b.is_visible_in_tree(),"role":b.get_meta("presentation_role",""),"pixel":str(h.camera.unproject_position(b.global_position))})
		frames.append({"file":file,"sha256":FileAccess.get_sha256(out.path_join(file)),"map":str(level.map_id),"stage":stage,"world":state.player.location.layer,"q":q,"blocks":blocks,"camera_size":h.camera.size})
		check(h.runtime.get_state()==state and h.runtime.get_level()==baked,"observation read only")
	if h.runtime.get_state().camera_quadrant!=before.camera_quadrant:await action(h,{"kind":9,"camera_quadrant":before.camera_quadrant})
	check(h.runtime.get_state()==before,"restore view")
func run():
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size=Vector2i.ZERO
	var shell=load("res://game/shell/game_feel_shell.tscn").instantiate()
	shell.save_path="user://mv81_fixture.json"
	root.add_child(shell)
	await process_frame
	for size in [Vector2i(960,720),Vector2i(1280,720),Vector2i(1600,900)]:
		root.size=size
		for id in [&"face_lock_lab", &"rubik_spatial_puzzle_01"]:
			var catalog_id="spatial_"+str(id)
			# Test-only unlock fixture in isolated profile; no production save touched.
			if not shell.progress.unlocked.has(catalog_id):shell.progress.unlocked.append(catalog_id)
			shell.start_level(catalog_id)
			await process_frame
			var level=shell.adapter.level
			await settle(level.host)
			await capture(level,"spawn_%d"%size.x)
			var layout=level.get_node("marker_layout")
			var labels:Array=[]
			for entry in layout._originals.values():
				var label=entry.ref.get_ref()
				if label.get_parent().get_meta("kind","")=="SHIFT_GATE":
					labels.append([label,entry.position,label.get_parent().position])
					check(is_equal_approx(label.position.y,0.45),"lowered label")
			layout.bind(null)
			for row in labels:check(row[0].position==row[1] and row[0].get_parent().position==row[2],"restore position and preserve anchor")
			layout.bind(level.host)
			level.reset_level()
			await settle(level.host)
			await capture(level,"reset_%d"%size.x)
			for label in Maps.witnesses(id):
				if not str(label).begins_with("solution"):continue
				for a in Maps.witnesses(id)[label]:
					await action(level.host,a)
					if level.host.runtime.get_state().player.location.layer==1:
						if not level.host.runtime.is_paused(): await capture(level,"inner_%d"%size.x)
						else: check(shell.state==shell.State.LEVEL_COMPLETE,"S03 completion pauses camera legally")
						break
				break
			shell.show_main_menu()
			await process_frame
	shell.queue_free()
	await create_timer(0.5).timeout
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"frames":frames}))
	quit(0 if failures.is_empty() else 1)

func overlaps(layout,h):
	var boxes:Array=[]
	var score:=0
	for entry in layout._originals.values():
		var label=entry.ref.get_ref()
		if not is_instance_valid(label) or not label.is_visible_in_tree():continue
		var box=layout._label_rect(label,h.camera,label.offset,layout._pixel_scale(label,h.camera))
		if box.intersects(layout._actor_bounds(h.actor,h.camera)):score+=1
		for other in boxes:
			if box.intersects(other):score+=1
		boxes.append(box)
	return score
func check_layout(level):
	var layout=level.get_node("marker_layout")
	var labels:Array=[]
	for entry in layout._originals.values():
		var label=entry.ref.get_ref()
		if label.get_parent().get_meta("kind","")=="SHIFT_GATE":labels.append([label,label.position,entry.position])
	for row in labels:row[0].position=row[2]
	layout._invalidate_layout();layout.layout_markers()
	var before=overlaps(layout,level.host)
	for row in labels:row[0].position=row[1]
	layout._invalidate_layout();layout.layout_markers()
	check(overlaps(layout,level.host)<=before,"no added actor or label overlap versus original height")
