extends SceneTree
## Actual formal spatial Host/Runtime, never synthetic gameplay state or input.
const Maps = preload("res://experiments/spatial_puzzle_batch_01/maps/map_factory.gd")
const Host = preload("res://experiments/spatial_puzzle_batch_01/host/spatial_lab.gd")
const Level = preload("res://game/levels/mutsumi/spatial_chapter/spatial_level.gd")
const Goal = preload("res://foundation/rules/goal_evaluator.gd")
const MODULE = "res://game/levels/mutsumi/spatial_chapter/visuals/world_atmosphere.gd"
var checks := 0
var failures: Array[String] = []
var evidence := ""
var baseline := false
var graphical := false
var viewport: SubViewport
var rows: Array[Dictionary] = []

func _initialize() -> void:
	root.hide()
	root.unfocusable = true
	root.gui_disable_input = true
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--evidence="): evidence = arg.trim_prefix("--evidence=")
		if arg == "--baseline": baseline = true
		if arg == "--graphical": graphical = true
	run.call_deferred()

func check(value: bool, message: String) -> void:
	checks += 1
	if not value:
		failures.append(message)
		push_error(message)

func run() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.own_world_3d = true
	viewport.gui_disable_input = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var module: Script
	if not baseline:
		check(ResourceLoader.exists(MODULE), "independent atmosphere module exists")
		if not ResourceLoader.exists(MODULE):
			finish()
			return
		module = load(MODULE)
	for id in Maps.ids():
		var level := Level.new()
		level.map_id = id
		viewport.add_child(level)
		var host: Node = level.host
		host.set_process_input(false)
		host.set_process_unhandled_key_input(false)
		await process_frame
		check(host.runtime.is_loaded() and host.host_issues.is_empty(), String(id) + " real spatial Host loads")
		check(host.camera.projection == Camera3D.PROJECTION_ORTHOGONAL, String(id) + " actual camera")
		if not baseline: await exercise(host, module)
		rows.append({"map":id,"loaded":host.runtime.is_loaded()})
		await retire(level)
	finish()

func retire(node: Node) -> void:
	# Test-only teardown: let AudioServer retire local playback before quitting.
	# This does not change any production audio implementation or system volume.
	for player in node.find_children("*", "AudioStreamPlayer", true, false): player.stop()
	node.free()
	await create_timer(0.12).timeout
	await process_frame

func subject(host: Node) -> Dictionary:
	var blocks: Array = []
	for block in host.geometry_root.get_children():
		if block is MeshInstance3D:
			blocks.append([block.get_instance_id(), block.transform, block.visible, block.material_override.albedo_color])
	var lights: Array = []
	for child in host.get_children():
		if child is Light3D: lights.append([child.get_instance_id(), child.transform, child.light_energy])
	return {"camera":[host.camera.transform,host.camera.size,host.camera.projection,host.camera.near,host.camera.far,host.camera.cull_mask,host.camera.environment],
		"actor":host.actor.transform,"blocks":blocks,"lights":lights,
		"state":host.runtime.get_state(),"commits":host.runtime.get_commit_count(),
		"scope":host.runtime.get_presentation_scope(),"hud":host.get_parent().get_hint_presentation()}

