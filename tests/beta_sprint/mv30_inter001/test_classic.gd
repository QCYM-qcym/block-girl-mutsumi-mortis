extends "res://tests/beta_sprint/mv30_inter001/test_atmosphere.gd"
## Actual L01-L05 scene instances, approved 3D art and original movement.

func run() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1280,720)
	viewport.own_world_3d = true
	viewport.gui_disable_input = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var script: Script = load(MODULE)
	if not baseline:
		var probe: Node = script.new()
		check(probe.has_method("bind_classic"), "atmosphere exposes bind_classic(presenter: Node3D)")
		probe.free()
	if not failures.is_empty():
		finish()
		return
	await classic_maps(script)
	finish()

var classic_commits := 0

func classic_maps(script: Script) -> void:
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://game/levels/mutsumi/batch_01/level_order.json"))
	for entry in catalog.levels:
		var scene: PackedScene = load(entry.scene)
		var level: Node2D = scene.instantiate()
		viewport.add_child(level)
		level.set_process_input(false)
		level.set_process_unhandled_key_input(false)
		level.controls.set_process_input(false)
		level.controls.set_process_unhandled_key_input(false)
		for frame in 3: await process_frame
		level.set_process(false)
		check(level.using_3d and level.presenter is Node3D, String(entry.id) + " actual formal 3D attachment")
		check(level.presenter.camera.projection == Camera3D.PROJECTION_ORTHOGONAL, String(entry.id) + " actual classic camera")
		if not baseline: await classic_exercise(level, script, String(entry.id))
		await retire(level)

func classic_subject(level: Node) -> Dictionary:
	var presenter: Node3D = level.presenter
	var assets: Array = []
	for row in presenter.assets: assets.append([row.node.get_instance_id(),row.node.transform,row.node.visible])
	var shaders: Array = []
	for row in presenter.materials:
		shaders.append([row.mesh.get_instance_id(),row.mesh.get_surface_override_material(row.surface),row.shader.get_shader_parameter("progress"),row.shader.get_shader_parameter("base_color")])
	return {"world":level.mover.world,"cell":level.mover.cell,"phase":level.mover.phase,"moves":level.mover.moves,"orientation":level.mover.orientation.key(),
		"view":[level.view.current,level.view.progress,level.view.busy],"goal":level.graph.complete,
		"camera":[presenter.camera.transform,presenter.camera.size,presenter.camera.near,presenter.camera.far,presenter.camera.projection],
		"actor":presenter.actor.transform,"assets":assets,"materials":shaders,
		"environment":[presenter.environment.background_mode,presenter.environment.background_color,presenter.environment.ambient_light_color,presenter.environment.ambient_light_energy],
		"light":[presenter.key_light.transform,presenter.key_light.light_color,presenter.key_light.light_energy],
		"transition":[presenter.shift_active,presenter.source_world,presenter.target_world,presenter.transition_progress],
		"hud":[level.approved_hud.title_label.text,level.approved_hud.world_label.text,level.approved_hud.objective_label.text,level.approved_hud.footer.text,level.approved_hud.visible]}

