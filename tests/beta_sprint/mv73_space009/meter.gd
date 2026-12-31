extends RefCounted
static var variant := "baseline"
static var events: Array = []
static var active := true
static var cache := {}
const Geometry = preload("res://foundation/spatial/surface_geometry.gd")
static func geometry(level: Dictionary, state: Dictionary) -> Dictionary:
	if variant not in ["geometry","combined"]: return Geometry.snapshot(level,state)
	if not cache.is_empty() and cache.level == level and cache.state == state:
		record("geometry.hit",Time.get_ticks_usec())
		return cache.result.duplicate(true)
	var start := Time.get_ticks_usec()
	var result: Dictionary = Geometry.snapshot(level,state)
	record("geometry.miss",start)
	if result.get("ok",false): cache={"level":level.duplicate(true),"state":state.duplicate(true),"result":result.duplicate(true)}
	return result
static func disabled(key: String) -> bool:
	return key == variant
static func record(tag: String, start: int) -> void:
	if active: events.append([Engine.get_process_frames(), tag, Time.get_ticks_usec()-start])
