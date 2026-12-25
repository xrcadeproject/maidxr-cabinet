extends Area3D
## One cell of a touch panel, named like the game names it.

const TouchPanel := preload("res://mods/washer/scripts/touch_panel.gd")

@export var panel: TouchPanel

var _inside := 0
@onready var _cell: int = TouchPanel.CELLS[String(name)]


func _ready() -> void:
	area_entered.connect(_on_entered)
	area_exited.connect(_on_exited)


func _on_entered(area: Area3D) -> void:
	_inside += 1
	panel.change_touch(_cell, true)
	if area.name.begins_with("L"):
		XRCade.HapticPulse("left", "touch")
	elif area.name.begins_with("R"):
		XRCade.HapticPulse("right", "touch")


func _on_exited(_area: Area3D) -> void:
	_inside = maxi(0, _inside - 1)
	if _inside == 0:
		panel.change_touch(_cell, false)