func classic_exercise(level: Node, script: Script, id: String) -> void:
	var before := classic_subject(level)
	var original: Image
	if graphical: original = await shot(id + "_classic_before")
	var atmosphere: Node = script.new()
	level.presenter.add_child(atmosphere)
	atmosphere.bind_classic(level.presenter)
	atmosphere.set_dynamic_enabled(false)
	check(classic_subject(level) == before, id + " classic bind preserves actual mover/view/assets/lights/UI")
	atmosphere.bind_classic(level.presenter)
	check(atmosphere.get_child_count() == 1 and atmosphere._runtime == null, id + " idempotent classic bind without spatial Runtime dependency")
	await process_frame
	check(atmosphere._world == 0, id + " reads actual classic Surface")
	if graphical:
		var decorated := await shot(id + "_classic_surface_after")
		compare_subject(original, decorated, id, [original.get_pixel(4,4), original.get_pixel(4,180)])
		var frozen := await shot(id + "_classic_surface_frozen")
		check(decorated.get_data() == frozen.get_data(), id + " classic disabled motion pixel-identical")
	classic_commits = 0
	level.mover.committed.connect(_classic_commit)
	atmosphere.set_dynamic_enabled(true)
	level.set_process(true)
	check(level.mover.shift(), id + " actual classic native shift starts at shared spawn")
	var observed_blend := false
	var deadline := Time.get_ticks_msec() + 4000
	var captured := false
	while Time.get_ticks_msec() < deadline:
		await process_frame
		var unchanged := classic_subject(level)
		atmosphere._process(0.0)
		check(classic_subject(level) == unchanged, id + " classic observation preserves transition and gameplay")
		var palette: float = atmosphere._material.get_shader_parameter("inner_world")
		if level.presenter.shift_active:
			var expected := lerpf(float(level.presenter.source_world),float(level.presenter.target_world),smoothstep(0.16,0.95,level.presenter.transition_progress))
			check(is_equal_approx(palette,expected), id + " palette follows actual Presenter transition")
			observed_blend = observed_blend or (palette > 0.0 and palette < 1.0)
			if graphical and not captured and palette > 0.2 and palette < 0.8:
				await shot(id + "_classic_native_shift_blend")
				captured = true
		elif level.mover.world == 1 and level.mover.phase == "idle": break
	check(observed_blend and level.mover.world == 1 and not level.presenter.shift_active, id + " native classic shift settles with observed smooth palette")
	check(classic_commits == 1, id + " one actual classic Shift commit")
	level.set_process(false)
	atmosphere.set_dynamic_enabled(false)
	atmosphere._process(0.0)
	check(atmosphere._world == 1 and is_equal_approx(float(atmosphere._material.get_shader_parameter("inner_world")),1.0), id + " settled Inner palette")
	if graphical:
		var inner := await shot(id + "_classic_inner_after")
		var again := await shot(id + "_classic_inner_frozen")
		check(inner.get_data() == again.get_data(), id + " classic frozen Inner image pixel-identical")
	var phase: float = atmosphere._phase
	level.set_process(true)
	check(level.mover.shift(), id + " actual classic reverse Shift starts")
	deadline = Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < deadline:
		await process_frame
		atmosphere._process(0.0)
		check(is_equal_approx(float(atmosphere._material.get_shader_parameter("inner_world")),float(level.mover.world)), id + " reduced dynamics uses committed world without blend")
		if level.mover.world == 0 and not level.presenter.shift_active: break
	check(classic_commits == 2 and atmosphere._phase == phase, id + " reduced mode keeps autonomous time frozen through real reverse Shift")
	# Reuse the Shell adapter's actual pause contract: disabled ancestor process.
	atmosphere.set_dynamic_enabled(true)
	level.process_mode = Node.PROCESS_MODE_DISABLED
	phase = atmosphere._phase
	for frame in 5: await process_frame
	check(atmosphere._phase == phase, id + " inherited classic Shell pause stops decoration")
	level.process_mode = Node.PROCESS_MODE_INHERIT
	level.reset_level()
	await process_frame
	atmosphere._process(0.0)
	check(atmosphere._world == 0 and level.mover.cell == level.content.spawn, id + " native classic Reset")
	atmosphere.bind_classic(null)
	check(not atmosphere._plane.visible, id + " classic invalidation hides background")
	atmosphere.bind_classic(level.presenter)
	check(atmosphere._plane.visible, id + " classic component rebind restores geometry")
	atmosphere.free()
	level.mover.committed.disconnect(_classic_commit)
	rows.append({"id":id,"classic_commits":classic_commits,"blended_native_shift":observed_blend,"renderer_viewport":str(level.visual_viewport.size)})

func _classic_commit() -> void:
	classic_commits += 1
