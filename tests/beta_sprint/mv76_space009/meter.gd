extends RefCounted
const Reader = preload("res://game/levels/mutsumi/spatial_chapter/visuals/presentation_geometry_read.gd")
const Geometry = preload("res://foundation/spatial/surface_geometry.gd")
static var reader = Reader.new()
static var variant := "baseline"
static var events: Array = []
static var active := true
static func disabled(_key: String) -> bool: return false
static func record(tag: String, start: int) -> void:
	if active: events.append([Engine.get_process_frames(),tag,Time.get_ticks_usec()-start])
static func direct(runtime, state: Dictionary) -> Dictionary:
	var start := Time.get_ticks_usec()
	var result: Dictionary = Geometry.snapshot(runtime.get_level(),state)
	record("bypass.query",start)
	return result
static func geometry(runtime, level: Dictionary, state: Dictionary) -> Dictionary:
	if variant == "baseline": return Geometry.snapshot(level,state)
	var hits: int = reader.statistics().hits
	var start := Time.get_ticks_usec()
	var result: Dictionary = reader.snapshot(runtime,state)
	record("geometry.hit" if reader.statistics().hits>hits else "geometry.miss",start)
	return result
