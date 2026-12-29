extends "res://tests/beta_sprint/l06_preproduction/validate_design.gd"
## Reuse the existing L06 native query/search audit against the actual Resource.
const ROOT = "res://experiments/mv31_l06/"
const NAME = "l06_interwoven_home"
var local_hints

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--evidence-dir="): evidence = arg.trim_prefix("--evidence-dir=")
	if evidence.is_empty():
		quit(2)
		return
	for path in [ROOT+NAME+".tres", ROOT+NAME+".tscn", ROOT+"l06_hints.gd"]:
		check(ResourceLoader.exists(path), "experimental L06 content exists: " + path)
	if not failures.is_empty():
		finish({})
		return
	candidate = JSON.parse_string(FileAccess.get_file_as_string(CANDIDATE))
	var data = load(ROOT+NAME+".tres")
	for field in candidate.data:
		var actual = data.get(field)
		var wanted = candidate.data[field]
		if field in ["spawn", "goal", "link_a", "link_b"]:
			wanted = Vector2i(wanted[0],wanted[1])
		elif field in ["surface_cells", "inner_cells", "platform_b_cells"]:
			var cells: Array[Vector2i] = []
			for cell in wanted: cells.append(Vector2i(cell[0],cell[1]))
			wanted = cells
		elif field == "link_worlds":
			var worlds: Array[int] = []
			for world in wanted: worlds.append(int(world))
			wanted = worlds
		elif field == "display_title":
			wanted = str(wanted).replace("（暂定）", "")
		check(actual == wanted, "actual author data preserves binding design: " + field)
	graph = State.new()
	graph.configure(data)
	view = Perspective.new()
	mover = Movement.new(graph,view)
	graph.bind(mover)
	mover.committed.connect(func(): commits += 1)
	var hint_script = load(ROOT+"l06_hints.gd")
	check(hint_script != null and hint_script.can_instantiate(), "local hints script loads and can instantiate")
	if not failures.is_empty():
		finish({})
		return
	local_hints = hint_script.new(data)
	graph.reset_level()
	local_hints.reset()
	check(local_hints.objective(mover,view) == data.intent, "start displays own design intent")
	for cells in [data.surface_cells,data.inner_cells]:
		for required in [Vector2i(1,0),Vector2i(2,0),graph.PLATE,data.goal]:
			check(required in cells, "inherited gate Presenter has actual authored support: " + str(required))
	for row in candidate.normal_route:
		match row.action:
			"move":
				for step in int(row.count): move(Vector2i(row.direction[0],row.direction[1]))
			"shift": shift()
			"align_east":
				check(not graph.link.active, "wrong view link inactive")
				while view.current != 1: rotate(1)
		for step in 30: local_hints.update(mover,view,0.02,false)
		if mover.cell == Vector2i(0,5) and mover.world == 0:
			check("里世界" in local_hints.objective(mover,view), "A names Inner continuation")
		if mover.cell == Vector2i(2,5) and mover.world == 1:
			check("表世界" in local_hints.objective(mover,view), "B names Surface continuation")
		if mover.cell == Vector2i(2,3) and mover.world == 0:
			check("里世界" in local_hints.objective(mover,view), "C names Inner continuation")
		if mover.cell == graph.link.a.node and mover.world == 0:
			if view.current == 1:
				check("连接已成立" in local_hints.objective(mover,view) and local_hints.text != "Q / E", "aligned Surface connection removes rotation hint")
			else:
				check("转动视角" in local_hints.objective(mover,view), "unaligned connection gives current view advice")
		if mover.cell == graph.link.b.node:
			check("另一岸" in local_hints.objective(mover,view) and "转动视角" not in local_hints.objective(mover,view), "crossed connection replaces old alignment advice")
		if mover.cell == Vector2i(9,1) and mover.world == 0:
			check("里世界" in local_hints.objective(mover,view), "far shore E names Inner detour")
		if mover.cell == Vector2i(11,1) and mover.world == 1:
			check("表世界" in local_hints.objective(mover,view), "far shore F names Surface plate")
	check(graph.complete and mover.phase == "complete" and mover.cell == data.goal and mover.world == 0, "actual resource original timed route reaches Goal")
	check(mover.moves == 21 and commits == 27, "design normal route retains 21 rolls plus six Shift commits")
	check(local_hints.text.is_empty() and "已到达出口" in local_hints.objective(mover,view), "Goal clears tutorial and shows completion")
	routes.append({"kind":"existing_timed_api_actual_resource", "goal":graph.complete, "rolls":mover.moves, "commits":commits})
	graph.reset_level()
	local_hints.reset()
	check(local_hints.text == "W A S D" and local_hints.objective(mover,view) == data.intent, "Reset restores local hint lifecycle")
	reset_during_actions()
	var topology := explore()
	finish(topology)

func finish(topology: Dictionary) -> void:
	var report := {"pid":OS.get_process_id(),"engine":Engine.get_version_info(),"display":DisplayServer.get_name(),"checks":checks,"failures":failures,"routes":routes,"trace":traces,"topology":topology,"candidate_sha256":FileAccess.get_sha256(CANDIDATE),"resource_sha256":FileAccess.get_sha256(ROOT+NAME+".tres") if FileAccess.file_exists(ROOT+NAME+".tres") else "ABSENT","search":"unchanged inherited L06 preproduction explore/cost_to_goal using actual Content predicates","foundation_validator":"NOT_APPLICABLE_TO_CONTENT_P01_RESOURCE"}
	FileAccess.open(evidence.path_join("report.json"),FileAccess.WRITE).store_string(JSON.stringify(report,"\t")+"\n")
	print("L06 CONTENT: ",checks," checks; failures=",failures,"; topology=",topology)
	quit(0 if failures.is_empty() else 1)
