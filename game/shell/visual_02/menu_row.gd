extends "res://game/feel/ui/motion_row.gd"
## Native Button/focus/press lifecycle inherited from the existing controls.
const Palette = preload("res://game/shell/visual_02/palette.gd")
const FLOATING_SHORTCUT := &"shell_floating_shortcut"
var presentation_colors: Dictionary = Palette.colors(0)
var completed := false
var recent := false
var unavailable := false
var floating_surface := false
var pause_chip := false
var _main_action := false
var compact_detail := ""
var _hover_amount := 0.0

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

func _animate_focus() -> void:
 super._animate_focus()
 if not (_main_action or catalog_row): return
 # Share the inherited focus tween and its cancellation on reduced motion.
 var target := 1.0 if is_hovered() and not disabled else 0.0
 if reduced_motion:
  _hover_amount = target
 elif _hover_amount != target:
  _focus_tween.parallel().tween_method(func(value: float): _hover_amount = value, _hover_amount, target, 0.12)

func _animate_press(value: float, seconds: float) -> void:
 super._animate_press(value,seconds)
 # With travel disabled, the pressed colour still needs both redraws.
 if catalog_row and reduced_motion: _canvas.queue_redraw()

func _fit_text(label: Label, preferred: int, available: float) -> void:
 var font := label.get_theme_font("font")
 var points := preferred
 while points > 16 and font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x > available - 2:
  points -= 1
 label.add_theme_font_size_override("font_size",points)