func exercise(host: Node, module: Script) -> void:
	var id: String = host.lab_id
	var before := subject(host)
	var original: Image
	if graphical: original = await shot(id + "_before")
	var atmosphere: Node = module.new()
	host.add_child(atmosphere)
	atmosphere.bind(host)
	atmosphere.set_dynamic_enabled(false)
	check(atmosphere._plane is MeshInstance3D, id + " independent background geometry created")
	check(subject(host) == before, id + " binding preserves camera/actor/geometry/lights/UI/Runtime")
	var count: int = atmosphere.get_child_count()
	for repeat in 3: atmosphere.bind(host)
	check(atmosphere.get_child_count() == count, id + " repeated bind has no duplicate geometry")
	check(atmosphere._runtime.committed.get_connections().filter(func(c: Dictionary) -> bool: return c.callable.get_object() == atmosphere).size() == 1, id + " single observer after repeated bind")
	await process_frame
	var phase: float = atmosphere._phase
	for frame in 4: await process_frame
	check(atmosphere._phase == phase, id + " disabled dynamics freezes phase")
	check(subject(host) == before, id + " decoration frame preserves subject")
	if graphical:
		var decorated: Image = await shot(id + "_surface_after")
		compare_subject(original, decorated, id)
		var frozen: Image = await shot(id + "_surface_frozen")
		check(decorated.get_data() == frozen.get_data(), id + " disabled frame is pixel-identical")
	atmosphere.set_dynamic_enabled(true)
	await process_frame
	await process_frame
	check(atmosphere._phase > phase, id + " enabled dynamics advances")
	host.set_reduced_motion(true)
	phase = atmosphere._phase
	for frame in 4: await process_frame
	check(atmosphere._phase == phase, id + " host reduced motion freezes phase")
	host.set_reduced_motion(false)
	host.set_lab_paused(true)
	phase = atmosphere._phase
	for frame in 4: await process_frame
	check(atmosphere._phase == phase, id + " host pause freezes phase")
	host.set_lab_paused(false)
	atmosphere.set_dynamic_enabled(false)
	var witnesses: Dictionary = Maps.witnesses(host.lab_id)
	var route: Array = witnesses.get("solution", witnesses.get("solution_a", witnesses.get("solution_south", witnesses.get("solution_east", []))))
	check(not route.is_empty(), id + " actual authored witness available")
	var expected_commits := int(before.commits)
	for action in route:
		var previous_commits: int = host.runtime.get_commit_count()
		var result: Dictionary = host.runtime.request_action(action)
		expected_commits += 1 if result.get("changed", false) else 0
		check(result.get("status") == 0, id + " native action accepted " + str(action))
		var deadline := Time.get_ticks_msec() + 4000
		while (not host.runtime.is_idle() or host.presenter.snapshot().phase != "IDLE") and Time.get_ticks_msec() < deadline:
			await process_frame
		check(host.runtime.is_idle(), id + " native action finishes naturally")
		await process_frame
		check(atmosphere._plane.global_basis.orthonormalized().is_equal_approx(host.camera.global_basis), id + " backdrop follows actual native camera without changing it")
		check(host.runtime.get_commit_count() - previous_commits == (1 if result.get("changed", false) else 0), id + " commits match actual native changed/no-op outcome")
		check(atmosphere._world == int(host.runtime.get_state().player.location.layer), id + " palette observes committed world")
		if graphical and action.kind == 1: await shot(id + "_inner_after_shift")
	var goal: Dictionary = Goal.is_goal(host.runtime.get_level(), host.runtime.get_state())
	check(goal.ok and goal.is_goal, id + " authoritative native route reaches Goal")
	check(host.runtime.get_commit_count() == expected_commits, id + " exactly one commit per changed native action")
	if graphical:
		await shot(id + "_goal")
		await verify_dynamic_and_sizes(host, atmosphere)
	host.reset_lab()
	await process_frame
	check(atmosphere._world == 0, id + " real Reset restores Surface palette")
	check(host.runtime.get_commit_count() == 0, id + " Reset retains native commit-counter semantics")
	var weak: WeakRef = weakref(atmosphere)
	atmosphere.free()
	check(weak.get_ref() == null, id + " decoration unload releases observer")
	check(host.runtime.committed.get_connections().filter(func(c: Dictionary) -> bool: return c.callable.get_method() == "_on_committed").size() >= 2, id + " Host and formal wrapper remain connected")
	# Bind before Host readiness, then invalidate/rebind: no orphan callback.
	var early: Node = module.new()
	host.add_child(early)
	var pending := Node.new()
	early.bind(pending)
	early.bind(host)
	check(not pending.ready.is_connected(early._host_ready), id + " rebind retires old pending ready callback")
	early.free()
	pending.free()

func shot(label: String) -> Image:
	await process_frame
	RenderingServer.force_draw(false)
	var image: Image = viewport.get_texture().get_image()
	check(image != null and not image.is_empty(), "real offscreen rendering " + label)
	if image != null and not image.is_empty():
		check(image.save_png(evidence.path_join(label + ".png")) == OK, "capture " + label)
	return image

