extends "res://game/shell/visual_01/hud.gd"
## Native chapter HUD. Labels mirror the level, including its hint timer and feedback.
const Palette = preload("res://game/shell/visual_02/palette.gd")
const ExtraHint = preload("res://game/shell/visual_02/extra_hint.gd")
const Glyphs = preload("res://game/shell/visual_02/lucide/glyphs.gd")
const DIRECTIONS := ["北", "东", "南", "西"]
var world_layer := -1
var _quadrant := 0
var _contrast := false
var _options := {"hint_strength":1, "input_hints":true, "contrast":false}
var _palette: Dictionary
var _icons := {}
var _header := Rect2()
var _unit := 1.0
var _last: Array = []
var enhanced_hints := false

class Cue extends Label:
	var display_text: String:
		get: return text

func _create_strip() -> Control:
	var cue := Cue.new()
	cue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cue.add_theme_font_override("font", Tokens.font(false,550))
	cue.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return cue

func _ready() -> void:
	super._ready()
	for key in Glyphs.SVG:
		var image := Image.new()
		if image.load_svg_from_string(Glyphs.SVG[key].replace("currentColor","#ffffff"), 3.0) == OK:
			_icons[key] = ImageTexture.create_from_image(image)
	hint_label.hide()
	for item in [title_label, world_label, objective_label, _strip, footer, feedback_label]:
		item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		item.add_theme_font_override("font", Tokens.font(item == title_label, 650 if item == title_label else 520))
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func apply_accessibility(options: Dictionary) -> void:
	for key in _options:
		if options.has(key): _options[key] = options[key]
	sync()

func sync() -> void:
	if not is_instance_valid(level) or not is_node_ready(): return
	var spatial := level.has_method("get_hint_presentation")
	var page: Dictionary = level.get_hint_presentation() if spatial else _options
	enhanced_hints = page.hint_strength == 2
	var layer_id := int(level.get_presentation_world())
	var camera := int(page.camera_quadrant if spatial else level.view.current)
	var cue: String = page.hint if spatial else level.hints.text
	var opacity: float = float(page.hint_visible) if spatial else level.hints.alpha
	hint_label.text = cue
	hint_label.modulate.a = opacity
	_strip.modulate.a = opacity if page.hint_strength > 0 and (spatial or page.input_hints) else 0.0
	var title: String = page.title if spatial else level.content.display_title
	var objective: String = page.objective if spatial else level.hints.objective(level.mover, level.view)
	var feedback: String = page.feedback if spatial else (level.feedback.text if level.feedback.visible else "")
	var controls: String = page.controls if spatial else level.footer.text
	var contact := int(page.get("contact_face",0))
	var upper := int(page.get("upper_face",0))
	var extra := ""
	if enhanced_hints and _strip.modulate.a > 0.0 and feedback.is_empty():
		extra = ExtraHint.describe(level, spatial, layer_id, cue)
	var signature := [layer_id, camera, title, objective, feedback, controls, cue, page.contrast, page.input_hints, contact, upper, extra, _strip.modulate.a > 0]
	if _last == signature: return
	_last = signature
	world_layer = layer_id
	_quadrant = camera
	_contrast = page.contrast
	_palette = Palette.colors(world_layer, _contrast)
	title_label.text = title
	var world: String = level.get_world_label() if spatial else ("表世界 · 若叶睦" if world_layer == 0 else "里世界 · Mortis")
	var gap := "  /  " if upper > 0 else "     /     "
	world_label.text = world + gap + DIRECTIONS[camera] + "向"
	if upper > 0: world_label.text += gap + "朝上  %d" % upper
	if contact > 0: world_label.text += gap + "朝下  %d" % contact
	objective_label.text = objective
	_strip.text = cue
	if not spatial:
		if cue == "Space": _strip.text = "Space    切换世界"
		elif cue == "W A S D": _strip.text = "W A S D    翻滚移动"
		elif cue.begins_with("Q / E"): _strip.text = "Q / E    转动视角 · 鼠标左右拖动"
	if not extra.is_empty(): _strip.text += "\n" + extra
	footer.text = controls
	footer.visible = page.input_hints
	feedback_label.text = feedback
	feedback_label.visible = not feedback.is_empty()
	for item in [title_label, objective_label, footer, feedback_label, _strip, world_label]:
		item.add_theme_color_override("font_color", _palette.accent if item == world_label else _palette.ink)
	_layout()

func _box(color: Color, radius: int, edge: Color) -> StyleBoxFlat:
	var box := Tokens.flat(color)
	box.set_corner_radius_all(radius)
	box.set_border_width_all(1)
	box.border_color = edge
	box.shadow_color = Color(0.02,0.04,0.12,0.13)
	box.shadow_size = 5
	box.shadow_offset = Vector2(0,3)
	return box

