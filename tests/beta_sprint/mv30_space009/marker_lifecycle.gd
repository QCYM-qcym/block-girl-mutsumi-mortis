extends "res://tests/beta_sprint/mv30_space009/marker_readability.gd"
func snapshot(label: Label3D) -> Array:
	return [label.transform,label.text,label.modulate,label.outline_modulate,label.pixel_size,label.font_size,label.billboard,label.visible]
func run() -> void:
	root.size = Vector2i(960,720)
	root.content_scale_size = Vector2i.ZERO
	var level = Level.new()
	level.map_id = &"face_lock_lab"
	root.add_child(level)
	await process_frame
	var host = level.host
	var originals: Dictionary = {}
	for label in labels(host):
		label.offset = Vector2(3,-5)
		originals[label.get_instance_id()] = {"offset":label.offset,"facts":snapshot(label)}
	var untouched = host.actor.get_node("LocalFaceMarks").get_child(0).get_child(0)
	var face_offset: Vector2 = untouched.offset
	var state: Dictionary = host.runtime.get_state().duplicate(true)
	var module = load("res://game/levels/mutsumi/spatial_chapter/visuals/marker_layout.gd").new()
	level.add_child(module)
	module.bind(host)
	for frame in 3: await process_frame
	for label in labels(host): check(snapshot(label)==originals[label.get_instance_id()].facts,"only label offset changes")
	check(untouched.offset == face_offset,"actor face-number labels untouched")
	check(host.runtime.get_state()==state,"bind preserves authoritative state")
	module.bind(null)
	for label in labels(host): check(label.offset==originals[label.get_instance_id()].offset,"unbind restores authored nonzero offset")
	module.bind(host)
	for frame in 3: await process_frame
	module.free()
	for label in labels(host): check(label.offset==originals[label.get_instance_id()].offset,"free restores authored offset")
	module = load("res://game/levels/mutsumi/spatial_chapter/visuals/marker_layout.gd").new()
	level.add_child(module)
	module.bind(host)
	level.reset_level()
	for frame in 4: await process_frame
	check(host.runtime.get_state()==state,"real Reset preserves initial state")
	var new_labels := labels(host)
	check(not new_labels.is_empty(),"reset rebuilds markers")
	module.bind(null)
	for label in new_labels: check(label.offset==Vector2.ZERO,"rebuilt labels retain their own baseline")
	module.bind(host)
	await process_frame
	level.free()
	await process_frame
	check(not is_instance_valid(module),"module lifetime follows its owner")
	FileAccess.open(evidence.path_join("lifecycle.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures},"\t"))
	quit(0 if failures.is_empty() else 1)
