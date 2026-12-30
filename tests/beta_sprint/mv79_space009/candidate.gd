extends "res://tests/beta_sprint/mv79_space009/check.gd"
func capture(level,stage):
	var h=level.host
	var before:Dictionary=h.runtime.get_state().duplicate(true)
	var baked:Dictionary=h.runtime.get_level().duplicate(true)
	var atmosphere=level.get_node("world_atmosphere")
	atmosphere.set_dynamic_enabled(false)
	atmosphere._material.set_shader_parameter("phase",0.0)
	for q in 4:
		if h.runtime.get_state().camera_quadrant!=q:await action(h,{"kind":9,"camera_quadrant":q})
		await settle(h)
		var state:Dictionary=h.runtime.get_state().duplicate(true)
		var labels:Array=[]
		var blocks:Array=[]
		for b in h.geometry_root.get_children():
			if b is MeshInstance3D:blocks.append([b,b.transform,b.mesh,b.material_override])
		for marker in h.geometry_root.get_node("ActionMarkers").get_children():
			if marker.get_meta("kind","")=="SHIFT_GATE":
				for child in marker.get_children():
					if child is Label3D:labels.append([child,child.position])
		var camera_pose:Transform3D=h.camera.transform
		var camera_size:float=h.camera.size
		for variant in ["before","after"]:
			for row in labels:row[0].position.y=0.45 if variant=="after" else row[1].y
			level.get_node("marker_layout")._invalidate_layout()
			for i in 30:await process_frame
			await RenderingServer.frame_post_draw
			var file:="%s_%s_w%d_q%d_%s.png"%[level.map_id,stage,state.player.location.layer,q,variant]
			check(root.get_texture().get_image().save_png(out.path_join(file))==OK,"paired screenshot")
			check(h.runtime.get_state()==state and h.runtime.get_level()==baked,"candidate preserves authority")
			check(h.camera.transform.is_equal_approx(camera_pose) and is_equal_approx(h.camera.size,camera_size),"candidate preserves projection")
			for row in blocks:check(row[0].transform==row[1] and row[0].mesh==row[2] and row[0].material_override==row[3],"candidate preserves geometry and art")
			var positions:Array=[]
			for row in labels:positions.append({"label":str(h.camera.unproject_position(row[0].global_position)),"anchor":str(h.camera.unproject_position(row[0].get_parent().global_position)),"y":row[0].position.y})
			frames.append({"file":file,"sha256":FileAccess.get_sha256(out.path_join(file)),"map":str(level.map_id),"stage":stage,"world":state.player.location.layer,"q":q,"variant":variant,"labels":positions})
		for row in labels:row[0].position=row[1]
		level.get_node("marker_layout")._invalidate_layout()
	if h.runtime.get_state().camera_quadrant!=before.camera_quadrant:await action(h,{"kind":9,"camera_quadrant":before.camera_quadrant})
	check(h.runtime.get_state()==before,"candidate restore view")
