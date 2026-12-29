extends SceneTree
var evidence := OS.get_environment("MV31_SPACE009_EVIDENCE")
var checks := 0
var failures: Array = []
var rows: Array = []
const SCENES = ["res://game/levels/mutsumi/batch_01/l01_another_world.tscn","res://game/levels/mutsumi/batch_01/l02_between_shores.tscn","res://game/levels/mutsumi/batch_01/l03_lines_meet.tscn","res://game/levels/mutsumi/batch_02/l04_borrowed_path.tscn","res://game/levels/mutsumi/batch_02/l05_gate_home.tscn"]
func _initialize() -> void: call_deferred("run")
func check(value: bool,label: String) -> void:
	checks += 1
	if not value: failures.append(label)
func actor_rect(p) -> Rect2:
	var bounds := Rect2()
	var first := true
	for mesh in p.actor.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh == null or not mesh.is_visible_in_tree(): continue
		for i in 8:
			var pixel: Vector2 = p.camera.unproject_position(mesh.global_transform*mesh.get_aabb().get_endpoint(i))
			bounds = Rect2(pixel,Vector2.ZERO) if first else bounds.expand(pixel)
			first = false
	return bounds
func sample(level,index: int,size: Vector2i) -> void:
	var p = level.presenter
	var hud = level.approved_hud
	var rect := actor_rect(p)
	var header: Rect2 = hud._header
	var bottom: float = minf(hud._strip.position.y,hud.footer.position.y)
	var safe := Rect2(12,header.end.y+10,size.x-24,bottom-header.end.y-20)
	var name := "L%d_%dx%d_w%d_q%d"%[index+1,size.x,size.y,level.mover.world,level.view.current]
	check(safe.encloses(rect),name+" actor clears HUD")
	check(Vector2(p.get_viewport().size)==Vector2(size),name+" actual viewport size")
	var before: Array = [level.mover.cell,level.mover.world,level.mover.orientation.key()]
	var positions: Array = []
	for cell in level.graph.nodes: positions.append(p.displayed_position(Vector2(cell),level.graph.nodes[cell]))
	var camera_size: float = p.camera.size
	for frame in 3: await process_frame
	check(is_equal_approx(camera_size,p.camera.size),name+" stable camera")
	check(before==[level.mover.cell,level.mover.world,level.mover.orientation.key()],name+" no movement state mutation")
	var after: Array = []
	for cell in level.graph.nodes: after.append(p.displayed_position(Vector2(cell),level.graph.nodes[cell]))
	check(positions==after,name+" input/display geometry unchanged")
	var span := Rect2()
	var first := true
	for cell in level.graph.nodes:
		for x in [-0.75,0.75]:
			for y in [0.0,1.5]:
				for z in [-0.75,0.75]:
					var position: Vector3 = p.displayed_position(Vector2(cell),level.graph.nodes[cell])+Vector3(x,y,z)
					var point: Vector2 = p.camera.unproject_position(position)
					span = Rect2(point,Vector2.ZERO) if first else span.expand(point)
					first = false
	check(safe.grow(2).encloses(span),name+" all route cube envelopes clear HUD")
	var framed := span
	for row in p.assets:
		for mesh in row.node.find_children("*","MeshInstance3D",true,false):
			if mesh.mesh == null: continue
			for corner in 8:
				framed = framed.expand(p.camera.unproject_position(mesh.global_transform*mesh.get_aabb().get_endpoint(corner)))
	check(safe.grow(2).encloses(framed),name+" scenery clears HUD")
	# An occupied axis must reach the safety margin: do not fix overlap with
	# arbitrary extra zoom-out. Evaluate screen pixels, not the fit formula.
	check(maxf(framed.size.x/safe.size.x,framed.size.y/safe.size.y)>0.98,name+" uses available safe area")
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image.save_png(evidence.path_join(name+".png"))==OK,name+" real capture")
	rows.append({"name":name,"size":str(size),"world":level.mover.world,"view":level.view.current,"camera_size":camera_size,"actor":str(rect),"safe":str(safe),"route_span":str(span),"framed_bounds":str(framed)})
func run() -> void:
	check(DisplayServer.get_name()!="headless","graphical")
	for index in SCENES.size():
		var level = load(SCENES[index]).instantiate()
		root.add_child(level)
		level.controls.set_process_input(false)
		level.controls.set_process_unhandled_key_input(false)
		for world in 2:
			if world != level.mover.world:
				check(level.mover.shift(),"native shift accepted")
				var deadline := Time.get_ticks_msec()+5000
				while (level.mover.phase != "idle" or level.presenter.shift_active) and Time.get_ticks_msec()<deadline: await process_frame
				check(level.mover.world==world,"shift naturally completed")
			for size in [Vector2i(960,720),Vector2i(1280,720),Vector2i(1920,1080)]:
				root.size = size
				for frame in 8: await process_frame
				for quadrant in 4:
					while level.view.current != quadrant:
						check(level.view.request_rotate_right(),"native camera request")
						var deadline := Time.get_ticks_msec()+5000
						while level.view.busy and Time.get_ticks_msec()<deadline: await process_frame
						if level.view.busy: check(false,"camera timeout"); break
					for frame in 5: await process_frame
					await sample(level,index,size)
		level.free()
		await process_frame
	FileAccess.open(evidence.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"rows":rows,"engine":Engine.get_version_info(),"renderer":RenderingServer.get_current_rendering_method(),"human_qa":"NOT_RUN"},"\t"))
	quit(0 if failures.is_empty() else 1)
