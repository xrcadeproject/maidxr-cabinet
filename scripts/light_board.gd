extends Node
## One player's LED board: answers the game's setup and shows the colours the game sends on the ring buttons and
## the cabinet. Its Port is COM21 (player 1) or COM23.

## The buttons or the lights show something else.
signal changed

const ButtonLights := preload("res://mods/washer/scripts/button_lights.gd")
const LightAnswers := preload("res://mods/washer/scripts/light_answers.gd")
const LightProtocol := preload("res://mods/washer/scripts/light_protocol.gd")

## Body and side light until the game sends its own level.
const IDLE_LIGHT := 0.6
## Ring buttons until the game sends its own colours.
const IDLE_BUTTON := Vector3(0.8, 0.8, 0.8)

@export var buttons_root: Node3D
@export var body_light: Light3D
@export var display_light: Light3D
@export var side_light: Light3D
@export var button_emission := 1.5
## How much near-white colours are dimmed, so they do not outshine the others.
@export_range(0, 1) var button_normalizer := 0.2

## What the ring buttons show, sRGB 0 to 1 before button_emission; index 0 is button 1.
var button_colors := PackedVector3Array()
## Body, screen and side light, 0 to 1.
var levels: Vector3:
	get:
		return Vector3(body_light.light_color.r, display_light.light_color.r, side_light.light_color.r)

var _lights := ButtonLights.new()
var _materials: Array[ShaderMaterial] = []
var _game_lights_buttons := false
var _port: GameSerialPort
# Only for the port's thread.
var _protocol := LightProtocol.new()
var _board := LightAnswers.new()
var _restored := false


func _enter_tree() -> void:
	_port = $Port
	_port.Responder = _answer
	if not _port.posted.is_connected(_on_commands):
		_port.posted.connect(_on_commands)
		_port.closed.connect(_on_closed)


func _ready() -> void:
	set_process(false)
	button_colors.resize(ButtonLights.COUNT)
	button_colors.fill(IDLE_BUTTON)
	for button: MeshInstance3D in buttons_root.get_children():
		# Own copy per button: both players share the meshes and the scene's button material.
		var material: ShaderMaterial = button.get_active_material(0).duplicate()
		material.set_shader_parameter(&"led_color", IDLE_BUTTON)
		material.set_shader_parameter(&"led_energy", button_emission)
		button.set_surface_override_material(0, material)
		_materials.append(material)
	_show_levels(Vector3(IDLE_LIGHT, 0, IDLE_LIGHT))

	# The mask is lost when the light enters the tree, see github.com/godotengine/godot/issues/78253
	get_tree().create_timer(0.1).timeout.connect(_set_display_mask.bind(display_light.light_cull_mask))


func _set_display_mask(mask: int) -> void:
	display_light.light_cull_mask = mask


## How bright the ring button LEDs glow.
func set_button_emission(multiplier: float) -> void:
	if multiplier == button_emission:
		return
	button_emission = multiplier
	for material in _materials:
		material.set_shader_parameter(&"led_energy", multiplier)
	changed.emit()


## The tape around the ring also shines into the buttons.
func set_ring_light(level: float) -> void:
	for material in _materials:
		material.set_shader_parameter(&"ring_light", level)


## Shows lights that arrived from another PC.
func show_lights(colors: PackedVector3Array, new_levels: Vector3) -> void:
	for i in _materials.size():
		_show_button(i, colors[i])
	if new_levels != levels:
		_show_levels(new_levels)
	changed.emit()


## What shows while no game sends lights.
func show_idle() -> void:
	var colors := PackedVector3Array()
	colors.resize(ButtonLights.COUNT)
	colors.fill(IDLE_BUTTON)
	show_lights(colors, Vector3(IDLE_LIGHT, 0, IDLE_LIGHT))


func _process(delta: float) -> void:
	_lights.advance(delta)
	_show_game()


func _on_commands(commands: Array) -> void:
	for command: PackedByteArray in commands:
		_lights.execute(command)
		if command[0] != ButtonLights.CABINET_LEVELS:
			_game_lights_buttons = true
	_show_game()


func _show_game() -> void:
	set_process(_lights.is_fading)
	if _game_lights_buttons:
		for i in _materials.size():
			_show_button(i, _dim(_lights.shown[i]))
	if _lights.has_cabinet:
		_show_levels(_lights.cabinet)
	changed.emit()


func _show_button(i: int, colour: Vector3) -> void:
	if button_colors[i] == colour:
		return
	button_colors[i] = colour
	_materials[i].set_shader_parameter(&"led_color", colour)


func _show_levels(level: Vector3) -> void:
	body_light.light_color = Color(level.x, level.x, level.x)
	display_light.light_color = Color(level.y, level.y, level.y)
	side_light.light_color = Color(level.z, level.z, level.z)


func _dim(colour: Vector3) -> Vector3:
	var excess := maxf(0.0, colour.x + colour.y + colour.z - 2.5) / 0.5 * button_normalizer
	return colour - Vector3(excess, excess, excess)


# The game sends a colour only when it changes: keep them for the next start of XRCade.
func _on_closed() -> void:
	if not _game_lights_buttons:
		return
	var note := PackedStringArray()
	for command in _lights.snapshot():
		note.append(command.hex_encode())
	_port.SessionNote = " ".join(note)


# Runs on the port's thread.
func _answer(data: PackedByteArray) -> PackedByteArray:
	var commands: Array[PackedByteArray] = []
	var reply := PackedByteArray()
	if data.is_empty():
		if not _restored:
			for command in String(_port.SessionNote).split(" ", false):
				commands.append(command.hex_decode())
		_restored = true
	for frame in _protocol.receive(data):
		reply.append_array(_board.answer(frame))
		if frame.intact and not frame.command.is_empty():
			commands.append(frame.command)
	if not commands.is_empty():
		_port.Post(commands)
	return reply
