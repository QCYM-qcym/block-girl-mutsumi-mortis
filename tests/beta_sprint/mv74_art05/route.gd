extends SceneTree
const Detail = preload("res://game/levels/mutsumi/batch_01/levels_3d/plate_detail/plate_detail.gd")
var host
var detail
var path

func _initialize():
	call_deferred("run")

func wait_frames(n):
	for i in n:
		await RenderingServer.frame_post_draw

func shot(tag):
	await wait_frames(3)
	var img = root.get_texture().get_image()
	assert(img.get_size() == Vector2i(960,720))
	assert(img.save_png(path+tag+".png") == OK)
	print(tag,host.mover.cell,host.mover.world,host.graph.door_open)

func route(commands):
	for command in commands:
		match command:
			"s":
				assert(host.mover.shift())
				await wait_frames(30)
			"e":
				host.view.request_rotate_right()
				await wait_frames(32)
			_:
				host.mover.press(1,posmod(int(command=="r")-host.view.current,4))
				host.mover.release(1)
				await wait_frames(23)

func check_state(active):
	assert(host.graph.door_open == active and host.graph.plate_pressed == active)
	for item in detail._rows:
		assert(item.mat.get_shader_parameter("engaged") == active)

func run():
	var out = OS.get_environment("ART05")
	var method = OS.get_environment("METHOD")
	assert(OS.get_user_data_dir().replace("\\","/").begins_with(out+"/profile/APPDATA/"))
	assert(RenderingServer.get_current_rendering_method() == method)
	for id in ["L01","L05"]:
		var level = "batch_01/l01_another_world" if id=="L01" else "batch_02/l05_gate_home"
		host = load("res://game/levels/mutsumi/"+level+".tscn").instantiate()
		root.add_child(host)
		await process_frame
		root.size = Vector2i(960,720)
		host.layout()
		path = out.path_join(method).path_join(id+"_")
		for child in host.get_children():
			if child is Detail:
				detail = child
		assert(detail != null)
		print("Targets ",detail._rows.size())
		await orbit("closed")
		check_state(false)
		await route("suuuuurrre" if id=="L01" else "uusursuurres")
		assert(host.graph.link.active)
		await route("rrr")
		await shot("inner")
		assert(host.mover.cell == host.graph.PLATE)
		check_state(false)
		await route("s")
		await orbit("pressed")
		assert(occluded>0 and clear>0)
		print("pressed occluded ",occluded," clear ",clear)
		occluded=0
		clear=0
		check_state(true)
		await route("r")
		await shot("relocked")
		assert(host.mover.cell == host.graph.BEYOND_GATE)
		check_state(false)
		host.queue_free()
		await process_frame
	print("ARCH_OK")
	quit()

var occluded = 0
var clear = 0

func orbit(tag):
	var original = host.view.current
	for i in 4:
		assert(not host.view.busy and host.view.current == (original+i)%4)
		await shot(tag+str(host.view.current))
		if tag=="pressed":
			var p = host.presenter
			var hidden = p.occlusion.get("0:gate",false)
			for row in p.materials:
				if row.slot=="BG_MEC_SURFACE_GATE_001":
					assert(row.mesh.get_surface_override_material(row.surface)==(row.fade if hidden else row.original))
			if hidden:
				occluded+=1
			else:
				clear+=1
		await route("e")
	assert(host.view.current == original)
