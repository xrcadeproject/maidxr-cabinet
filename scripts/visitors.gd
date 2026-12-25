extends Node
## What SharedGame needs from this cabinet while players on several PCs stand at it: touches, lights and
## the picture of a game that runs on another PC.

const Glow := preload("res://mods/washer/scripts/glow.gd")
const LightBoard := preload("res://mods/washer/scripts/light_board.gd")
const Screens := preload("res://mods/washer/scripts/screens.gd")
const TouchPanel := preload("res://mods/washer/scripts/touch_panel.gd")

const BUTTONS := LightBoard.ButtonLights.COUNT
# Colours of the buttons and the levels of the cabinet for each player, then the two colours of the light box.
const LIGHTS_SIZE := (2 * (BUTTONS + 1) + 2) * 3

@onready var _link: SharedGame = $"../Link"
@onready var _screens: Screens = $"../DisplayManager"
@onready var _glow: Glow = $"../Glow"
@onready var _panels: Array[TouchPanel] = [$"../TouchSerial P1", $"../TouchSerial P2"]
@onready var _boards: Array[LightBoard] = [$"../LightSerial P1", $"../LightSerial P2"]


func _ready() -> void:
	_link.LightsSource = _pack_lights
	_link.lights_received.connect(_on_lights)
	_link.touches_received.connect(_on_touches)
	_link.visit_started.connect(_screens.show_source)
	_link.visit_ended.connect(_on_visit_ended)
	_screens.layout_changed.connect(_on_layout)
	for panel in _panels:
		panel.touched_changed.connect(_send_touches)
	_on_layout()


func _on_layout() -> void:
	_link.TwoPlayers = _screens.shows_two_players()


func _send_touches() -> void:
	_link.SetTouches(_panels[0].touched, _panels[1].touched)


func _on_touches(player1: int, player2: int) -> void:
	_panels[0].set_touched_by_others(player1)
	_panels[1].set_touched_by_others(player2)


func _on_visit_ended() -> void:
	_screens.show_source(null)
	for board in _boards:
		board.show_idle()
	_glow.show_top_from_elsewhere(PackedVector3Array())


func _pack_lights() -> PackedByteArray:
	var values := PackedVector3Array()
	for board in _boards:
		values.append_array(board.button_colors)
		values.append(board.levels)
	values.append_array(_glow.top_colors)
	var lights := PackedByteArray()
	for value in values:
		var bytes := value.clamp(Vector3.ZERO, Vector3.ONE) * 255.0
		lights.append(roundi(bytes.x))
		lights.append(roundi(bytes.y))
		lights.append(roundi(bytes.z))
	return lights


func _on_lights(lights: PackedByteArray) -> void:
	if lights.size() != LIGHTS_SIZE:
		return
	var values := PackedVector3Array()
	for i in range(0, LIGHTS_SIZE, 3):
		values.append(Vector3(lights[i], lights[i + 1], lights[i + 2]) / 255.0)
	for side in 2:
		var first := side * (BUTTONS + 1)
		_boards[side].show_lights(values.slice(first, first + BUTTONS), values[first + BUTTONS])
	_glow.show_top_from_elsewhere(values.slice(-2))
