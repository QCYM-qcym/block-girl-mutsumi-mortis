extends "res://tests/beta_sprint/mv33_rt01/keys.gd"
const Controls = preload("res://game/levels/mutsumi/batch_01/guidance/context_controls.gd")


func guidance() -> Dictionary:
	var page := super.guidance()
	var text := Controls.describe(level)
	check(page.footer == text, "rendered chapter footer follows committed controls")
	check(Controls.describe(level, false).is_empty(), "disabled controls")
	check(not text.contains("F") and not text.contains("H"), "no spatial controls")
	for key in ["WASD", "方向键", "Q/E", "M", "R", "Esc"]:
		check(text.contains(key), key)
	check(text.contains("Space") == (level.hints.text == "Space"), "world cue follows live hint")
	if not level.graph.can_stand(level.mover.cell, 1 - level.mover.world):
		check(not text.contains("Space"), "no shift on unsupported tile")
	if level.mover.cell == level.content.link_a and level.content.link_enabled:
		if level.graph.link.active:
			check(text.contains("W/↑ 通过连接"), "actual active entrance")
		elif page.cue.begins_with("Q / E"):
			check(text.contains("观察连接"), "view cue")
	else:
		check(not text.contains("通过连接"), "no crossing cue away from entrance")
	if not level.graph.link.active:
		check(not text.contains("通过连接"), "inactive link")
	var label: Label = hud.footer
	var font := label.get_theme_font("font")
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
	# PlayHUD._fit sizes the label to its current text. The available rail
	# at the tested 1280x900 viewport excludes 18px on either side.
	check(ceilf(width) + 4 + 36 <= root.size.x - 36, "fits footer rail including padding")
	page["candidate"] = text
	page["width"] = width
	return page


func tap(code: int) -> void:
	send_key(code)
	await process_frame
	if level.view.busy or level.mover.phase in ["roll", "shift"]:
		check(Controls.describe(level) == Controls.TOOLS, "no stale prompt in motion")
	await settle()
