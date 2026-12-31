extends "res://tests/beta_sprint/mv79_space009/check.gd"
func run():
	check(OS.get_user_data_dir().replace("\\","/").begins_with(out+"/profile/"),"private profile")
	root.size=Vector2i(960,720)
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size=Vector2i.ZERO
	var level=Level.new();level.map_id="face_lock_lab";root.add_child(level)
	await process_frame
	await settle(level.host)
	await action(level.host,{"kind":9,"camera_quadrant":3})
	var atmosphere=level.get_node("world_atmosphere")
	atmosphere.set_dynamic_enabled(false)
	atmosphere._material.set_shader_parameter("phase",0.0)
	for i in 10:await process_frame
	await RenderingServer.frame_post_draw
	var pic=root.get_texture().get_image()
	check(pic.save_png(out.path_join("S03_w0_q3.png"))==OK,"screenshot")
	var dark:=0
	for y in range(490,512):
		for x in range(475,497):
			var c:Color=pic.get_pixel(x,y)
			if maxf(c.r,maxf(c.g,c.b))<0.02:dark+=1
	var frame={"file":"S03_w0_q3.png","sha256":FileAccess.get_sha256(out.path_join("S03_w0_q3.png")),"dark_pixels":dark,"roi_pixels":484,"healthy":dark<242}
	frames.append(frame)
	FileAccess.open(out.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"frames":frames,"human_qa":"NOT_RUN"}))
	quit(0 if failures.is_empty() else 1)
