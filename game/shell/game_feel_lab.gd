extends "res://experiments/game_feel_01/host/core_lab.gd"
## Adapter to the verified Core host, not another Runtime or Presenter.
var _guide: Label

func _ready() -> void:
	super._ready()
	status.hide() # Keep the verified native A/B/Reset controls; replace only debug text.
	var palette := preload("res://game/shell/visual_02/palette.gd")
	var tokens := preload("res://game/shell/visual_01/tokens.gd")
	var colors: Dictionary = palette.colors(0)
	_guide = tokens.label("", 18)
	_guide.name = "LabGuide"
	_guide.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_guide.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_guide.add_theme_color_override("font_color", colors.ink)
	var backing: StyleBoxFlat = tokens.flat(colors.face)
	backing.set_corner_radius_all(20)
	_guide.add_theme_stylebox_override("normal", backing)
	status.get_parent().add_child(_guide)
	_guide.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_guide.offset_left = -220
	_guide.offset_right = 220
	_guide.offset_top = -74
	_guide.offset_bottom = -30
	_update_status("NONE")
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
func _update_status(reason: String) -> void:
	super._update_status(reason)
	if not is_instance_valid(_guide) or runtime == null or not runtime.is_loaded(): return
	var state: Dictionary = runtime.get_state()
	var level: Dictionary = runtime.get_level()
	var goal: Dictionary = Goal.is_goal(level, state)
	if goal.ok and goal.is_goal:
		_guide.text = "已抵达终点　·　切换地图或按 R 重试"
		return
	var face := Geometry.face_id(state.player.location.cube_id, state.player.location.face)
	for edge in level.perspective_falls:
		if edge.source_face_id == face:
			_guide.text = "Q / E 转动视角　·　按 F 尝试从边缘落下"
			return
	_guide.text = "用方向键翻滚，抵达绿色终点"

func reset_level() -> void: reset_lab()
func get_game_feel_runtime() -> Object: return runtime
func set_host_paused(value: bool) -> void:
	# This CanvasLayer owns only the laboratory controls and hidden debug label.
	status.get_parent().visible = not value
	paused=value;runtime.set_paused(value);presenter.set_paused(value)
