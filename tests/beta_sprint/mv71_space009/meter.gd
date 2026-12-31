extends RefCounted
static var variant := "baseline"
static var events: Array = []
static var active := true
static func disabled(key: String) -> bool:
	return key == variant
static func record(tag: String, start: int) -> void:
	if active: events.append([Engine.get_process_frames(), tag, Time.get_ticks_usec()-start])
