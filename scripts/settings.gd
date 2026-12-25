extends Node
## The cabinet's settings: touch, side buttons, and everything about how it looks. The page itself is the node Settings.

const Glow := preload("res://mods/washer/scripts/glow.gd")
const LightBoard := preload("res://mods/washer/scripts/light_board.gd")
const Screens := preload("res://mods/washer/scripts/screens.gd")

const LAYOUTS := ["Mirrored", "Split", "Automatic"]

# All of them are in the menu, whether or not the model has them.
const BUTTONS := ["key_button_1", "key_button_2", "key_button_3", "key_button_4", "key_enter", "key_select", "key_select_p2"]

@onready var _page: CabinetPage = $"../Settings"
@onready var _screens: Screens = $"../DisplayManager"
@onready var _fit: GameCircleFit = $"../CircleFit"
@onready var _glow: Glow = $"../Glow"
@onready var _camera: GameCamera = $"../GameCamera"
@onready var _probe: ReflectionProbe = $"../Reflections"
@onready var _boards: Array[LightBoard] = [$"../LightSerial P1", $"../LightSerial P2"]
# The arrow buttons on the side box: blue is player 1, red is player 2.
@onready var _side_buttons := {"key_select": $"../Side Box Front/Select/Area3D", "key_select_p2": $"../Side Box Front/Select/P2"}

var _touch_rest := {}
var _light_energy := {}
var _probe_intensity := 1.0


func _ready() -> void:
	for panel: Node3D in [$"../Touch Hitbox P1", $"../Touch Hitbox P2"]:
		_touch_rest[panel] = panel.position
	for board in _boards:
		for light: Light3D in [board.body_light, board.display_light, board.side_light]:
			_light_energy[light] = light.light_energy
	_probe_intensity = _probe.intensity
	_add_settings()
	_lay_out()
	_page.page_changed.connect(_apply)
	_apply()


func _add_settings() -> void:
	_page.AddKey("key_button_1", "Button 1", "VK_1")
	_page.AddKey("key_button_2", "Button 2", "VK_0")
	_page.AddKey("key_button_3", "Button 3", "RETURN")
	_page.AddKey("key_button_4", "Button 4", "RETURN")
	_page.AddKey("key_enter", "Enter", "RETURN")
	_page.AddKey("key_select", "Player 1 select", "VK_3")
	_page.AddKey("key_select_p2", "Player 2 select", "MULTIPLY")
	_page.AddKey("key_test", "Test", "F1")
	_page.AddKey("key_service", "Service", "F2")
	_page.AddKey("key_coin", "Coin", "F3")

	_page.AddBool("camera", "Camera", true)
	_page.SetDetails("camera", {"hint": "The camera above the arrow buttons takes the game's photos. Restart the game after a change."})
	_page.AddNumber("touch_offset_mm", "Touch height", 0, -20, 30, 1, "mm")
	_page.SetDetails("touch_offset_mm", {"hint": "Higher reacts before the hand reaches the glass."})

	_page.AddChoice("screen_layout", "Screen layout", LAYOUTS, "Automatic")
	_page.SetDetails("screen_layout", {"saved_as_number": true,
			"hint": "Mirrored shows the game on both screens. Split shows the left half to player 1 and the right half to player 2. Automatic decides by the window shape."})
	_page.AddBool("fit_picture", "Fit play field to the opening", true)
	_page.AddNumber("idle_timeout", "Idle screen after", 5, 0, 60, 1, "s")
	_page.SetDetails("idle_timeout", {"min_text": "Never", "hint": "How long the last picture stays when the game sends no frames."})

	_page.AddBool("lights", "Cabinet lights", true)
	_page.AddNumber("button_brightness", "Button brightness", 1.5, 0, 4, 0.1, "x")
	_page.SetDetails("button_brightness", {"enabled_by": "lights"})
	_page.AddNumber("cabinet_light_brightness", "Body and screen brightness", 1, 0, 4, 0.1, "x")
	_page.SetDetails("cabinet_light_brightness", {"enabled_by": "lights"})
	_page.AddNumber("reflections", "Reflections", 1, 0, 2, 0.1, "x")
	_page.SetDetails("reflections", {"min_text": "Off"})


func _lay_out() -> void:
	var rows: Array = [{"tab": "Controls"}]
	for button: String in BUTTONS:
		rows.append({"hold_key": button})
	rows.append_array([
		{"header": "Operator buttons"},
		{"operator_button": "key_test", "board": "Test"},
		{"operator_button": "key_service", "board": "Service"},
		{"operator_button": "key_coin", "board": "Coin"},
		{"rows": "operator_input"},
		{"tab": "Game"},
		{"rows": "program"}, {"rows": "frame_limit"}, "camera", {"rows": "card_reader"}, {"rows": "serial"},
		{"tab": "Touch and buttons"},
		"touch_offset_mm", {"header": "Button keys"}])
	rows.append_array(BUTTONS)
	rows.append_array([
		"key_test", "key_service", "key_coin", {"rows": "io_board"},
		{"tab": "Visuals"},
		{"header": "Screen"}, {"rows": "picture"}, "screen_layout", "fit_picture", "idle_timeout",
		{"header": "Lights"}, "lights", "button_brightness", "cabinet_light_brightness",
		{"header": "Surfaces"}, "reflections"])
	_page.SetLayout(rows)


func _apply() -> void:
	# Touch: shift the sensor planes along their local up axis (the screen normal).
	var offset: float = _page.GetValue("touch_offset_mm") / 1000.0
	for panel: Node3D in _touch_rest:
		panel.position = _touch_rest[panel] + panel.basis.y.normalized() * offset

	for setting: String in _side_buttons:
		_side_buttons[setting].SetKeyByName(_page.GetValue(setting))

	var lights_on: bool = _page.GetValue("lights")
	var brightness: float = _page.GetValue("cabinet_light_brightness")
	for light: Light3D in _light_energy:
		light.visible = lights_on
		light.light_energy = _light_energy[light] * brightness
	for board in _boards:
		board.set_button_emission(_page.GetValue("button_brightness") if lights_on else 0.0)
	_glow.brightness = brightness if lights_on else 0.0

	_camera.Enabled = _page.GetValue("camera")
	_probe.intensity = _probe_intensity * _page.GetValue("reflections")

	_screens.apply_textures()
	_screens.idle_timeout = _page.GetValue("idle_timeout")
	_fit.Enabled = _page.GetValue("fit_picture")
	_screens.screen_layout = LAYOUTS.find(_page.GetValue("screen_layout")) as Screens.Layout
