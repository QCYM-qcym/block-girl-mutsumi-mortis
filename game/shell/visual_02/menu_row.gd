extends "res://game/feel/ui/motion_row.gd"
## Native Button/focus/press lifecycle inherited from the existing controls.
const Palette = preload("res://game/shell/visual_02/palette.gd")
const FLOATING_SHORTCUT := &"shell_floating_shortcut"
var presentation_colors: Dictionary = Palette.colors(0)
var completed := false
var recent := false
var unavailable := false
var floating_surface := false

func set_floating_surface(value: bool) -> void:
 if value == floating_surface: return
 floating_surface = value
 if value: add_to_group(FLOATING_SHORTCUT)
 else: remove_from_group(FLOATING_SHORTCUT)
 if is_node_ready(): _layout()

func set_palette(value: Dictionary) -> void:
 presentation_colors = value.duplicate()
 if is_node_ready(): _layout()

func _layout() -> void:
 if not is_instance_valid(_title): return
 var unit: float = clampf(scale_unit,0.8,1.3)
 _title.text = display_text
 _detail.text = detail
 _number.text = number
 for label in [_title,_detail,_number]:
  label.add_theme_font_override("font",Tokens.font(false))
  label.add_theme_color_override("font_color",presentation_colors.disabled if disabled else Color("f0f5ed") if floating_surface else presentation_colors.ink)
 _title.add_theme_font_size_override("font_size",maxi(16,roundi(22*unit)))
 _detail.add_theme_font_size_override("font_size",maxi(16,roundi(16*unit)))
 _number.add_theme_font_size_override("font_size",maxi(13,roundi(14*unit)))
 var left: float = 66*unit
 if catalog_row:
  left = 63*unit
  _number.position = Vector2(8,0)*unit
  _number.size = Vector2(38*unit,size.y)
  _number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
 _title.position = Vector2(left,_press_amount)
 _title.size = Vector2(maxf(1,size.x-left-8),size.y if detail.is_empty() else size.y*.59)
 _title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
 _title.max_lines_visible = 1
 _title.autowrap_mode = TextServer.AUTOWRAP_OFF
 _detail.position = Vector2(left,size.y*.59+_press_amount)
 _detail.size = Vector2(maxf(1,size.x-left-8),size.y*.38)
 _detail.visible = not detail.is_empty()
 _number.visible = catalog_row
 for label in [_title,_detail,_number]: label.mouse_filter = Control.MOUSE_FILTER_IGNORE
 _canvas.queue_redraw()

func _draw_row() -> void:
 var unit: float = clampf(scale_unit,0.8,1.3)
 var colour: Color = presentation_colors.disabled if disabled else presentation_colors.secondary
 if floating_surface:
  _canvas.draw_style_box(_floating_style(),Rect2(Vector2.ZERO,size))
  if not disabled: colour = Color("f0f5ed")
 elif (is_hovered() or has_focus()) and not disabled:
  _canvas.draw_rect(Rect2(Vector2.ZERO,size),presentation_colors.hover)
 if catalog_row:
  _canvas.draw_line(Vector2(0,size.y),Vector2(size.x,size.y),presentation_colors.seam,1)
  var center := Vector2(45*unit,size.y/2)
  if recent:
   _canvas.draw_rect(Rect2(Vector2.ZERO,Vector2(2,size.y)),presentation_colors.accent)
  if completed and not unavailable:
   _canvas.draw_polyline(PackedVector2Array([center+Vector2(-5,0),center+Vector2(-1,4),center+Vector2(6,-5)]),colour,1.5,true)
  elif disabled:
   _canvas.draw_rect(Rect2(center-Vector2(4,1),Vector2(8,7)),colour,false,1.2)
   _canvas.draw_arc(center-Vector2(0,1),3,PI,TAU,12,colour,1.2,true)
  else:
   _canvas.draw_circle(center,2,colour)
 else:
  var centre := Vector2(24*unit,size.y/2+_press_amount)
  var radius: float = 19*unit
  _canvas.draw_circle(centre,radius,presentation_colors.edge)
  _canvas.draw_arc(centre,radius,0,TAU,48,presentation_colors.accent if has_focus() and not disabled else presentation_colors.seam,1.2,true)
  # The floating perspective shortcut has no Host-supplied glyph.
  var icon := Tokens.icon("steps") if floating_surface and not glyph else glyph
  if icon:
   _canvas.draw_texture_rect(Palette.white_icon(icon),Rect2(centre-Vector2.ONE*12*unit,Vector2.ONE*24*unit),false,colour)
 if has_focus() and not disabled and not floating_surface:
  _canvas.draw_line(Vector2(1,size.y-1),Vector2(size.x-1,size.y-1),presentation_colors.accent,2.0)

func _floating_style() -> StyleBoxFlat:
 var style := StyleBoxFlat.new()
 style.bg_color = Color(0.035,0.055,0.085,0.92)
 style.border_color = presentation_colors.seam
 style.set_border_width_all(1)
 if not disabled:
  if is_hovered():
   style.bg_color = style.bg_color.blend(presentation_colors.hover)
   style.border_color = presentation_colors.accent
  if has_focus():
   style.border_color = presentation_colors.accent
   style.set_border_width_all(2)
 style.set_corner_radius_all(8)
 return style
