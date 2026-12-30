extends Control
## A single presentation of the two completed chapters. No progress or input state.
const Palette = preload("res://game/shell/visual_02/palette.gd")
const CENTER := Vector2(24, 24)
const DURATION := 0.42
var _ink: Color = Palette.colors(0).ink
var _surface: Color = Palette.colors(0).accent
var _inner: Color = Palette.colors(1).accent
var _progress := 0.0

func _init() -> void:
	custom_minimum_size = Vector2(48, 48)
	size = custom_minimum_size
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	set_process(false)

func configure(colors: Dictionary, reduced: bool) -> void:
	_ink = colors.ink
	_surface = Palette.colors(0).accent.lerp(colors.accent, 0.12)
	_inner = Palette.colors(1).accent.lerp(colors.accent, 0.12)
	if reduced:
		_progress = 1.0
	set_process(_progress < 1.0)
	queue_redraw()

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_progress = minf(1.0, _progress + delta / DURATION)
	set_process(_progress < 1.0)
	queue_redraw()

func _diamond(at: Vector2, radius: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		at + Vector2.UP * radius, at + Vector2.RIGHT * radius,
		at + Vector2.DOWN * radius, at + Vector2.LEFT * radius]), color)

func _draw() -> void:
	var ease := 1.0 - pow(1.0 - _progress, 3.0)
	var span := lerpf(0.24, PI / 2.0, ease)
	for side in 2:
		var axis := PI if side == 0 else 0.0
		var tint := _surface if side == 0 else _inner
		draw_arc(CENTER, 17.0, axis - span, axis + span, 48, tint, 1.4, true)
		draw_arc(CENTER, 14.6, axis - span * 0.75, axis + span * 0.75,
			32, Color(tint, 0.48), 0.85, true)
		for i in range(-2, 3):
			var direction := Vector2.from_angle(axis + i * PI / 6.0)
			var at := CENTER + direction * 20.6
			var mark := Color(tint, smoothstep(0.0, 0.42, ease - absf(i) * 0.19))
			if i == 0:
				_diamond(at, 2.0, mark)
			else:
				draw_circle(at, 1.25, mark, true, -1.0, true)
	for sign_y in [-1, 1]:
		_diamond(CENTER + Vector2(0, 17 * sign_y), 2.2, Color(_ink, ease))

	# Three translucent facets share one ink outline and a Y-shaped seam.
	var corners := PackedVector2Array()
	for i in 6:
		corners.append(CENTER + Vector2.from_angle(i * PI / 3.0 - PI / 2.0) * 10.8)
	var fills := [Color(_ink, 0.28), Color(_inner, 0.32), Color(_surface, 0.48)]
	for i in 3:
		var k := (5 + 2 * i) % 6
		draw_colored_polygon(PackedVector2Array([CENTER, corners[k], corners[(k+1)%6],
			corners[(k+2)%6]]), fills[i])
		draw_line(CENTER, corners[k], _ink, 1.2, true)
	corners.append(corners[0])
	draw_polyline(corners, _ink, 1.35, true)
