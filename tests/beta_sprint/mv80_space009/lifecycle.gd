extends "res://tests/beta_sprint/mv79_space009/check.gd"
func shot(level,name:String):
	var atmosphere=level.get_node("world_atmosphere")
	atmosphere.set_dynamic_enabled(false);atmosphere._material.set_shader_parameter("phase",0.0)
	for i in 12:await process_frame
	await RenderingServer.frame_post_draw
	var file:=name+".png"
	check(root.get_texture().get_image().save_png(out.path_join(file))==OK,"lifecycle screenshot")
	frames.append({"file":file,"sha256":FileAccess.get_sha256(out.path_join(file))})
func make_level():
	var level=Level.new();level.map_id="face_lock_lab"
	# This node is owned by this test level, never by a project singleton.
	var lighting:=WorldEnvironment.new();lighting.name="TestExplicitEnvironment"
	lighting.environment=Environment.new();level.add_child(lighting)
	root.add_child(level)
	await process_frame;await settle(level.host)
	check(level.host.get_world_3d().environment==lighting.environment,"owned environment active")
	return level
func run():
	check(OS.get_user_data_dir().replace("\\","/").begins_with(out+"/profile/"),"private profile")
	root.size=Vector2i(960,720);root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED;root.content_scale_size=Vector2i.ZERO
	var level=await make_level()
	await action(level.host,{"kind":9,"camera_quadrant":3})
	await shot(level,"cold")
	var initial=level.host.runtime.get_state().duplicate(true)
	var camera_pose:Transform3D=level.host.camera.transform
	var environment:Environment=level.host.get_world_3d().environment
	await action(level.host,{"kind":9,"camera_quadrant":0})
	for label in Maps.witnesses("face_lock_lab"):
		if not str(label).begins_with("solution"):continue
		for a in Maps.witnesses("face_lock_lab")[label]:await action(level.host,a)
		break
	check(Goal.is_goal(level.host.runtime.get_level(),level.host.runtime.get_state()).is_goal,"native witness goal")
	check(level.host.get_world_3d().environment==environment,"world shift keeps owned environment")
	await shot(level,"inner_goal")
	level.reset_level();await settle(level.host)
	await action(level.host,{"kind":9,"camera_quadrant":3})
	check(level.host.runtime.get_state()==initial,"Reset restores authoritative state")
	check(level.host.camera.transform.is_equal_approx(camera_pose),"Reset restores camera")
	check(level.host.get_world_3d().environment==environment,"Reset keeps owned environment")
	await shot(level,"reset")
	check(frames[0].sha256==frames[-1].sha256,"Reset picture exact")
	var world:World3D=level.host.get_world_3d()
	level.queue_free()
	for i in 6:await process_frame
	check(world.environment==null,"environment released with level")
	var prior=preload("res://game/levels/mutsumi/batch_01/l01_3d/presenter.gd").new()
	root.add_child(prior);prior._build_lighting()
	for i in 12:await process_frame
	await RenderingServer.frame_post_draw
	prior.queue_free()
	for i in 12:await process_frame
	level=await make_level()
	await action(level.host,{"kind":9,"camera_quadrant":3})
	await shot(level,"after_chapter_one_lighting")
	check(frames[0].sha256==frames[-1].sha256,"cold and warm entry pictures exact")
	check(level.host.host_issues.is_empty(),"host clean")
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"frames":frames,"human_qa":"NOT_RUN"}))
	quit(0 if failures.is_empty() else 1)