func _layout() -> void:
 if not is_instance_valid(_title): return
 var unit: float = clampf(scale_unit,0.8,1.3)
 _title.text = display_text
 _detail.text = detail
 _number.text = number
 var ink: Color = presentation_colors.ink
 var muted: Color = presentation_colors.disabled
 if _main_action or catalog_row:
  muted = muted.lerp(presentation_colors.secondary,0.62 if catalog_row else 0.42)
 for label in [_title,_detail,_number]:
  label.add_theme_font_override("font",Tokens.font(false))
  label.add_theme_color_override("font_color",muted if disabled else Color("f0f5ed") if floating_surface else ink)
 if _main_action:
  for label in [_title,_detail]:
   label.add_theme_color_override("font_shadow_color",Color(presentation_colors.face.darkened(0.72),0.84))
   label.add_theme_constant_override("shadow_offset_x",0)
   label.add_theme_constant_override("shadow_offset_y",1)
 _number.add_theme_font_size_override("font_size",maxi(13,roundi(14*unit)))
 var left: float = 66*unit
 if catalog_row:
  left = 63*unit
  _number.position = Vector2(8*unit,_press_amount)
  _number.size = Vector2(38*unit,size.y)
  _number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
  _number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
  _number.add_theme_font_override("font",Tokens.font(false,550))
  if not disabled and not unavailable:
   if completed:
    var state: Color = presentation_colors.secondary
    _detail.add_theme_color_override("font_color",state.lerp(presentation_colors.accent,0.76))
   else:
    _number.add_theme_color_override("font_color",Color(presentation_colors.face,1))
    _detail.add_theme_color_override("font_color",presentation_colors.accent)
 _fit_text(_title,maxi(16,roundi(22*unit)),size.x-left-8)
 if not compact_detail.is_empty() and _detail.get_theme_font("font").get_string_size(detail,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x > size.x-left-10:
  _detail.text = compact_detail
 _fit_text(_detail,maxi(16,roundi(16*unit)),size.x-left-8)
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
 var focus := 0.0
 if (_main_action or catalog_row) and not disabled:
  # The keyboard cue is always distinct from a simultaneous pointer hover.
  focus = maxf(_focus_amount,0.36 if has_focus() else 0.0)
  emphasis = maxf(focus,0.46*_hover_amount)
  if emphasis > 0.001:
   _draw_wash(unit,emphasis)
   colour = colour.lerp(presentation_colors.ink,emphasis)
 if catalog_row:
  _draw_level(unit,focus,emphasis)
  return
 if pause_chip:
  var surface := _floating_style()
  surface.bg_color = presentation_colors.face
  if is_hovered(): surface.bg_color = surface.bg_color.blend(presentation_colors.hover)
  if is_pressed(): surface.bg_color = surface.bg_color.darkened(0.12)
  surface.set_corner_radius_all(int(size.y / 2))
  surface.shadow_color = Color(0.01,0.04,0.07,0.18)
  surface.shadow_size = 4
  _canvas.draw_style_box(surface,Rect2(Vector2.ZERO,size))
  colour = presentation_colors.accent
 elif floating_surface:
  _canvas.draw_style_box(_floating_style(),Rect2(Vector2.ZERO,size))
  if not disabled: colour = Color("f0f5ed")
 elif not _main_action and (is_hovered() or has_focus()) and not disabled:
  _canvas.draw_rect(Rect2(Vector2.ZERO,size),presentation_colors.hover)
 var centre := Vector2(26 if pause_chip else 24*unit,size.y/2+_press_amount)
 var radius: float = 19*unit
 var fill: Color = presentation_colors.edge
 var rim: Color = presentation_colors.accent if has_focus() and not disabled else presentation_colors.seam
 if _main_action and not disabled:
  var accent: Color = presentation_colors.accent
  fill = fill.lerp(accent,0.18*emphasis)
  rim = rim.lerp(accent,emphasis)
  if has_focus():
   fill = accent.lerp(presentation_colors.ink,0.16*focus)
   colour = Color(presentation_colors.face,1)
  if emphasis > 0.001: _draw_orbit(centre,unit,accent,emphasis)
 _canvas.draw_circle(centre,radius,fill,true,-1,_main_action)
 _canvas.draw_arc(centre,radius,0,TAU,48,rim,1.2,true)
 if _main_action and not disabled:
  var shade := Color(presentation_colors.face,0.48) if has_focus() else Color(presentation_colors.accent,0.34)
  _canvas.draw_arc(centre,16.4*unit,3.42,5.44,22,Color(presentation_colors.ink,0.40+0.52*focus),unit,true)
  _canvas.draw_arc(centre,16.4*unit,0.23,1.36,16,shade,unit,true)
  if focus > 0.001: _draw_flourish(unit,focus)
 # The floating perspective shortcut has no Host-supplied glyph.
 var icon := Tokens.icon("steps") if floating_surface and not glyph else glyph
 if icon:
  _canvas.draw_texture_rect(Palette.white_icon(icon),Rect2(centre-Vector2.ONE*12*unit,Vector2.ONE*24*unit),false,colour)
 if has_focus() and not disabled and not floating_surface and not _main_action and not pause_chip:
  _canvas.draw_line(Vector2(1,size.y-1),Vector2(size.x-1,size.y-1),presentation_colors.accent,2.0)

func _draw_level(unit: float, focus: float, emphasis: float) -> void:
 var accent: Color = presentation_colors.accent
 var seam: Color = presentation_colors.seam
 var edge := Color(presentation_colors.face,1)
 var center := Vector2(27*unit,size.y*0.5+_press_amount)
 var locked := disabled or unavailable
 var focused := has_focus() and not locked
 var held := not locked and get_draw_mode() in [Button.DRAW_PRESSED,Button.DRAW_HOVER_PRESSED]
 # Focus marks the Enter target. Hover and progress never borrow the outline.
 if emphasis > 0.001 or held:
  var band := Tokens.flat(Color(accent,0.15 if held else 0.08*emphasis))
  band.set_corner_radius_all(roundi(10*unit))
  if focused:
   band.set_border_width_all(2 if held else 1)
   band.border_color = presentation_colors.ink if held else accent
  # Leave a narrow gutter alongside the scrollbar at the smallest width.
  _canvas.draw_style_box(band,Rect2(Vector2.ZERO,size-Vector2(4*unit,0)).grow(-1))
 if not focused:
  var y := size.y-2
  var tint := Color(seam,seam.a*(1.0-focus))
  _canvas.draw_polyline_colors(PackedVector2Array([Vector2(2,y),Vector2(60*unit,y),Vector2(size.x*0.72,y),Vector2(size.x-3,y)]),
   PackedColorArray([Color(tint,0),tint,Color(tint,tint.a*0.68),Color(tint,0)]),1.0,true)
 if emphasis > 0.001: _draw_orbit(center,unit,accent,emphasis)
 # The number stays filled on playable, unfinished levels even when
 # browsing earlier clears. The stamp and bookmark encode separate states.
 var radius := 19.0*unit
 if locked:
  for i in 6:
   var start := i*TAU/6.0
   _canvas.draw_arc(center,radius,start+0.08,start+0.96,12,seam,1.25*unit,true)
 else:
  var fill := Color(accent,0.10) if completed else accent.lerp(presentation_colors.ink,0.22*emphasis)
  _canvas.draw_circle(center,radius,fill,true,-1,true)
  _canvas.draw_arc(center,radius,0,TAU,48,accent,1.2*unit,true)
  _canvas.draw_arc(center,16*unit,3.45,5.36,24,Color(presentation_colors.ink,0.56),unit,true)
 var mark := center+Vector2(15,14)*unit
 _canvas.draw_circle(mark,10.5*unit,edge,true,-1,true)
 if locked:
  var lock: Color = _number.get_theme_color("font_color")
  _canvas.draw_rect(Rect2(mark-Vector2(5,1)*unit,Vector2(10,7)*unit),lock)
  _canvas.draw_arc(mark-Vector2(0,1)*unit,3.6*unit,PI,TAU,16,lock,1.65*unit,true)
  _canvas.draw_circle(mark+Vector2(0,2)*unit,1.3*unit,edge,true,-1,true)
 elif completed:
  _canvas.draw_circle(mark,8.6*unit,accent,true,-1,true)
  _canvas.draw_polyline(PackedVector2Array([mark+Vector2(-4,0)*unit,mark+Vector2(-1,3)*unit,
   mark+Vector2(4.5,-3.5)*unit]),edge,2.0*unit,true)
 else:
  _canvas.draw_arc(mark,8.1*unit,0,TAU,32,accent,1.15*unit,true)
  _canvas.draw_colored_polygon(PackedVector2Array([mark+Vector2(-2.4,-4.3)*unit,
   mark+Vector2(4.3,0)*unit,mark+Vector2(-2.4,4.3)*unit]),presentation_colors.ink)
 # Recent is orthogonal to both completion and focus. Keep the folded
 # bookmark on the status line, away from the longest level titles.
 if recent:
  var flag := Vector2(size.x-20*unit,size.y*0.71)
  if _text_end(_detail)+10*unit > flag.x: return
  var leaf: Color = presentation_colors.leaf
  var points := PackedVector2Array()
  for offset in [Vector2(-6,-9),Vector2(6,-9),Vector2(6,10),Vector2(0,5),Vector2(-6,10)]:
   points.append(flag+offset*unit)
  _canvas.draw_colored_polygon(points,leaf)
  _canvas.draw_line(flag+Vector2(-5,-7)*unit,flag+Vector2(5,-7)*unit,Color(edge,0.46),unit,true)
  _canvas.draw_circle(flag-Vector2(0,1)*unit,1.9*unit,edge,true,-1,true)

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
 var end := size.x-2*unit
 var peak := (27 if catalog_row else 24)*unit
 # Fade in behind the badge as well as out toward the title.
 var clear := Color(accent,0)
 var height := size.y*0.44
 for side in [-1.0,1.0]:
  for band in 4:
   var t := band/4.0
   var y: float = mid+side*height*t
   var y2: float = mid+side*height*(t+0.25)
   var near := Color(accent,0.24*strength*(1.0-smoothstep(0.0,1.0,t)))
   var far := Color(accent,0.24*strength*(1.0-smoothstep(0.0,1.0,t+0.25)))
   _canvas.draw_primitive(PackedVector2Array([Vector2(0,y),Vector2(peak,y),Vector2(peak,y2),Vector2(0,y2)]),
    PackedColorArray([clear,near,far,clear]),PackedVector2Array())
   _canvas.draw_primitive(PackedVector2Array([Vector2(peak,y),Vector2(end,y),Vector2(end,y2),Vector2(peak,y2)]),
    PackedColorArray([near,clear,clear,far]),PackedVector2Array())

func _text_end(label: Label) -> float:
 var font := label.get_theme_font("font")
 var pixels := label.get_theme_font_size("font_size")
 return label.position.x+font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,pixels).x

