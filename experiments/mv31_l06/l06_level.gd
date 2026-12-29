extends "res://game/levels/mutsumi/batch_01/l01_3d/l01_presented.gd"
## Only attach L06-local content hints; inherited Runtime and Presenter own actions.
const L06Hints = preload("res://experiments/mv31_l06/l06_hints.gd")

func _ready() -> void:
	super._ready()
	hints = L06Hints.new(content)
	hints.reset()
	visual_container.name = "L06GreyboxPresentation"
	presenter.name = "L06ReusedGatePresenter"
	approved_hud.name = "L06HUD"
	refresh()
	approved_hud.sync()
