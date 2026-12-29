extends Control
## Quiet chapter divider. Fractions and text carry meaning independently of color.
const Tokens = preload("res://game/shell/visual_01/tokens.gd")
var colors: Dictionary = {}
var completed := 0
var total := 0
var title := ""
var compact := false
var _title: Label
var _count: Label

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size.y = 36 if compact else 74
	_title = Tokens.label(title,16)
	_count = Tokens.label(("%d / %d" if compact else "%d / %d 已完成") % [completed,total],16)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for label in [_title,_count]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.autowrap_mode = TextServer.AUTOWRAP_OFF
		label.clip_text = true
		add_child(label)
	resized.connect(_layout)
	_layout()

func set_palette(value: Dictionary) -> void:
	colors = value
	if is_node_ready(): _layout()

func configure(_unit: float) -> void:
	if is_node_ready(): _layout()

func _layout() -> void:
	if not is_instance_valid(_title): return
	_title.position = Vector2(0,8)
	_title.size = Vector2(size.x,24)
	_count.position = Vector2(0,34)
	_count.size = Vector2(size.x,20)
	if compact:
		_title.position.y = 0
		_title.size.x = size.x-64
		_count.position = Vector2(size.x-64,0)
		_count.size = Vector2(64,24)
	if not colors.is_empty():
		_title.add_theme_color_override("font_color",colors.ink)
		_count.add_theme_color_override("font_color",colors.secondary)
	queue_redraw()

func _draw() -> void:
	if colors.is_empty(): return
	var y := 32 if compact else 66
	draw_line(Vector2(0,y),Vector2(size.x,y),colors.seam,2.0)
	if total > 0 and completed > 0:
		draw_line(Vector2(0,y),Vector2(size.x*clampf(float(completed)/total,0,1),y),colors.accent,2.0)
