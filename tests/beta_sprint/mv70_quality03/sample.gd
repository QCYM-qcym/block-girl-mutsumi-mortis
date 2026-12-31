extends "res://tests/beta_sprint/spatial_formal/shell_lifecycle.gd"

const SMALL := Vector2i(900,700)
const WIDE := Vector2i(1920,1080)
var rows := []
var controls := {}
var mode := OS.get_environment("MV70")

func frames(n):
	for i in n: await RenderingServer.frame_post_draw

func sample(label, index, quadrant, result=false):
	await frames(24)
	game = shell.adapter.level
	var cam = game.presenter.camera
	var framing = shell.result_framing
	check(shell.current_id == expected[index] and game.view.current == quadrant, label+" level/view")
	check(shell.state == (shell.State.LEVEL_COMPLETE if result else shell.State.PLAYING), label+" state")
	check(framing.is_active() == result and game.graph.complete == result, label+" framing lifetime")
	check(root.size == SMALL and cam.get_viewport().get_visible_rect().size == Vector2(SMALL), label+" viewport")
	var pose = cam.global_transform
	var ref = str(index)+"_"+str(quadrant)
	var delta = 0.0
	var offset = 0.0
	if result:
		delta = cam.size - framing._native_size
		check(delta > 0.01, label+" exercised result zoom")
	else:
		check(game.mover.cell == game.content.spawn and game.can_process(), label+" live spawn")
		if not controls.has(ref):
			controls[ref] = [cam.size,pose]
		var base = controls[ref]
		delta = cam.size - base[0]
		offset = pose.origin.distance_to(base[1].origin)
		check(abs(delta)<0.0001 and offset<0.0001 and pose.basis.is_equal_approx(base[1].basis), label+" native camera")
	var path = evidence.path_join(label+".png")
	var image = root.get_texture().get_image()
	var err = image.save_png(path)
	check(err == OK and image.get_size()==SMALL,label+" image")
	rows.append({"label":label,"id":shell.current_id,"q":game.view.current,"result":result,"size":cam.size,
		"delta":delta,"offset":offset,"pose":str(pose),"sha":FileAccess.get_sha256(path)})
	print(label, " ",cam.size," ",delta," ",offset)

func orbit(label):
	await sample(label,2,0)
	for q in [1,2,3,0]:
		await tap(KEY_E)
		await sample(label+"_E"+str(q),2,q)
	await tap(KEY_Q)
	await sample(label+"_Q",2,3)
	await tap(KEY_E)
	await sample(label+"_return",2,0)

func finish_wide(label):
	root.size = WIDE
	await frames(30)
	await route_l03("alternate_views")
	await frames(36)
	check(root.size == WIDE and shell.result_framing.is_active(), label+" wide result")
	if mode=="stepped":
		for size in [Vector2i(1280,720),Vector2i(960,720)]:
			root.size = size
			await frames(24)
	root.size = SMALL
	await sample(label,2,2,true)

var recovery := {}

func observe_frame(label):
	var cam = shell.adapter.level.presenter.camera
	var ref = controls["2_0"]
	var trace = recovery[label]
	trace.append([cam.size,cam.global_transform.origin.distance_to(ref[1].origin),shell.result_framing.is_active()])
	check(not shell.result_framing.is_active() and shell.state == shell.State.PLAYING, label+" result detached")
	check(abs(cam.size-ref[0])<0.0001 and cam.global_transform.is_equal_approx(ref[1]), label+" native frame "+str(trace.size()))
	if trace.size()==1:
		var err = root.get_texture().get_image().save_png(evidence.path_join(label+"_first.png"))
		check(err == OK, label+" first image")

func restore_action(id):
	recovery[id] = []
	var observer = observe_frame.bind(id)
	RenderingServer.frame_post_draw.connect(observer)
	await action(id)
	await frames(12)
	RenderingServer.frame_post_draw.disconnect(observer)
	check(recovery[id].size()>=12, id+" captured restore")

func run():
	evidence = OS.get_environment("ART05")
	assert(evidence.begins_with("E:/godot/qa/mv70-quality03-"))
	assert(OS.get_user_data_dir().replace("\\","/").begins_with(evidence.get_base_dir()+"/profile/APPDATA/"))
	save_path = "user://mv70_quality03/fresh.json"
	assert(not FileAccess.file_exists(save_path))
	shell = load(ProjectSettings.get_setting("application/run/main_scene")).instantiate()
	shell.save_path = save_path
	root.add_child(shell)
	shell.adapter.completed.connect(observe_completion)
	await frames(12)
	root.size = SMALL
	await frames(18)
	await action("new")
	for i in 2:
		await frames(25)
		game = shell.adapter.level
		if i == 0: await route_l01("normal")
		else: await route_l02("normal")
		await frames(30)
		await action("next")
	await orbit("control")
	await finish_wide("result1")
	await restore_action("replay")
	await orbit("replay")
	await move(Vector2i.RIGHT)
	check(game.mover.cell != game.content.spawn, "replay accepts movement")
	await tap(KEY_Q)
	await tap(KEY_ESCAPE)
	await restore_action("reset")
	await sample("reset",2,0)
	await finish_wide("result2")
	await action("main")
	await frames(12)
	check(shell.adapter.level==null and not shell.result_framing.is_active(),"menu detached")
	await action("select")
	await action("level:"+expected[2])
	await orbit("reenter")
	await finish_wide("result3")
	await action("next")
	await sample("next",3,0)
	await tap(KEY_ESCAPE)
	await action("main")
	await action("select")
	await action("level:"+expected[3])
	await sample("fresh_L04",3,0)
	check(completions.size()==5 and shell.store.load_save().completed==expected.slice(0,3),"earned progress")
	for item in completions: check(item.real_goal,"actual goal")
	var report = {"recovery":recovery,"rows":rows,"checks":checks,"failures":failures,"goals":completions,
		"pid":OS.get_process_id(),"driver":RenderingServer.get_current_rendering_driver_name(),
		"method":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),"user_dir":OS.get_user_data_dir()}
	FileAccess.open(evidence.path_join("shots.json"),FileAccess.WRITE).store_string(JSON.stringify(report))
	print("AUDIT_DONE")
	shell.call_deferred("request_quit")
