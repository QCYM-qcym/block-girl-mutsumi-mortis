extends SceneTree
const Host=preload("res://experiments/spatial_puzzle_batch_01/host/spatial_lab.gd")
const Finish=preload("res://game/levels/mutsumi/spatial_chapter/visuals/path_finish.gd")
var out:String
func _initialize():
	root.set_flag(Window.FLAG_NO_FOCUS,true)
	root.hide()
	out=OS.get_cmdline_user_args()[0]
	call_deferred("run")
func snap(view:SubViewport,name:String):
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	var pixels=view.get_texture().get_image()
	assert(pixels.get_width()==960)
	assert(pixels.save_png(out.path_join(name+".png"))==OK)
func run():
	var view=SubViewport.new()
	view.size=Vector2i(960,720)
	view.own_world_3d=true
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var host=Host.new()
	view.add_child(host)
	await process_frame
	for id in [&"world_shift_gate_lab",&"orientation_loop_lab",&"face_lock_lab",&"perspective_fork_lab",&"rubik_spatial_puzzle_01"]:
		host.load_map(id)
		await create_timer(0.2).timeout
		var before=host.runtime.get_state().duplicate(true)
		await snap(view,String(id)+"_before")
		var finish=Finish.new()
		host.add_child(finish)
		finish.bind(host)
		await snap(view,String(id)+"_after")
		assert(before==host.runtime.get_state())
		finish.queue_free()
		await process_frame
	host.load_map(&"world_shift_gate_lab")
	await create_timer(0.2).timeout
	for action in [{"kind":0,"face_axis":0},{"kind":1}]:
		var result:Dictionary=host.runtime.request_action(action)
		assert(result.status==0)
		var deadline=Time.get_ticks_msec()+5000
		while not host.runtime.is_idle() and Time.get_ticks_msec()<deadline: await process_frame
		assert(host.runtime.is_idle())
	assert(host.runtime.get_state().player.location.layer==1)
	await snap(view,"inner_gate_before")
	var inner_finish=Finish.new()
	host.add_child(inner_finish)
	inner_finish.bind(host)
	var inner_state=host.runtime.get_state().duplicate(true)
	await snap(view,"inner_gate_after")
	assert(inner_state==host.runtime.get_state())
	host.queue_free()
	await create_timer(0.4).timeout
	view.queue_free()
	await create_timer(0.2).timeout
	print("RENDER_FINISH five maps plus formal Inner Shift, twelve real GPU frames PASS; renderer=",RenderingServer.get_current_rendering_method())
	quit()
