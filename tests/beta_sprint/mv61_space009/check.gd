extends SceneTree
const Level=preload("res://game/levels/mutsumi/spatial_chapter/spatial_level.gd")
const Maps=preload("res://experiments/spatial_puzzle_batch_01/maps/map_factory.gd")
const Old=preload("res://tests/beta_sprint/mv61_space009/baseline.gdshader")
const New=preload("res://game/levels/mutsumi/spatial_chapter/visuals/path_finish.gdshader")
const Goal=preload("res://foundation/rules/goal_evaluator.gd")
var out:=OS.get_environment("MV61_SPACE009")
var checks:=0
var failures:Array=[]
var frames:Array=[]
func _initialize(): call_deferred("run")
func check(ok:bool,label:String):
	checks+=1
	if not ok: failures.append(label);printerr("FAIL: ",label)
func settle(h):
	var deadline:=Time.get_ticks_msec()+8000
	while not h.runtime.is_idle() or h.presenter.snapshot().phase!="IDLE" or not h._camera_motion.is_empty() or not h._shift_identity.is_empty():
		await process_frame
		if Time.get_ticks_msec()>deadline: check(false,"settle timeout");break
	for i in 25: await process_frame
func action(h,a):
	var result:Dictionary=h.runtime.request_action(a)
	check(result.status==0,"accepted native action "+str(a))
	await settle(h)
func capture(level):
	var h=level.host
	var before:Dictionary=h.runtime.get_state().duplicate(true)
	var baked:Dictionary=h.runtime.get_level().duplicate(true)
	for size in [Vector2i(960,720),Vector2i(1280,720)]:
		root.size=size
		for q in 4:
			if h.runtime.get_state().camera_quadrant!=q: await action(h,{"kind":9,"camera_quadrant":q})
			await settle(h)
			var state:Dictionary=h.runtime.get_state().duplicate(true)
			var records:Array=[]
			var excluded:Dictionary={}
			for gate in baked.get("shift_gates",[]):
				excluded[gate.source_face_id]=true;excluded[gate.target_face_id]=true
			for mech in baked.get("mechanisms",[]): excluded[mech.face_id]=true
			for block in h.geometry_root.get_children():
				if not block is MeshInstance3D: continue
				var material=block.material_override
				var protected:bool=block.get_meta("presentation_role","") in ["FALL_TARGET_SUPPORT","EXIT_GOAL"]
				var walkable:=false
				for face in baked.faces:
					if face.cube_id==block.get_meta("cube_id",&""):
						protected=protected or excluded.has(face.face_id)
						walkable=walkable or face.walkable
				if protected or not walkable: check(not block.has_meta("road_finish_09"),"protected/non-road uncoated")
				if block.has_meta("road_finish_09"):
					records.append([block,block.transform,block.mesh,material,material.albedo_color,material.next_pass])
			check(not records.is_empty(),"roads decorated")
			level.get_node("path_finish").bind(h)
			for variant in ["before","after"]:
				for row in records: row[5].shader=Old if variant=="before" else New
				for i in 5: await process_frame
				await RenderingServer.frame_post_draw
				var file:="%s_w%d_q%d_%dx%d_%s.png"%[level.map_id,state.player.location.layer,q,size.x,size.y,variant]
				check(root.get_texture().get_image().save_png(out.path_join(file))==OK,"screenshot")
				var probes:Array=[]
				var pixels=root.get_texture().get_image()
				for row in records:
					var block=row[0]
					if not block.is_visible_in_tree():continue
					for x in [-0.3,0.0,0.3]:
						var point:Vector2=h.camera.unproject_position(block.global_transform*Vector3(x,0.501,0.2))
						if point.x>=0 and point.y>=0 and point.x<pixels.get_width() and point.y<pixels.get_height():
							var color:=pixels.get_pixelv(Vector2i(point))
							probes.append({"cube":str(block.get_meta("cube_id")),"pixel":[point.x,point.y],"rgb":[color.r,color.g,color.b]})
				frames.append({"top_probes":probes,"file":file,"sha256":FileAccess.get_sha256(out.path_join(file)),"map":str(level.map_id),"world":state.player.location.layer,"q":q,"size":[size.x,size.y],"variant":variant,"roads":records.size()})
				check(h.runtime.get_state()==state and h.runtime.get_level()==baked,"material swap preserves authoritative data")
				for row in records:
					check(row[0].transform==row[1] and row[0].mesh==row[2] and row[0].material_override==row[3] and row[3].albedo_color==row[4] and row[3].next_pass==row[5],"geometry base color and pass identity preserved")
	if h.runtime.get_state().camera_quadrant!=before.camera_quadrant: await action(h,{"kind":9,"camera_quadrant":before.camera_quadrant})
	check(h.runtime.get_state()==before,"observation restores state")
func run():
	create_timer(600).timeout.connect(func():quit(2))
	check(OS.get_user_data_dir().replace("\\","/").begins_with(out+"/profile/"),"private profile")
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size=Vector2i.ZERO
	for id in Maps.ids():
		if OS.get_environment("MV61_SMOKE")=="1" and id!=&"rubik_spatial_puzzle_01": continue
		print("MAP ",id)
		var level=Level.new();level.map_id=id;root.add_child(level)
		await process_frame
		await settle(level.host)
		var seen:Dictionary={0:true}
		await capture(level)
		if OS.get_environment("MV61_SMOKE")=="1": level.queue_free();await process_frame;continue
		var witnesses:Dictionary=Maps.witnesses(id)
		for label in witnesses:
			if not str(label).begins_with("solution"):continue
			for a in witnesses[label]:
				await action(level.host,a)
				var world:int=level.host.runtime.get_state().player.location.layer
				if not seen.has(world): seen[world]=true;await capture(level)
			check(Goal.is_goal(level.host.runtime.get_level(),level.host.runtime.get_state()).is_goal,"native witness still reaches goal")
			break
		check(level.host.host_issues.is_empty(),"no host issues")
		level.queue_free();await process_frame
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"frames":frames,"profile":OS.get_user_data_dir(),"renderer":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"human_qa":"NOT_RUN"},"\t"))
	quit(0 if failures.is_empty() else 1)
