extends "res://tests/beta_sprint/spatial_formal/shell_lifecycle.gd"
var baseline:=OS.get_environment("MV38_BASELINE")=="1"
var framing
var rows: Array=[]
func bounds(node: Node3D,camera: Camera3D) -> Rect2:
	var rect:=Rect2()
	var first:=true
	for mesh in node.find_children("*","MeshInstance3D",true,false):
		if mesh.mesh==null or not mesh.is_visible_in_tree(): continue
		for i in 8:
			var point: Vector2=camera.unproject_position(mesh.global_transform*mesh.get_aabb().get_endpoint(i))
			rect=Rect2(point,Vector2.ZERO) if first else rect.expand(point)
			first=false
	return rect
func wait_frames() -> void:
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
func sample(size: Vector2i) -> void:
	root.size=size
	await wait_frames()
	var p=game.presenter
	var before=[game.mover.cell,game.mover.world,game.mover.orientation.key(),game.view.current]
	var actor_pose: Transform3D=p.actor.transform
	var safe:=Rect2(shell.view._panel.get_global_rect().end.x+20,20,size.x-shell.view._panel.get_global_rect().end.x-40,size.y-40)
	var rect:=bounds(p.actor,p.camera).merge(bounds(p.mechanisms[0].exit,p.camera))
	check(safe.grow(1).encloses(rect),"actor and exit clear sidebar "+str(size))
	check(p.camera.basis.is_equal_approx(framing.original_basis() if not baseline else p.camera.basis),"native camera basis preserved")
	var pose: Transform3D=p.camera.transform
	var zoom: float=p.camera.size
	var phase: float=game._scenery._phase
	await wait_frames()
	check(p.camera.transform.is_equal_approx(pose) and is_equal_approx(p.camera.size,zoom),"no accumulated drift")
	check(before==[game.mover.cell,game.mover.world,game.mover.orientation.key(),game.view.current] and p.actor.transform==actor_pose,"no actor or gameplay mutation")
	if not baseline:
		var plane: MeshInstance3D=game._scenery._plane
		var cover:=Rect2()
		for i in 8:
			var point: Vector2=p.camera.unproject_position(plane.global_transform*plane.get_aabb().get_endpoint(i))
			cover=Rect2(point,Vector2.ZERO) if i==0 else cover.expand(point)
		check(cover.encloses(Rect2(Vector2.ZERO,Vector2(size))),"backdrop covers viewport after result pan")
		check(is_equal_approx(phase,game._scenery._phase),"background phase stays paused")
	check(root.get_visible_rect().size==Vector2(size),"actual viewport size")
	var name:="L03_south_%dx%d"%[size.x,size.y]
	check(root.get_texture().get_image().save_png(evidence.path_join(name+".png"))==OK,"capture")
	rows.append({"name":name,"safe":str(safe),"bounds":str(rect),"camera":str(p.camera.transform),"size":zoom})
func run() -> void:
	evidence=OS.get_environment("MV38_SPACE009_EVIDENCE")
	shell=load("res://game/shell/game_feel_shell.tscn").instantiate()
	shell.save_path="user://mv38_space009/fresh.json"
	root.add_child(shell)
	await process_frame
	if not baseline:
		framing=load("res://game/levels/mutsumi/batch_01/levels_3d/result_framing.gd").new()
		shell.add_child(framing)
		framing.bind(shell)
	await action("new")
	for index in 3:
		game=shell.adapter.level
		var initial: Transform3D=game.presenter.camera.transform
		await wait_frames()
		check(game.presenter.camera.transform.is_equal_approx(initial),"inert during gameplay")
		if index==0: await route_l01("normal")
		elif index==1: await route_l02("normal")
		else: await route_l03("alternate_views")
		await wait_frames()
		check(shell.state==shell.State.LEVEL_COMPLETE and game.graph.complete,"native Goal")
		if index<2: await action("next")
	for size in [Vector2i(960,720),Vector2i(1280,720),Vector2i(1920,1080),Vector2i(960,720)]: await sample(size)
	if not baseline:
		var fitted: Transform3D=game.presenter.camera.transform
		framing.bind(shell)
		await wait_frames()
		check(fitted.is_equal_approx(game.presenter.camera.transform),"idempotent bind")
		var native: Transform3D=framing.original_transform()
		framing.bind(null)
		check(game.presenter.camera.transform.is_equal_approx(native),"unbind restores captured camera")
		framing.bind(shell)
		await wait_frames()
		await action("replay")
		await wait_frames()
		check(not game.graph.complete and shell.state==shell.State.PLAYING,"replay restored gameplay")
		check(not framing.is_active(),"result framing disengages on replay")
		var replay: Transform3D=game.presenter.camera.transform
		await wait_frames()
		check(replay.is_equal_approx(game.presenter.camera.transform),"replay camera not clobbered")
	FileAccess.open(evidence.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"rows":rows,"renderer":RenderingServer.get_current_rendering_method(),"human_qa":"NOT_RUN"},"\t"))
	quit(0 if failures.is_empty() else 1)
