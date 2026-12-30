extends RefCounted
## Read-only presentation of the controller payload; never grants play permission.

# A shortened QA catalog can also have a last entry. Only the two complete
# five-level chapters can establish the ending of this campaign.
const CHAPTER_SIZES := {"world_01":5, "spatial_01":5}

static func chapter_key(entry: Dictionary) -> String:
	return str(entry.get("chapter", "world_01"))

static func chapter_title(key: String) -> String:
	return "第二章 · 空间谜题" if key == "spatial_01" else "第一章 · 表里之间" if key == "world_01" else "旅程章节"

static func groups(data: Dictionary) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var seen: Dictionary = {}
	for entry in data.get("entries", []):
		var key := chapter_key(entry)
		if not seen.has(key):
			seen[key] = result.size()
			result.append({"key":key,"title":chapter_title(key),"entries":[],"completed":0,"total":0})
		var group: Dictionary = result[seen[key]]
		group.entries.append(entry)
		group.total += 1
		if entry.id in data.get("completed", []): group.completed += 1
	return result

static func recent_entry(data: Dictionary) -> Dictionary:
	var recent: String = str(data.get("recent", ""))
	for entry in data.get("entries", []):
		if entry.id == recent: return entry
	return {}

static func completion_status(data: Dictionary) -> String:
	var remaining := CHAPTER_SIZES.duplicate()
	var seen := {}
	var completed: Array = data.get("completed", [])
	for entry in data.get("entries", []):
		var key := chapter_key(entry)
		var id := str(entry.get("id",""))
		if id.is_empty() or id in seen or id not in completed or not remaining.has(key): return ""
		seen[id] = true
		remaining[key] -= 1
	for count in remaining.values():
		if count != 0: return ""
	return "全部章节已完成  ·  %d / %d" % [seen.size(),data.entries.size()]

static func selection_hint(data: Dictionary) -> String:
	var status := completion_status(data)
	if not status.is_empty():
		return status+"\n选择关卡，从起点重玩"
	var recent := recent_entry(data)
	var first_line := "选择已解锁的关卡开始游戏"
	var can_resume: bool = not recent.is_empty() and data.get("can_continue",true)
	if can_resume:
		var state := row_state(recent,data)
		can_resume = not state.locked and not state.unavailable
		if can_resume:
			first_line = "「继续游戏」从最近关卡起点开始"

	# Replaying an older level changes recent, not the first unfinished level.
	# Never skip a locked or missing scene to recommend a later level.
	var previous: Dictionary = {}
	for entry in data.get("entries", []):
		if entry.id in data.get("completed", []):
			previous = entry
			continue
		if entry.id not in data.get("unlocked", []) or not entry.get("available", false):
			break
		var title := str(entry.get("title", "")).replace("  /  ", " · ")
		if title.is_empty(): break
		if can_resume and entry.id == recent.id:
			return first_line+"\n当前关卡  "+title
		if previous.is_empty():
			return "从 "+title+" 开始\n完成一关，解锁下一关"
		var prefix := "下一关  "
		if chapter_key(previous) != chapter_key(entry) and chapter_key(entry) == "spatial_01":
			prefix = "第二章入口  "
		return first_line+"\n"+prefix+title
	return first_line+"\n已完成的关卡可随时重玩"

static func summary(data: Dictionary) -> String:
	var parts: Array[String] = []
	var completed := 0
	var total := 0
	for group in groups(data):
		completed += group.completed
		total += group.total
	if total > 0: parts.append("旅程进度  %d / %d" % [completed,total])
	var recent := recent_entry(data)
	if not recent.is_empty(): parts.append("上次游玩 · "+str(recent.title))
	return "\n".join(parts)

static func row_state(entry: Dictionary, data: Dictionary) -> Dictionary:
	var completed: bool = entry.id in data.get("completed", [])
	var unlocked: bool = entry.id in data.get("unlocked", [])
	var available: bool = entry.get("available", false)
	var recent: bool = entry.id == str(data.get("recent", ""))
	var state := "已完成" if completed else "可游玩" if unlocked else "未解锁"
	if not available: state = "场景不可用"
	if recent: state += " · 上次游玩"
	return {"detail":state,"completed":completed,"recent":recent,"locked":not unlocked,"unavailable":not available}

static func is_final(data: Dictionary) -> bool:
	if data.has("is_final_level"): return bool(data.is_final_level)
	var entries: Array = data.get("entries", [])
	var current := str(data.get("current_id", ""))
	return not current.is_empty() and not entries.is_empty() and current == str(entries.back().id)

static func next_entry(data: Dictionary) -> Dictionary:
	var entries: Array = data.get("entries", [])
	for index in maxi(0,entries.size()-1):
		if entries[index].id == str(data.get("current_id", "")): return entries[index+1]
	return {}
