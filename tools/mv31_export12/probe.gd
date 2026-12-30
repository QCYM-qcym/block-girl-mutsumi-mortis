extends SceneTree
# External editor probe mounts the exact release PCK. Nothing is injected into the game.
func _initialize() -> void:
	check.call_deferred()

func check() -> void:
	var catalog = load("res://game/shell/level_catalog.gd").new()
	var maps = load("res://experiments/spatial_puzzle_batch_01/maps/map_factory.gd")
	var count := 0
	var baked := 0
	for row in catalog.entries:
		var scene = load(row.scene)
		var meta = load(row.resource)
		if scene != null and meta != null and str(meta.level_id) == row.id:
			if scene.can_instantiate():
				count += 1
				print("SCENE ", row.id)
	for id in maps.ids():
		var result: Dictionary = maps.bake(id)
		print("BAKE ", id, " ", result.ok, " ", str(result.get("issues", [])).left(220))
		if result.ok:
			baked += 1
	var missing := 0
	for file in FileAccess.get_file_as_string(OS.get_executable_path().get_base_dir().path_join("assets.txt")).split("\n", false):
		if load(file.strip_edges()) == null:
			print("MISSING ", file)
			missing += 1
	print("RESULT scenes=", count, " baked=", baked, " missing=", missing)
	await process_frame
	await process_frame
	if count == 10 and baked == 5 and missing == 0:
		print("MV31_PASS")
		quit(0)
	else:
		quit(1)
