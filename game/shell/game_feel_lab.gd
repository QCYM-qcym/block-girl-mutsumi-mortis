extends "res://experiments/game_feel_01/host/core_lab.gd"
## Adapter to the verified Core host, not another Runtime or Presenter.
func _ready() -> void:
	super._ready()
	status.hide() # Keep the verified native A/B/Reset controls; replace only debug text.
	var palette := preload("res://game/shell/visual_02/palette.gd")
	var tokens := preload("res://game/shell/visual_01/tokens.gd")
	var colors: Dictionary = palette.colors(0)
	for row in status.get_parent().get_children():
		if not row is HBoxContainer: continue
		row.position = Vector2(24,24)
		row.add_theme_constant_override("separation",8)
		for button in row.get_children():
			button.text = ["地图 A","地图 B","重置"][button.get_index()]
			button.custom_minimum_size = Vector2(84,44)
			button.add_theme_font_override("font",tokens.font(false,520))
			for state in ["normal","hover","pressed","focus"]:
				var box: StyleBoxFlat = tokens.flat(colors.face if state=="normal" else Color("31545c"))
				box.set_corner_radius_all(14)
				box.set_border_width_all(1)
				box.border_color = colors.seam if state=="normal" else colors.accent
				button.add_theme_stylebox_override(state,box)
func reset_level() -> void: reset_lab()
func get_game_feel_runtime() -> Object: return runtime
func set_host_paused(value: bool) -> void:
	# This CanvasLayer owns only the laboratory controls and hidden debug label.
	status.get_parent().visible = not value
	paused=value;runtime.set_paused(value);presenter.set_paused(value)
