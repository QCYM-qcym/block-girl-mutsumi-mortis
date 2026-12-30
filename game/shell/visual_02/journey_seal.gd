extends Control
## Presentation only. The completion view owns the final-level and save gates.
const Palette = preload("res://game/shell/visual_02/palette.gd")
const CENTER := Vector2(24, 24)
const DURATION := 0.48
var _ink: Color = Palette.colors(0).ink
var _surface: Color = Palette.colors(0).accent
var _inner: Color = Palette.colors(1).accent
var _enamel: Color = Palette.colors(0).face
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
	_enamel = colors.face.darkened(0.38)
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

func _draw() -> void:
	var open := smoothstep(0.0, 0.72, _progress)
	var join := smoothstep(0.18, 0.83, _progress)
	var polish := sin(PI * smoothstep(0.56, 1.0, _progress))
	draw_circle(CENTER, 18.0, Color(_enamel, 0.85), true, -1.0, true)
	draw_arc(CENTER, 17.0, 0, TAU, 80, Color(_ink, 0.20), 1.0, true)
	# Five cut stones on each half, opening in pairs from the equator.
	for side in 2:
		var axis := PI if side == 0 else 0.0
		var tint := _surface if side == 0 else _inner
		var span := lerpf(0.12, PI * 0.465, open)
		draw_arc(CENTER, 17.0, axis - span, axis + span, 48, tint, 1.55, true)
		draw_arc(CENTER, 14.4, axis - span * 0.78, axis + span * 0.78,
			36, Color(tint, 0.48), 0.9, true)
		for i in range(-2, 3):
			var start := 0.08 + absf(i) * 0.15
			var reveal := smoothstep(start, start + 0.33, _progress)
			var direction := Vector2.from_angle(axis + i * PI / 5.5)
			var at := CENTER + direction * lerpf(18.5, 20.9, reveal)
			var tip := direction * (2.55 if i == 0 else 2.0)
			var edge := direction.orthogonal() * 1.55
			draw_polygon(PackedVector2Array([at-tip, at+edge, at+tip, at-edge]),
				PackedColorArray([Color(tint, reveal), Color(tint, reveal),
				Color(_ink, reveal), Color(tint, reveal)]))

	# Three facets slide home along their own normals, then catch light once.
	var corners := PackedVector2Array()
	for i in 6:
		corners.append(Vector2.from_angle(i * PI / 3.0 - PI / 2.0) * 11.4)
	var faces := [_ink, _inner, _surface]
	for i in 3:
		var k := (5 + 2 * i) % 6
		var tint: Color = faces[i]
		var pivot := CENTER + corners[(k+1)%6] * (0.22 * (1.0 - join))
		var a := pivot + corners[k]
		var b := pivot + corners[(k+1)%6]
		var c := pivot + corners[(k+2)%6]
		var bright := tint.lerp(_ink, 0.32 * polish)
		var shadow := tint.lerp(_enamel, 0.23 if i == 0 else 0.53)
		draw_polygon(PackedVector2Array([pivot,a,b,c]),
			PackedColorArray([bright,tint,shadow,shadow]))
		draw_polyline(PackedVector2Array([a,b,c]), tint, 1.0, true)
	for i in [1,3,5]:
		draw_line(CENTER, CENTER + corners[i], Color(_enamel, join), 1.15, true)
	for side in [-1, 1]:
		var at := CENTER + Vector2(0, side * 17.0)
		var radius := 2.8 + polish * 1.15
		var star := PackedVector2Array()
		for i in 8:
			star.append(at + Vector2.from_angle(i * PI / 4.0) * radius * (1.0 if i%2 == 0 else 0.37))
		draw_colored_polygon(star, Color(_ink, join))
