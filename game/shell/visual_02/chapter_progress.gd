extends Control
## Quiet chapter divider. Fractions and text carry meaning independently of color.
const Tokens = preload("res://game/shell/visual_01/tokens.gd")
const END_INSET := 7.0
const TITLE_INSET := 18.0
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
	# Reserve the gutter inside this header, never in the scroll container.
	var right := maxf(0.0, size.x - END_INSET)
	var count_width := minf(56.0, right) if compact else right
	_title.position = Vector2(TITLE_INSET, 0 if compact else 8)
	_title.size = Vector2(maxf(0.0, right - TITLE_INSET - (count_width if compact else 0.0)), 24)
	_count.position = Vector2(right - count_width, 0 if compact else 34)
	_count.size = Vector2(count_width, 24 if compact else 20)
	if not colors.is_empty():
		_title.add_theme_color_override("font_color",colors.ink)
		_count.add_theme_color_override("font_color",colors.secondary)
	queue_redraw()

func _draw() -> void:
	if colors.is_empty() or size.x <= TITLE_INSET: return
	# A notched chapter ribbon, with a single light inset once all levels are done.
	var top := 4.0 if compact else 12.0
	var full := total > 0 and completed >= total
	var ribbon: Color = colors.leaf if full else colors.accent
	var origin := Vector2(1, top)
	var outline := PackedVector2Array([Vector2(0,0), Vector2(10,0), Vector2(10,16),
		Vector2(5,12), Vector2(0,16)])
	for i in outline.size(): outline[i] += origin
	draw_colored_polygon(outline, Color(ribbon, 1.0 if full else 0.22))
	outline.append(outline[0])
	draw_polyline(outline, ribbon, 1.0, true)
	if full:
		draw_polyline(PackedVector2Array([origin+Vector2(2,6), origin+Vector2(4,8),
			origin+Vector2(8,4)]), colors.face, 1.6, true)
	else:
		draw_line(origin+Vector2(2,3), origin+Vector2(8,3), ribbon, 1.0, true)

	# One segment per level. The diamond identifies the last earned segment.
	if total <= 0: return
	var y := 32.0 if compact else 66.0
	var width := size.x - END_INSET
	var gap := 5.0
	var step := (width + gap) / total
	if step <= gap: return
	for i in total:
		var start := roundf(i * step)
		var end := roundf((i + 1) * step - gap)
		var earned := i < completed
		var tint: Color = colors.accent if earned else colors.seam
		draw_line(Vector2(start,y), Vector2(end,y), tint, 2.0)
		if earned and i == completed - 1:
			var at := Vector2(end - 3.0,y)
			draw_colored_polygon(PackedVector2Array([at+Vector2.LEFT*3, at+Vector2.UP*3,
				at+Vector2.RIGHT*3, at+Vector2.DOWN*3]), colors.ink)