func _draw_flourish(unit: float, strength: float) -> void:
 var accent: Color = presentation_colors.accent
 var text_end := _text_end(_title)
 var mid := size.y*0.5+_press_amount
 var tip := Vector2(text_end+(12+9*strength)*unit,mid+16*unit)
 if tip.x+34*unit >= size.x: return
 if detail.is_empty():
  var points := PackedVector2Array()
  var tones := PackedColorArray()
  for i in 17:
   var t := i/16.0
   var rise := 5.5*sin(t*PI)+1.7*sin(2*t*PI)
   points.append(Vector2(lerpf(38*unit,tip.x,t),mid+(15+rise)*unit))
   tones.append(Color(accent,strength*(0.96-0.38*t)))
  _canvas.draw_polyline_colors(points,tones,1.35*unit,true)
 else:
  # Two-line Continue keeps its subtitle clear of the ornament.
  tip.y = _title.position.y+_title.size.y*0.5
 _draw_glint(tip,1.08*unit*strength,accent)
 # Two fine leaf shapes trail the nib, using the companion world tint.
 for side in [-1,1]:
  var leaf := PackedVector2Array()
  var length := 26.0 if side < 0 else 18.0
  for i in 18:
   var t := i/18.0*TAU
   var x := 0.5*(1.0-cos(t))
   var y: float = side*(x*8.0+2.6*sin(t)-1.35*sin(PI*x))
   leaf.append(tip+Vector2(6+x*length,y)*unit)
  var tint := Color(presentation_colors.leaf,strength*(0.76 if side<0 else 0.50))
  _canvas.draw_colored_polygon(leaf,tint)
  leaf.append(leaf[0])
  _canvas.draw_polyline(leaf,Color(tint,tint.a*0.65),0.75*unit,true)
 for i in 4:
  var point := tip+Vector2(36+i*6,-4-i*1.6)*unit
  if point.x < size.x-2: _canvas.draw_circle(point,unit*(1.6-i*0.28),Color(accent,strength*(0.8-i*0.18)),true,-1,true)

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
