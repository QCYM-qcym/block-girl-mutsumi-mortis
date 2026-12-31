extends "res://tests/beta_sprint/mv80_space009/probe.gd"
## Production chapter-one lighting lifecycle, not a full Shell transition.
func run():
	var prior=preload("res://game/levels/mutsumi/batch_01/l01_3d/presenter.gd").new()
	root.add_child(prior)
	prior._build_lighting()
	for i in 12:await process_frame
	await RenderingServer.frame_post_draw
	prior.queue_free()
	for i in 12:await process_frame
	await super.run()
