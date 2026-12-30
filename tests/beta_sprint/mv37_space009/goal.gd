extends "res://tests/beta_sprint/spatial_formal/shell_lifecycle.gd"
var rows: Array=[]
func capture(name: String) -> void:
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(evidence.path_join(name+".png"))==OK,"captured "+name)
func clip(poly: Array,axis: int,limit: float,sign_: float) -> Array:
	var out: Array=[]
	if poly.is_empty(): return out
	var a: Vector3=poly.back()
	var da: float=sign_*a[axis]-limit
	for b in poly:
		var db: float=sign_*b[axis]-limit
		if (da<=0)!=(db<=0): out.append(a.lerp(b,da/(da-db)))
		if db<=0: out.append(b)
		a=b;da=db
	return out
func investigate(index: int) -> void:
	var p=game.presenter
	var before := [game.mover.cell,game.mover.world,game.mover.orientation.key(),game.graph.complete]
	var parts: Array=[]
	for kind in ["exit","gate"]:
		if not p.mechanisms[0].has(kind): continue
		var mechanism: Node3D=p.mechanisms[0][kind]
		for mesh in mechanism.find_children("*","MeshInstance3D",true,false):
			if mesh.mesh==null or not mesh.is_visible_in_tree(): continue
			var vertices: PackedVector3Array=mesh.mesh.get_faces()
			var hits:=0
			var inside_area:=0.0
			var sample:=Vector3.ZERO
			for i in range(0,vertices.size(),3):
				var poly: Array=[]
				for j in 3: poly.append(p.actor.global_transform.affine_inverse()*mesh.global_transform*vertices[i+j])
				for axis in 3:
					poly=clip(poly,axis,0.499,1.0)
					poly=clip(poly,axis,0.499,-1.0)
				if poly.size()<3: continue
				var area:=0.0
				for j in range(1,poly.size()-1): area+=(Vector3(poly[j])-poly[0]).cross(Vector3(poly[j+1])-poly[0]).length()*0.5
				if area>0.000001:
					hits+=1;inside_area+=area;sample=poly[0]
			parts.append({"kind":kind,"path":str(mechanism.get_path_to(mesh)),"triangles":vertices.size()/3,"penetrating_triangles":hits,"surface_area_inside_unit_actor":inside_area,"sample_actor_local":str(sample)})
	var name:="L%02d_goal"%(index+1)
	await capture(name+"_native")
	var exit_node: Node3D=p.mechanisms[0].exit
	var gate = p.mechanisms[0].get("gate")
	exit_node.hide()
	if is_instance_valid(gate): gate.hide()
	await capture(name+"_no_portals_DIAGNOSTIC")
	exit_node.show()
	if is_instance_valid(gate): gate.show()
	p.actor.hide()
	await capture(name+"_no_actor_DIAGNOSTIC")
	p.actor.show()
	var glow=exit_node.parts.get("Glow")
	if is_instance_valid(glow): glow.hide()
	await capture(name+"_no_exit_glow_DIAGNOSTIC")
	if is_instance_valid(glow): glow.show()
	check(before==[game.mover.cell,game.mover.world,game.mover.orientation.key(),game.graph.complete],"diagnostic visibility toggles do not alter gameplay")
	rows.append({"level":index+1,"cell":str(game.mover.cell),"world":game.mover.world,"view":game.view.current,"orientation":game.mover.orientation.key(),"actor_transform":str(p.actor.global_transform),"exit_transform":str(exit_node.global_transform),"exit_state":exit_node.state_id,"occlusion":p.occlusion.duplicate(),"parts":parts})
func run() -> void:
	evidence=OS.get_environment("MV37_SPACE009_EVIDENCE")
	save_path="user://mv37_space009/fresh.json"
	create_timer(240).timeout.connect(func():quit(2))
	shell=load("res://game/shell/game_feel_shell.tscn").instantiate()
	shell.save_path=save_path
	root.add_child(shell)
	await process_frame
	root.size=Vector2i(960,720)
	check(DisplayServer.get_name()!="headless","real graphics")
	check(shell.progress.completed.is_empty(),"new isolated save")
	await action("new")
	var recipes: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://tests/beta_sprint/shell_batch_02/delivered_routes.json"))
	for index in 5:
		game=shell.adapter.level
		if index==0: await route_l01("normal")
		elif index==1: await route_l02("normal")
		elif index==2: await route_l03("alternate_views")
		else: await delivered_route(recipes.routes[expected[index]])
		await delay(0.3)
		check(game.graph.complete and shell.state==shell.State.LEVEL_COMPLETE,"actual goal and shell completion L"+str(index+1))
		await investigate(index)
		if index<4: await action("next")
	FileAccess.open(evidence.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"rows":rows,"engine":Engine.get_version_info(),"renderer":RenderingServer.get_current_rendering_method(),"save":ProjectSettings.globalize_path(save_path),"human_qa":"NOT_RUN"},"\t"))
	quit(0 if failures.is_empty() else 1)