func compare_subject(original: Image, decorated: Image, id: String, clear_colors: Array[Color] = []) -> void:
	# Green/yellow/blue high-chroma mesh pixels and dark HUD ink must remain
	# exact. The quiet background occupies only previously cleared pixels.
	var unchanged := 0
	var tested := 0
	var changed := 0
	for y in range(0, original.get_height(), 2):
		for x in range(0, original.get_width(), 2):
			var a := original.get_pixel(x, y)
			var b := decorated.get_pixel(x, y)
			if a != b: changed += 1
			var interior := x > 0 and x < original.get_width() - 1 and y > 0 and y < original.get_height() - 1
			if interior:
				for offset in [Vector2i(-1,0),Vector2i(1,0),Vector2i(0,-1),Vector2i(0,1)]:
					if not a.is_equal_approx(original.get_pixel(x + offset.x, y + offset.y)): interior = false
			var foreground := a.s > 0.30 and a.v > 0.18 or a.v < 0.12
			if not clear_colors.is_empty():
				foreground = true
				for clear in clear_colors:
					if a.is_equal_approx(clear): foreground = false
			if interior and foreground:
				tested += 1
				if a.is_equal_approx(b): unchanged += 1
	check(changed > original.get_width() * original.get_height() / 20, id + " backdrop changes actual clear region")
	check(tested > 200 and unchanged == tested, id + " opaque subject and HUD interiors exactly preserved")
	rows.append({"map":id,"subject_pixels_tested":tested,"subject_pixels_unchanged":unchanged,"backdrop_pixels_changed":changed})

func luminance(color: Color) -> float:
	var linear := color.srgb_to_linear()
	return linear.r * 0.2126 + linear.g * 0.7152 + linear.b * 0.0722

func footer_contrast(host: Node, image: Image) -> void:
	var footer: Label = host.get_parent().hud.footer
	var y := clampi(int(footer.get_global_rect().get_center().y), 0, image.get_height() - 1)
	var backdrop := luminance(image.get_pixel(20, y))
	var ink := luminance(footer.get_theme_color("font_color"))
	var ratio := (maxf(backdrop, ink) + 0.05) / (minf(backdrop, ink) + 0.05)
	check(ratio >= 4.5, String(host.lab_id) + " unchanged footer ink retains 4.5 contrast")
	rows.append({"map":host.lab_id,"world":host.runtime.get_state().player.location.layer,"footer_contrast":ratio})

func verify_dynamic_and_sizes(host: Node, atmosphere: Node) -> void:
	host.set_lab_paused(true)
	var stable: Image = await shot(String(host.lab_id) + "_pause_a")
	footer_contrast(host, stable)
	for frame in 5: await process_frame
	var again: Image = await shot(String(host.lab_id) + "_pause_b")
	check(stable.get_data() == again.get_data(), String(host.lab_id) + " paused frame pixel-identical")
	host.set_lab_paused(false)
	host.set_reduced_motion(true)
	atmosphere.set_dynamic_enabled(true)
	stable = await shot(String(host.lab_id) + "_reduced_a")
	for frame in 5: await process_frame
	again = await shot(String(host.lab_id) + "_reduced_b")
	check(stable.get_data() == again.get_data(), String(host.lab_id) + " reduced frame pixel-identical")
	host.set_reduced_motion(false)
	stable = await shot(String(host.lab_id) + "_dynamic_a")
	# Advance decoration time directly; no input and no authority mutation.
	var before := subject(host)
	atmosphere._process(30.0)
	again = await shot(String(host.lab_id) + "_dynamic_b")
	check(stable.get_data() != again.get_data(), String(host.lab_id) + " animated mist/dust visible")
	check(subject(host) == before, String(host.lab_id) + " dynamics preserve subject")
	atmosphere.set_dynamic_enabled(false)
	for size in [Vector2i(1920,1080),Vector2i(960,720)]:
		viewport.size = size
		await process_frame
		await shot("%s_%dx%d" % [host.lab_id,size.x,size.y])
	viewport.size = Vector2i(1280,720)

func finish() -> void:
	if is_instance_valid(viewport): viewport.free()
	var result := {"checks":checks,"failures":failures,"rows":rows,
		"engine":Engine.get_version_info(),"renderer":RenderingServer.get_current_rendering_method(),
		"display":DisplayServer.get_name(),"human_qa":"NOT_RUN"}
	FileAccess.open(evidence.path_join("report.json"), FileAccess.WRITE).store_string(JSON.stringify(result,"\t"))
	print(JSON.stringify(result))
	quit(0 if failures.is_empty() else 1)
