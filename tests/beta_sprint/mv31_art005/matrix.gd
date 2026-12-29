extends "res://tests/beta_sprint/ui_motion_native/test_hud.gd"

func run() -> void:
	evidence = OS.get_environment("MV31_005")
	if evidence.is_empty() or DisplayServer.get_name() == "headless":
		quit(2)
		return
	var catalog = load("res://game/shell/level_catalog.gd").new()
	for entry in catalog.entries:
		root.size = Vector2i(1280,720)
		shell = load("res://game/shell/game_feel_shell.tscn").instantiate()
		shell.save_path = "user://native_menu/matrix_" + entry.id + ".json"
		check(not FileAccess.file_exists(shell.save_path), "fresh profile")
		shell.catalog_entries.assign([entry])
		root.add_child(shell)
		await frames()
		shell.new_game()
		await frames()
		var level = shell.adapter.level
		var spatial: bool = entry.id.begins_with("spatial_")
		if spatial: level.host.toggle_hint()
		await delay(0.42)
		var seen := {}
		for turn in 4:
			if turn > 0:
				if spatial:
					var lab = level.host
					var q := (int(lab.runtime.get_state().camera_quadrant)+1)%4
					check(lab.runtime.request_action({"kind":9,"camera_quadrant":q}).status == 0, "turn")
					await settle(lab)
					await delay(0.45)
					check(lab._camera_motion.is_empty(), "camera settled")
				else:
					check(level.view.request_rotate_right(), "turn")
					await delay(0.55)
					check(not level.view.busy, "settled")
			var view: int = level.host.runtime.get_state().camera_quadrant if spatial else level.view.current
			seen[view] = true
			for extent in [Vector2i(1280,720),Vector2i(960,720),Vector2i(1920,1080)]:
				root.size = extent
				await frames()
				check(root.size == extent and shell.state == shell.State.PLAYING, "play size")
				if spatial:
					var snap: Dictionary = level.get_node("mechanism_accents").snapshot()
					check(snap.bound and snap.visible and snap.marker_count > 0 and snap.last_failure.is_empty(), "actual accents")
				await shot("%s_q%d_%d" % [entry.id,view,extent.x])
			print(entry.id,view)
		check(seen.size()==4,"four views")
		shell.show_main_menu()
		shell.queue_free()
		await frames()
	check(captures.size()==120,"ten maps")
	FileAccess.open(evidence.path_join("matrix.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"captures":captures},"\t"))
	quit(0 if failures.is_empty() else 1)
