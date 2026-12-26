extends Node
## Passes the light levels and light box colours the game sends, and the brightness setting, to the
## cabinet's materials, so its translucent parts glow together with the lights.

const LightBoard := preload("res://mods/washer/scripts/light_board.gd")
const TopLight := preload("res://mods/washer/scripts/top_light.gd")

# The highest button brightness setting.
const MAX_BUTTON_LIGHT := Vector3(4, 4, 4)

@export var player1: LightBoard
@export var player2: LightBoard
@export var top_leds: GameLeds
## Materials of the parts only one player has.
@export var player1_material: ShaderMaterial
@export var player2_material: ShaderMaterial
## Material of the parts between and around the players.
@export var shared_material: ShaderMaterial
## Material of the plates over the upper screens, which mirror the light box.
@export var glass_material: ShaderMaterial

## Brightness of the cabinet's lights, 0 for off.
var brightness := 1.0:
	set(value):
		brightness = value
		_refresh()
## Colours of the light box on top, one per player.
var top_colors: PackedVector3Array:
	get:
		return _top_elsewhere if _top_elsewhere.size() > 0 else _top.shown

var _top := TopLight.new()
# Arrived from another PC, shown in place of the own game's. Empty: none.
var _top_elsewhere := PackedVector3Array()
var _written := {}
var _buttons_shown: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _ring_heard: Array[bool] = [false, false]


func _ready() -> void:
	player1.changed.connect(_refresh)
	player2.changed.connect(_refresh)
	top_leds.frame.connect(_on_top_frame)
	top_leds.active_changed.connect(_on_top_active)


## Colours of another PC's game in place of the own ones, empty to end that.
func show_top_from_elsewhere(colors: PackedVector3Array) -> void:
	_top_elsewhere = colors
	_refresh()


## Turns everything that glows on or off, also the lamps no game level reaches.
func set_master(on: bool) -> void:
	_set_all(&"light_master", 1.0 if on else 0.0)


# Once a frame, however many lights changed.
func _refresh() -> void:
	set_process(true)


func _on_top_frame(colors: PackedColorArray) -> void:
	_top.take(colors)
	_refresh()


func _on_top_active(active: bool) -> void:
	# Also when a game follows another one or its profile changed: old colours mean nothing then.
	_top.let_go()
	_refresh()
	if active and top_leds.Count != TopLight.PLAYERS:
		XRCade.Warn(self, "the game's profile has %d LEDs, the light box needs %d" % [top_leds.Count, TopLight.PLAYERS])


func _process(delta: float) -> void:
	set_process(_top.advance(delta))
	var p1 := player1.levels
	var p2 := player2.levels
	var top := top_colors
	_write(Vector2(p1.x, p2.x) * brightness, Vector2(p1.z, p2.z) * brightness, Vector2(_ring(0, p1), _ring(1, p2)) * brightness,
			brightness, top[0], top[1])
	_show_buttons(0, player1, player1_material)
	_show_buttons(1, player2, player2_material)


# The materials are shared with the next instance of the scene: hand them back as they were saved.
func _exit_tree() -> void:
	set_master(false)
	_written.clear()
	_write(Vector2.ONE, Vector2.ONE, Vector2.ONE, 1.0, Vector3.ONE, Vector3.ONE)
	_written.clear()
	_refresh()
	var dark := PackedVector3Array()
	dark.resize(LightBoard.ButtonLights.COUNT)
	for material in [player1_material, player2_material]:
		material.set_shader_parameter(&"button_light", dark)
	_buttons_shown = [dark, dark]


# The button LEDs also shine through the shell beside each button.
func _show_buttons(side: int, player: LightBoard, material: ShaderMaterial) -> void:
	var lights := PackedVector3Array()
	for colour in player.button_colors:
		lights.append((colour * player.button_emission).clamp(Vector3.ZERO, MAX_BUTTON_LIGHT))
	if lights == _buttons_shown[side]:
		return
	_buttons_shown[side] = lights
	material.set_shader_parameter(&"button_light", lights)


# The screen light stays black until the game sends a level. Until then the ring glows with the body.
func _ring(side: int, levels: Vector3) -> float:
	if levels.y > 0.0:
		_ring_heard[side] = true
	return levels.y if _ring_heard[side] else levels.x


func _write(body: Vector2, side: Vector2, ring: Vector2, top: float, top_p1: Vector3, top_p2: Vector3) -> void:
	if _is_new(&"body_light", body):
		_set_sides(&"body_light", body)
	if _is_new(&"ring_light", ring):
		_set_sides(&"ring_light", ring)
		player1.set_ring_light(ring.x)
		player2.set_ring_light(ring.y)
	if _is_new(&"side_light", side):
		_set_all(&"side_light", side)
	if _is_new(&"top_light", top):
		_set_top(&"top_light", top)
	if _is_new(&"top_color_p1", top_p1):
		_set_top(&"top_color_p1", top_p1)
	if _is_new(&"top_color_p2", top_p2):
		_set_top(&"top_color_p2", top_p2)


func _is_new(parameter: StringName, value: Variant) -> bool:
	if _written.has(parameter) and _written[parameter] == value:
		return false
	_written[parameter] = value
	return true


func _set_sides(parameter: StringName, value: Vector2) -> void:
	player1_material.set_shader_parameter(parameter, Vector2(value.x, value.x))
	player2_material.set_shader_parameter(parameter, Vector2(value.y, value.y))
	shared_material.set_shader_parameter(parameter, value)


func _set_all(parameter: StringName, value: Variant) -> void:
	player1_material.set_shader_parameter(parameter, value)
	player2_material.set_shader_parameter(parameter, value)
	shared_material.set_shader_parameter(parameter, value)


func _set_top(parameter: StringName, value: Variant) -> void:
	_set_all(parameter, value)
	glass_material.set_shader_parameter(parameter, value)
