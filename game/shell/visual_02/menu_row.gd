extends "res://game/feel/ui/motion_row.gd"
## Native Button/focus/press lifecycle inherited from the existing controls.
const Palette = preload("res://game/shell/visual_02/palette.gd")
const FLOATING_SHORTCUT := &"shell_floating_shortcut"
var presentation_colors: Dictionary = Palette.colors(0)
var completed := false
var recent := false
var unavailable := false
var floating_surface := false
var _main_action := false

func _ready() -> void:
 # Shell rebuilds the rows for each page. Only the main page's own body
 # gets the ink treatment, never the floating shortcut or settings footer.
 var page := get_canvas_layer_node()
 _main_action = (page != null and "screen" in page and page.get("screen") == "main"
  and page.get("body") == get_parent())
 super._ready()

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
 var emphasis := 0.0
 if _main_action and not disabled:
  # Use the inherited 120 ms focus ramp. Reduced Motion sets it immediately.
  emphasis = maxf(_focus_amount,0.65 if has_focus() else 0.0)
  if is_hovered(): emphasis = maxf(emphasis,0.42)
  if emphasis > 0:
   _draw_wash(unit,emphasis)
   colour = colour.lerp(presentation_colors.ink,emphasis)
 if floating_surface:
  _canvas.draw_style_box(_floating_style(),Rect2(Vector2.ZERO,size))
  if not disabled: colour = Color("f0f5ed")
 elif not _main_action and (is_hovered() or has_focus()) and not disabled:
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
  var fill: Color = presentation_colors.edge
  var rim: Color = presentation_colors.accent if has_focus() and not disabled else presentation_colors.seam
  if emphasis > 0:
   var accent: Color = presentation_colors.accent
   fill = fill.lerp(accent,0.20*emphasis)
   rim = rim.lerp(accent,emphasis)
   _draw_orbit(centre,unit,accent,emphasis)
  _canvas.draw_circle(centre,radius,fill)
  _canvas.draw_arc(centre,radius,0,TAU,48,rim,1.2,true)
  # The floating perspective shortcut has no Host-supplied glyph.
  var icon := Tokens.icon("steps") if floating_surface and not glyph else glyph
  if icon:
   _canvas.draw_texture_rect(Palette.white_icon(icon),Rect2(centre-Vector2.ONE*12*unit,Vector2.ONE*24*unit),false,colour)
 if has_focus() and not disabled and not floating_surface and not _main_action:
  _canvas.draw_line(Vector2(1,size.y-1),Vector2(size.x-1,size.y-1),presentation_colors.accent,2.0)

func _draw_orbit(centre: Vector2, unit: float, accent: Color, strength: float) -> void:
 var r := (22.4-0.5*_press_amount)*unit
 var light := Color(accent,strength)
 _canvas.draw_arc(centre,r-0.7*unit,0,TAU,64,Color(accent,0.12*strength),3.0*unit,true)
 # Offset the two strokes slightly, like a second pass of a fine nib.
 _canvas.draw_arc(centre,r,0.10,2.12*strength+0.55,32,light,1.1*unit,true)
 _canvas.draw_arc(centre+Vector2(0.4,-0.4)*unit,r,2.96,3.6+1.42*strength,32,light,unit,true)
 if has_focus():
  _draw_glint(centre+Vector2(18,-14)*unit,unit*strength,presentation_colors.ink)
  _canvas.draw_circle(centre+Vector2(-21.5,4)*unit,1.6*unit,accent,true,-1,true)

func _draw_glint(at: Vector2, unit: float, tint: Color) -> void:
 var points := PackedVector2Array()
 for offset in [Vector2(0,-6),Vector2(1.5,-1.6),Vector2(5,0),Vector2(1.5,1.6),
                Vector2(0,6),Vector2(-1.5,1.6),Vector2(-5,0),Vector2(-1.5,-1.6)]:
  points.append(at+offset*unit)
 _canvas.draw_colored_polygon(points,tint)

func _draw_wash(unit: float, strength: float) -> void:
 var accent: Color = presentation_colors.accent
 var mid := size.y*0.5+_press_amount
 var font := _title.get_theme_font("font")
 var pixels := _title.get_theme_font_size("font_size")
 var text_end := _title.position.x+font.get_string_size(_title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x
 var end := minf(size.x-6*unit,text_end+76*unit)
 # Feather both edges of the wash. Keep its bright end under the icon.
 var clear := Color(accent,0)
 var height := size.y*0.44
 for side in [-1.0,1.0]:
  for band in 4:
   var t := band/4.0
   var y: float = mid+side*height*t
   var y2: float = mid+side*height*(t+0.25)
   var near := Color(accent,0.27*strength*(1.0-smoothstep(0.0,1.0,t)))
   var far := Color(accent,0.27*strength*(1.0-smoothstep(0.0,1.0,t+0.25)))
   _canvas.draw_primitive(PackedVector2Array([Vector2(25*unit,y),Vector2(end,y),Vector2(end,y2),Vector2(25*unit,y2)]),
    PackedColorArray([near,clear,clear,far]),PackedVector2Array())
 if not has_focus(): return
 var tip := Vector2(text_end+15*unit,mid+16*unit)
 if detail.is_empty():
  var points := PackedVector2Array()
  var tones := PackedColorArray()
  for i in 17:
   var t := i/16.0
   var rise := 5.5*sin(t*PI)+1.7*sin(2*t*PI)
   points.append(Vector2(lerpf(38*unit,tip.x,t),mid+(15+rise)*unit))
   tones.append(Color(accent,strength*(0.96-0.70*t)))
  _canvas.draw_polyline_colors(points,tones,1.35*unit,true)
 else:
  # Two-line Continue keeps its subtitle clear of the ornament.
  tip.y = _title.position.y+_title.size.y*0.5
 if tip.x+8*unit >= size.x: return
 _draw_glint(tip,0.84*unit*strength,accent)
 for i in 8:
  var fade := (1.0-i/8.0)*strength
  for j in range(-2,3):
   var pos := tip+Vector2(8+6*i+abs(j%2)*3,5*j-i*0.7)*unit
   if pos.x < size.x-2 and pos.y < size.y-2:
    _canvas.draw_circle(pos,unit*(0.5+0.8*fade),Color(accent,fade*(0.65-0.24*abs(j))),true,-1,true)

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
