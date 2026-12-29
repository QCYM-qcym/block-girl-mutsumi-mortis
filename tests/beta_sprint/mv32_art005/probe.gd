extends "res://tests/beta_sprint/ui_motion_native/test_hud.gd"

var records := []

func act(host, step: Dictionary) -> void:
	check(host.runtime.request_action(step).status == 0, "accepted " + str(step))
	await settle(host)
	var deadline := Time.get_ticks_msec()+5000
	while (not host._camera_motion.is_empty() or not host._shift_identity.is_empty()) and Time.get_ticks_msec()<deadline:
		await process_frame
	await frames()
	check(host.runtime.is_idle() and host._camera_motion.is_empty(), "settled")

func capture_views(level, phase_name: String, expected: int) -> void:
	var host = level.host
	var layout = level.get_node("marker_layout")
	for size in [Vector2i(960,720),Vector2i(1280,720),Vector2i(1920,1080)]:
		root.size = size
		await frames()
		var tag := "%s_%s_%s" % [level.map_id,phase_name,size.x]
		var lines = layout.get_node_or_null("MoveEdgeLeaders")
		var segments: Array = [] if lines == null else lines.segments
		var anchors := []
		for marker in host.geometry_root.get_node("ActionMarkers").get_children():
			if marker.get_meta("kind","") == "MOVE_EDGE":
				anchors.append(host.camera.unproject_position(marker.global_position))
		check(root.size == size and anchors.size() == expected, "scene "+tag)
		check(segments.size() == expected, "line count "+tag)
		for segment in segments:
			var matches := 0
			for anchor in anchors:
				if Geometry2D.get_closest_point_to_segment(segment[1],segment[0],anchor).distance_to(segment[1])<0.1:
					matches += 1
			check(matches==1,"source ray "+tag)
		records.append([tag,str(anchors),str(segments)])
		await shot(tag)
		if segments.size()>0:
			lines.hide()
			await frames(2)
			await shot(tag+"_control")
			lines.show()
			await frames(2)

func run() -> void:
	evidence = OS.get_environment("MV32_005")
	if evidence.is_empty() or DisplayServer.get_name()=="headless":
		quit(2)
		return
	var catalog = load("res://game/shell/level_catalog.gd").new()
	for entry in catalog.entries:
		if entry.id not in ["spatial_perspective_fork_lab","spatial_rubik_spatial_puzzle_01"]: continue
		shell = load("res://game/shell/game_feel_shell.tscn").instantiate()
		shell.save_path = "user://native_menu/edge_"+entry.id+".json"
		check(not FileAccess.file_exists(shell.save_path),"fresh")
		shell.catalog_entries.assign([entry])
		root.add_child(shell)
		await frames()
		shell.new_game()
		await frames()
		var level = shell.adapter.level
		var host = level.host
		host.toggle_hint()
		await delay(0.42)
		var combined: bool = level.map_id==&"rubik_spatial_puzzle_01"
		var route: Array = Factory.witnesses(level.map_id).solution_east
		if combined:
			for step in route.slice(0,5): await act(host,step)
			check(level.get_presentation_world()==1,"Inner")
		for q in [2,3,0,1]:
			await act(host,{"kind":9,"camera_quadrant":q})
			check(host.runtime.get_state().camera_quadrant==q,"view")
			await capture_views(level,"q"+str(q),2)
		level.set_level_paused(true)
		await frames()
		check(level.get_node("marker_layout/MoveEdgeLeaders").segments.is_empty(),"paused")
		level.set_level_paused(false)
		await frames()
		var old_face = host.runtime.get_state().player.location.cube_id
		await act(host,route[6 if combined else 1])
		check(host.runtime.get_state().player.location.cube_id!=old_face,"landed")
		await capture_views(level,"landed",2)
		level.reset_level()
		await frames()
		await capture_views(level,"reset",0 if combined else 2)
		shell.show_main_menu()
		shell.queue_free()
		await frames()
	check(records.size()==36,"matrix")
	FileAccess.open(evidence.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"records":records,"captures":captures},"\t"))
	print(checks, failures)
	quit(0 if failures.is_empty() else 1)
