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
	check(OS.get_user_data_dir().replace("\\","/").begins_with(out+"/profile/"),"private profile")
	root.size=Vector2i(960,720)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size=Vector2i.ZERO
	for id in Maps.ids():
		print("MAP ",id)
		var level=Level.new();level.map_id=id;root.add_child(level)
		await process_frame
		await settle(level.host)
		await capture(level,"spawn")
		var seen:Dictionary={0:true}
		for label in Maps.witnesses(id):
			if not str(label).begins_with("solution"):continue
			for a in Maps.witnesses(id)[label]:
				await action(level.host,a)
				var world:int=level.host.runtime.get_state().player.location.layer
				if not seen.has(world):seen[world]=true;await capture(level,"shift")
			check(Goal.is_goal(level.host.runtime.get_level(),level.host.runtime.get_state()).is_goal,"witness goal")
			await capture(level,"goal")
			break
		check(level.host.host_issues.is_empty(),"host clean")
		level.queue_free();await process_frame
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"frames":frames,"renderer":RenderingServer.get_current_rendering_method(),"human_qa":"NOT_RUN"}))
	quit(0 if failures.is_empty() else 1)
