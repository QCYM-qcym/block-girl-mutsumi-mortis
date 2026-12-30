extends SceneTree

var folder := OS.get_environment("IRIS_STRESS")
var shell
var view
var iris
var retired := []
var closing := false

func _initialize():
	call_deferred("run")

func switch():
	shell.view.world_buttons[1-view._layer].pressed.emit()

func track():
	if iris._thread: retired.append(weakref(iris._thread))
	if iris._finish:
		assert(iris._mesh.get_active_material(iris._surface)==iris._finish)
		assert(iris._source.resource_name==iris.FACE[view._layer])
		assert(iris._source.albedo_texture!=iris._finish.albedo_texture)
		retired.append(weakref(iris._finish))
		retired.append(weakref(iris._finish.albedo_texture))

func settle():
	for n in 100:
		await RenderingServer.frame_post_draw
		if iris._finish: return
	assert(false,"timeout")

func capture(hold=false):
	track()
	switch()
	assert(iris._thread and view._reduced)
	var tag=str(view._layer)+("_hold" if hold else "")
	if hold: iris.set_process(false)
	var first
	var raw
	var current
	var start=Time.get_ticks_usec()
	for n in 100:
		await RenderingServer.frame_post_draw
		if n==0:
			print("first ",tag," finish ",iris._finish!=null)
			first=root.get_texture().get_image()
			raw=view._viewport.get_texture().get_image()
			if hold: iris.set_process(true)
		if iris._finish and n>=3:
			print("capture ",tag," frames ",n+1," us ",Time.get_ticks_usec()-start)
			current=root.get_texture().get_image()
			break
	assert(current!=null)
	var final_view=view._viewport.get_texture().get_image()
	for row in [["initial",first],["final",current],["raw",raw],["settled",final_view]]:
		assert(row[1].save_png(folder.path_join(tag+"_"+row[0]+".png"))==OK)

func measure(enabled):
	if not enabled:
		track()
		iris.unbind()
	else:
		iris.bind(view)
		await settle()
	for n in 6: await RenderingServer.frame_post_draw
	for cadence in [1,12]:
		for n in 8:
			if enabled: track()
			var t=Time.get_ticks_usec()
			switch()
			var cpu=Time.get_ticks_usec()-t
			var intervals=[]
			var last=t
			var ready=0
			for f in cadence:
				await RenderingServer.frame_post_draw
				var now=Time.get_ticks_usec()
				intervals.append(now-last)
				last=now
				if iris._finish and ready==0: ready=f+1
			print("MEASURE ",JSON.stringify([enabled,cadence,view._layer,cpu,intervals,ready]))
			if enabled and cadence==12: await settle()

func run():
	assert(folder.begins_with("E:/godot/qa/mv75-art005-"))
	assert(OS.get_user_data_dir().replace(String.chr(92),"/").begins_with(folder.get_base_dir()+"/profile/APPDATA/"))
	assert(RenderingServer.get_current_rendering_method()==folder.get_file())
	shell=load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path="user://"+folder.get_file()+".json"
	root.add_child(shell)
	view=shell.view.backdrop
	iris=view.get_node("MenuIris")
	var opts=shell.game_feel.options.duplicate()
	opts.reduced_motion=true
	shell.game_feel._route_options(opts)
	var cold=[]
	for i in 20:
		await RenderingServer.frame_post_draw
		cold.append(view._viewport.get_texture().get_image())
		print("cold ",i," ",iris._finish!=null)
		if iris._finish: break
	assert(iris._finish)
	assert(cold.front().save_png(folder.path_join("cold_initial.png"))==OK)
	assert(cold.back().save_png(folder.path_join("cold_final.png"))==OK)
	cold.clear()
	await settle()
	for n in 10: await RenderingServer.frame_post_draw
	print("size ",root.size," viewport ",view._viewport.size)
	await capture()
	await capture()
	await capture(true)
	await capture(true)
	for enabled in [true,false,false,true]: await measure(enabled)
	for i in 12:
		track()
		switch()
		assert(iris._thread)
	track()
	shell.start_level(shell.catalog.first_id())
	for n in 30: await RenderingServer.frame_post_draw
	assert(shell.state==shell.State.PLAYING and not view.visible and iris._finish)
	shell.show_main_menu()
	for n in 8: await RenderingServer.frame_post_draw
	await settle()
	track()
	iris.unbind()
	iris.bind(view)
	track()
	enter_with_worker()
	for n in 30: await RenderingServer.frame_post_draw
	assert(shell.state==shell.State.PLAYING and not view.visible and iris._finish!=null)
	assert(not iris._thread)
	var private_mat=iris._finish
	for m in shell.adapter.level.find_children("*","MeshInstance3D",true,false):
		if m.mesh:
			for i in m.mesh.get_surface_count():
				var mat=m.get_active_material(i)
				assert(mat!=private_mat)
				if mat is BaseMaterial3D: assert(mat.albedo_texture!=private_mat.albedo_texture)
	private_mat=null
	assert(root.get_texture().get_image().save_png(folder.path_join("level.png"))==OK)
	shell.show_main_menu()
	for n in 8: await RenderingServer.frame_post_draw
	assert(view.visible and iris._finish)
	track()
	shell.view.world_buttons[1-view._layer].pressed.emit()
	for n in 8: await RenderingServer.frame_post_draw
	for ref in retired: assert(ref.get_ref()==null)
	print("retired ",retired.size()," level_return OK")
	await settle()
	view._character.child_entered_tree.connect(close_during_attach,CONNECT_ONE_SHOT)
	switch()
	assert(closing)

func enter_with_worker():
	assert(iris._thread)
	print("ENTRY alive ",iris._thread.is_alive())
	shell.start_level(shell.catalog.first_id())

func close_during_attach(_model):
	assert(iris._thread)
	print("CLOSE alive ",iris._thread.is_alive())
	shell.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	assert(shell._quit_requested)
	closing=true

func _finalize():
	if closing: print("AUDIT_DONE")
