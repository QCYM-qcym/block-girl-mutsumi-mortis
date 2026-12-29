extends "res://tests/beta_sprint/spatial_formal/graphical.gd"
## One fresh isolated catalog per scene. This is a UI check, not progression or Human QA.
func frames(n: int = 5) -> void:
	for i in n: await process_frame

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shell-save="): save_path = arg.trim_prefix("--shell-save=")
		elif arg.begins_with("--evidence-dir="): evidence = arg.trim_prefix("--evidence-dir=")
	if not save_path.begins_with("user://native_menu/") or evidence.is_empty() or DisplayServer.get_name() == "headless":
		quit(2)
		return
	var catalog = load("res://game/shell/level_catalog.gd").new()
	for entry in catalog.entries:
		shell = load("res://game/shell/game_feel_shell.tscn").instantiate()
		shell.save_path = save_path.get_basename() + "_" + entry.id + ".json"
		check(not FileAccess.file_exists(shell.save_path), "fresh profile " + entry.id)
		shell.catalog_entries.assign([entry])
		root.add_child(shell)
		await frames()
		shell.new_game()
		await frames()
		var level = shell.adapter.level
		var spatial: bool = entry.id.begins_with("spatial_")
		var hud = level.hud if spatial else level.approved_hud
		if spatial: level.host.toggle_hint()
		await delay(0.42)
		for extent in [Vector2i(1280,720),Vector2i(960,720),Vector2i(1920,1080)]:
			root.size = extent
			await frames()
			var title: String = entry.id + "_" + str(extent.x)
			check(root.size == extent, "viewport " + title)
			check(shell.state == shell.State.PLAYING and hud.visible, "foreground belongs to gameplay " + title)
			check(not hud.objective_label.get_global_rect().intersects(hud.world_label.get_global_rect()), "separate objective " + title)
			check(not hud.title_label.get_global_rect().intersects(hud.world_label.get_global_rect()), "separate heading " + title)
			for item in [hud.title_label,hud.world_label,hud.objective_label,hud._strip,hud.footer,hud.feedback_label]:
				check(root.get_visible_rect().grow(1).encloses(item.get_global_rect()), "in frame " + title + " " + str(item.name))
			check(not hud.footer.get_global_rect().intersects(hud.feedback_label.get_global_rect()), "separate footer " + title)
			check(not hud._strip.get_global_rect().intersects(hud.feedback_label.get_global_rect()), "separate feedback " + title)
			if spatial:
				var layout: Node = level.get_node("marker_layout")
				var labels_checked := 0
				for marker in level.host.geometry_root.get_node("ActionMarkers").get_children():
					for label in marker.get_children():
						if label is Label3D and label.is_visible_in_tree():
							if marker.get_meta("kind", "") == "GOAL":
								check(label.text == "终点", "goal uses Chinese chapter vocabulary " + title)
							var scale: Vector2 = layout._pixel_scale(label, level.host.camera)
							check(scale.y * label.font_size >= 17.9, "legible marker " + label.text + " " + title)
							labels_checked += 1
				if level.map_id == &"perspective_fork_lab": check(labels_checked >= 3,"visible fork labels")
				var actual: Dictionary = level.get_hint_presentation()
				check(actual.hint_visible and hud._strip.get("display_text") == actual.hint and not actual.hint.is_empty(), "real contextual hint painted " + title)
			else:
				check(level.visual_viewport.size == extent, "full scene viewport " + title)
				check("Esc" in hud.footer.text and "方向键" in hud.footer.text and "Space" not in hud.footer.text, "first chapter spawn controls " + title)
			await shot(title)
		var markers: Array = []
		if not spatial:
			for child in level.presenter.get_children():
				if child is Label3D and child.name.begins_with("ConnectionEndpoint"): markers.append(child)
		var prior := markers.map(func(m): return m.visible)
		if entry.id == "mutsumi_l03": check(prior == [true,true], "visible pair before menu")
		shell.pause_game()
		await frames()
		for marker in markers: check(not marker.is_visible_in_tree(), "hide classic endpoint behind menu " + entry.id)
		check(shell.state == shell.State.PAUSED and not hud.visible,"no HUD underneath pause " + entry.id)
		if entry.id == "mutsumi_l01": await shot("pause")
		shell.resume_game()
		await frames()
		check(hud.visible,"resume HUD " + entry.id)
		check(markers.map(func(m): return m.visible) == prior, "restore only supported endpoints " + entry.id)
		if level.has_method("apply_accessibility"):
			level.apply_accessibility({"input_hints":false,"hint_strength":0,"contrast":true})
			await frames()
			check(not hud.footer.visible and hud._strip.modulate.a == 0.0,"hint preferences " + entry.id)
			level.apply_accessibility({"input_hints":true,"hint_strength":1,"contrast":false})
		else: check(false, "supports hint preferences " + entry.id)
		if entry.id == "spatial_world_shift_gate_lab":
			for step in Factory.witnesses(level.map_id).solution:
				var result: Dictionary = level.host.runtime.request_action(step)
				check(result.status == 0, "natural gate route")
				await settle(level.host)
				await frames()
				if level.get_presentation_world() == 1: break
			check(level.get_presentation_world() == 1 and hud.get("world_layer") == 1,"HUD follows real World Shift")
			await shot("inner")
			shell.pause_game()
			shell.reset_current()
			await frames()
			check(hud.get("world_layer") == 0 and hud.visible,"Reset restores Surface")
		if spatial:
			await verify_spatial(level)
		shell.show_main_menu()
		shell.queue_free()
		await frames()
	var report := {"checks":checks,"failures":failures,"captures":captures,"human_qa":"NOT_RUN","scope":"single-entry scene fixtures, native graphical HUD"}
	FileAccess.open(evidence.path_join("hud_report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print(JSON.stringify({"checks":checks,"failures":failures.size()}))
	await delay(0.25)
	quit(0 if failures.is_empty() else 1)

func verify_spatial(level: Node) -> void:
	root.size = Vector2i(1280,720)
	await frames()
	var routes: Dictionary = Factory.witnesses(level.map_id)
	var route: Array = routes.get("solution",routes.get("solution_a",routes.get("solution_east",[])))
	check(not route.is_empty(), "registered route")
	var echo = level.host.get_meta("landing_echo_owner").get_ref()
	var falls: Array = []
	level.host.runtime.game_feel_event.connect(func(event: Dictionary):
		if event.phase == "COMMITTED" and event.semantic == "PERSPECTIVE_FALL_APPLIED":
			falls.append(event.event_id))
	var observed := false
	var initial_goal: String = level.get_hint_presentation().objective
	check(not level.hud.footer.text.contains("Space"), "no shift shortcut at spawn or locked gate " + str(level.map_id))
	check(level.hud.footer.text.contains("F：") == (level.map_id == &"perspective_fork_lab"), "F only on authored fork at spawn")
	if level.map_id in [&"orientation_loop_lab",&"perspective_fork_lab"]:
		var before: Dictionary = level.host.runtime.get_state()
		var denied: Dictionary = level.host.runtime.request_action({"kind":1})
		await frames()
		check(denied.rejection_code == 1400 and level.host.runtime.get_state() == before,"mapping denial unchanged")
		check(level.hud.feedback_label.text == "另一世界在这里没有落脚点。","specific shift feedback")
		var layout = level.get_node("marker_layout")
		var supports := 0
		for mesh in level.host.geometry_root.get_children():
			if mesh is MeshInstance3D and mesh.is_visible_in_tree():
				var bounds: Rect2 = layout._mesh_bounds(mesh, level.host.camera)
				check(bounds.end.y + 4.0 <= level.hud._strip.get_global_rect().position.y, "denial leaves board clear " + str(level.map_id))
				supports += 1
		check(supports > 0, "checked actual supports during denied shift")
		await shot("no_shift_" + str(level.map_id))
		level.reset_level()
		await frames()
		check(not level.hud.feedback_label.visible,"no stale denial after Reset")
	var skin: Node = level.host.actor.get_node("NumberedSkin")
	var markings := level.get_node("mechanism_accents")
	check(markings.snapshot().bound and markings.snapshot().last_failure.is_empty(),"bound mechanism visuals")
	check(skin.get_child_count() == 2, "two approved models on authoritative actor")
	check(level.host.actor.get_node("LocalFaceMarks").get_child_count() == 6, "six local faces preserved")
	var shows_contact := String(level.map_id) in ["orientation_loop_lab","face_lock_lab","rubik_spatial_puzzle_01"]
	check(level.get_hint_presentation().contact_face == (6 if shows_contact else 0),"spawn contact face " + str(level.map_id))
	for step in route:
		var result: Dictionary = level.host.runtime.request_action(step)
		check(result.status == 0, "accepted " + str(step))
		var deadline := Time.get_ticks_msec()+5000
		while not level.host.runtime.is_idle() and Time.get_ticks_msec() < deadline:
			await process_frame
			if not observed and echo.snapshot().active:
				var page: Dictionary = level.get_hint_presentation()
				if level.map_id == &"orientation_loop_lab":
					check(not page.hint_visible and page.hint.is_empty(),"retire hints at actual goal")
				else:
					check(page.objective.contains("绿色终点") and not page.hint.contains("感应台"),"landing shows onward goal")
				check(falls.size() == 1, "contact follows real Fall commit " + str(level.map_id))
				observed = true
				await shot("contact_" + str(level.map_id))
		await settle(level.host)
		await frames(2)
		if level.hud.visible:
			var committed: Dictionary = level.host.runtime.get_state()
			var cell: StringName = committed.player.location.cube_id
			var gate: bool = cell in [&"gate", &"inner_gate", &"inner_source"] or (cell == &"source" and committed.mechanism_states.get(&"contact_lock") == &"latched")
			check(level.hud.footer.text.contains("Space") == gate, "shift shortcut follows live gate " + str(cell))
			if cell == &"target_a":
				check(not level.hud.footer.text.contains("F："), "retire fork shortcut on landing")
				for marker in level.host.geometry_root.get_node("ActionMarkers").get_children():
					for caption in marker.get_children():
						if caption is Label3D: check(not caption.text.contains("F "), "no remote F key after landing")
			if cell == &"inner_source": check(level.hud.footer.text.contains("F："), "inner fork has F")
		check(markings.snapshot().last_failure.is_empty() and markings.snapshot().scope == level.host.runtime.get_presentation_scope(), "visuals follow committed scope")
		check(skin.get_child(level.get_presentation_world()).visible and not skin.get_child(1-level.get_presentation_world()).visible,"one skin tracks committed world")
		if shows_contact:
			var number: int = level.get_hint_presentation().contact_face
			var badge: Node3D = level.host.actor.get_node("LocalFaceMarks").get_child(number-1)
			var outward: Vector3 = -badge.global_basis.z.normalized()
			check(number in range(1,7) and outward.dot(Vector3.DOWN)>0.999,"settled numbered face matches contact display")
			if level.hud.visible: check(level.hud.world_label.text.ends_with(str(number)),"committed face visible")
	var expected_fall := String(level.map_id) in ["orientation_loop_lab","perspective_fork_lab","rubik_spatial_puzzle_01"]
	check(falls.size() == int(expected_fall) and observed == expected_fall, "contact matches authored Fall count " + str(level.map_id))
	await frames()
	check(shell.state == shell.State.LEVEL_COMPLETE and not level.hud.visible,"formal Goal owns foreground " + str(level.map_id))
	check(not level.host.geometry_root.get_node("ActionMarkers").is_visible_in_tree(), "no partial marker behind result panel")
	var lines: Node = level.get_node_or_null("marker_layout/MoveEdgeLeaders")
	if lines != null: check(not lines.is_visible_in_tree(), "no dangling edge leader behind results")
	await shot("complete_" + str(level.map_id))
	shell.reset_current()
	await frames()
	check(level.get_hint_presentation().contact_face == (6 if shows_contact else 0),"reset contact face")
	check(level.get_hint_presentation().objective == initial_goal,"restore initial objective after reset")
	check(level.host.geometry_root.get_node("ActionMarkers").is_visible_in_tree(), "restore world markers on retry")
	shell.pause_game()
	await frames()
	check(not level.host.geometry_root.get_node("ActionMarkers").is_visible_in_tree(), "hide world help while paused")
	if lines != null: check(not lines.is_visible_in_tree(), "hide edge leaders immediately on pause")
	shell.resume_game()
	await frames()
	check(level.host.geometry_root.get_node("ActionMarkers").is_visible_in_tree(), "restore world help on resume")
	if level.map_id == &"perspective_fork_lab": check(lines != null and lines.is_visible_in_tree(), "restore fork leaders on resume")
	check(not echo.snapshot().active and level.hud.visible and shell.state == shell.State.PLAYING,"clean replay " + str(level.map_id))