func _fit(item: Label, pixels: int, max_width: float, padding: Vector2 = Vector2.ZERO, indent: int = 0) -> Vector2:
	var font: Font = item.get_theme_font("font")
	item.add_theme_font_size_override("font_size",pixels)
	var width := ceilf(font.get_multiline_string_size(item.text,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x) + 4
	var box: StyleBox = _box(_palette.face, 18, _palette.seam) if padding != Vector2.ZERO else StyleBoxEmpty.new()
	box.content_margin_left = padding.x + indent
	box.content_margin_right = padding.x
	box.content_margin_top = padding.y
	box.content_margin_bottom = padding.y
	item.add_theme_stylebox_override("normal", box)
	item.size = Vector2(minf(max_width, width + padding.x*2 + indent),1)
	item.update_minimum_size()
	item.size.y = item.get_combined_minimum_size().y
	return item.size

func _layout() -> void:
	if not is_inside_tree() or _palette.is_empty(): return
	var area := get_viewport().get_visible_rect().size
	_unit = clampf(minf(area.x/1280,area.y/720),1.0,1.42)
	var pad := roundf(18*_unit)
	var start := Vector2(pad,pad)
	var width := minf(area.x - 260,650*_unit)
	_fit(title_label,roundi(22*_unit),width-80)
	_fit(world_label,roundi(14*_unit),width-80)
	_fit(objective_label,roundi(16*_unit),width-36)
	title_label.position = start + Vector2(72,7)*_unit
	world_label.position = title_label.position + Vector2(0,title_label.size.y)
	objective_label.position = Vector2(pad*2,world_label.position.y + world_label.size.y + 6*_unit)
	var heading := maxf(world_label.size.x,title_label.size.x)+72*_unit+pad
	_header = Rect2(start,Vector2(maxf(heading,objective_label.size.x+pad*2),objective_label.position.y+objective_label.size.y+11*_unit-pad))
	var rail := area.x - 2*pad
	_fit(footer,roundi(15*_unit),rail,Vector2(18,6)*_unit)
	footer.position = Vector2((area.x-footer.size.x)/2,area.y-pad-footer.size.y)
	_fit(feedback_label,roundi(16*_unit),rail,Vector2(16,5)*_unit)
	var bottom := footer.position.y if footer.visible else area.y-pad
	feedback_label.position = Vector2((area.x-feedback_label.size.x)/2,bottom-feedback_label.size.y-6)
	_fit(_strip,roundi(18*_unit),rail,Vector2(18,8)*_unit,roundi(28*_unit))
	_strip.position = Vector2((area.x-_strip.size.x)/2,feedback_label.position.y-_strip.size.y-6)
	# Keep the lower playfield clear when a short cue and a rejection fit
	# on the same line. Wrapped guidance still gets its own full-width row.
	var combined := _strip.size.x + feedback_label.size.x + 8*_unit
	if feedback_label.visible and _strip.modulate.a > 0 and combined <= rail and _strip.get_line_count() == 1:
		var row_height := maxf(_strip.size.y, feedback_label.size.y)
		var center_y := bottom - 8*_unit - row_height/2
		_strip.position = Vector2((area.x-combined)/2, center_y-_strip.size.y/2).round()
		feedback_label.position = Vector2(_strip.position.x+_strip.size.x+8*_unit, center_y-feedback_label.size.y/2).round()
	if not feedback_label.visible:
		# The vacant feedback slot can sit beside the cue without reserving a row.
		feedback_label.size = Vector2.ZERO
		feedback_label.position = Vector2(pad,bottom-3)
		_strip.position.y = bottom-_strip.size.y-10
	if not _strip.draw.is_connected(_draw_hint_glyph): _strip.draw.connect(_draw_hint_glyph)
	_decor.queue_redraw()
	_strip.queue_redraw()

func _draw_hint_glyph() -> void:
	if _icons.has("lightbulb"):
		_strip.draw_texture_rect(_icons.lightbulb,Rect2(15*_unit,(_strip.size.y-21*_unit)/2,21*_unit,21*_unit),false,_palette.accent)

func _draw_panels() -> void:
	if _palette.is_empty(): return
	_decor.draw_style_box(_box(_palette.face,roundi(19*_unit),_palette.seam),_header)
	var center := _header.position + Vector2(36,33)*_unit
	_draw_compass(center)
	var key := "moon" if world_layer == 1 else "sun"
	if _icons.has(key):
		_decor.draw_texture_rect(_icons[key],Rect2(center-Vector2.ONE*12*_unit,Vector2.ONE*24*_unit),false,_palette.accent)

func _draw_compass(center: Vector2) -> void:
	# Same fixed N/E/S/W order as the caption, with a shaped pointer
	# so the active quarter is readable without hue discrimination.
	_decor.draw_circle(center, 24*_unit, _palette.edge)
	_decor.draw_arc(center, 18*_unit, 0, TAU, 64, _palette.seam, _unit, true)
	for i in range(16):
		var angle := -PI/2 + i*TAU/16
		var outward := Vector2.from_angle(angle)*_unit
		if i == _quadrant*4:
			var tangent := outward.orthogonal()
			_decor.draw_arc(center, 24*_unit, angle-0.51, angle+0.51, 24, _palette.accent, 2*_unit, true)
			_decor.draw_colored_polygon(PackedVector2Array([
				center + outward*28, center + outward*21 + tangent*4,
				center + outward*21 - tangent*4]), _palette.ink)
		else:
			var cardinal := i%4 == 0
			_decor.draw_line(center + outward*21, center + outward*(26 if cardinal else 23),
				_palette.secondary if cardinal else _palette.seam, _unit*(2 if cardinal else 1), true)
