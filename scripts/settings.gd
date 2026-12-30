extends Node
## The cabinet's settings: touch, side buttons, and everything about how it looks. The page itself is the node Settings.

const Glow := preload("res://mods/washer/scripts/glow.gd")
const ButtonMotion := preload("res://mods/washer/scripts/button_motion.gd")
const CameraLight := preload("res://mods/washer/scripts/camera_light.gd")
const LightBoard := preload("res://mods/washer/scripts/light_board.gd")
const Screens := preload("res://mods/washer/scripts/screens.gd")

@onready var _page: CabinetSettings = $"../Settings"
@onready var _screens: Screens = $"../DisplayManager"
@onready var _fit: GameCircleFit = $"../CircleFit"
@onready var _glow: Glow = $"../Glow"
@onready var _camera: GameCamera = $"../GameCamera"
@onready var _camera_light: CameraLight = $"../Camera Light"
@onready var _button_motion: ButtonMotion = $"../Button Motion"
@onready var _probe: ReflectionProbe = $"../Reflections"
@onready var _boards: Array[LightBoard] = [$"../LightSerial P1", $"../LightSerial P2"]
@onready var _depth: Node = $"../GameDepth"
@onready var _layers: Array[Node] = [$"../LayersP1", $"../LayersP2"]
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
	_add_rows()
	_page.setting_changed.connect(func(_name: String, _value: Variant) -> void: _apply())
	GameStates.phase_changed.connect(_on_phase_changed)
	_screens.layout_changed.connect(_apply_depth)
	_apply()


## The lights are on while the game runs, here or on the PC of the player who shares it.
func _has_power() -> bool:
	return GameStates.GetPhase(XRCade.GetCabinetId(self)) != GamePhase.NotRunning


func _on_phase_changed(cabinet_id: String, old: int, new: int) -> void:
	if cabinet_id == XRCade.GetCabinetId(self) and (old == GamePhase.NotRunning) != (new == GamePhase.NotRunning):
		_apply()


func _add_rows() -> void:
	_page.AddTab("Play")
	_page.AddRows("play")
	# All of them are in the menu, whether or not the model has them.
	_page.AddButton("key_enter", "Enter", "RETURN", "")
	_page.AddButton("key_select", "Player 1 select", "VK_3", "")
	_page.AddButton("key_select_p2", "Player 2 select", "MULTIPLY", "")
	_page.AddButton("key_coin", "Coin", "F3", "Coin")
	_page.AddButton("key_service", "Service", "F2", "Service")
	_page.AddButton("key_test", "Test", "F1", "Test")
	_page.AddButton("key_button_1", "Button 1", "VK_1", "")
	_page.AddButton("key_button_2", "Button 2", "VK_0", "")
	_page.AddButton("key_button_3", "Button 3", "RETURN", "")
	_page.AddButton("key_button_4", "Button 4", "RETURN", "")
	_page.AddRows("hold_keys")
	_page.AddHeader("Operator buttons")
	_page.AddRows("buttons")

	_page.AddTab("Look")
	_page.AddRows("picture")
	_page.AddNumberedChoice("screen_layout", "Screen layout", ["Mirrored", "Split", "Automatic"], Screens.Layout.AUTOMATIC)
	_page.SetHint("screen_layout", "Mirrored shows the game on both screens. Split shows the left half to player 1 and the right half to player 2. Automatic decides by the window shape.")
	_page.AddBool("effect_3d", "3D effect (experimental)", false)
	_page.SetHint("effect_3d", "The picture goes back behind the glass.")
	_page.AddNumber("effect_3d_depth", "Depth", 30, 5, 60, 5, "cm")
	_page.SetNeeds("effect_3d_depth", "effect_3d")
	_page.AddBool("lights", "Cabinet lights", true)
	_page.SetHint("lights", "They light up when the game runs and go dark when it stops.")
	_page.AddNumber("button_brightness", "Button brightness", 1.5, 0, 4, 0.1, "x")
	_page.SetNeeds("button_brightness", "lights")
	_page.AddNumber("cabinet_light_brightness", "Body and screen brightness", 1, 0, 4, 0.1, "x")
	_page.SetNeeds("cabinet_light_brightness", "lights")
	_page.AddFold("Screen")
	_page.AddBool("fit_picture", "Fit play field to the opening", true)
	_page.SetHint("fit_picture", "Corrects the picture when the game does not use its usual layout. When off, the picture keeps its fixed place.")
	_page.AddNumber("idle_timeout", "Idle screen after", 5, 0, 60, 1, "s")
	_page.SetMinText("idle_timeout", "Never")
	_page.SetHint("idle_timeout", "How long the last picture stays when the game sends no frames.")
	_page.AddNumber("reflections", "Reflections", 1, 0, 2, 0.1, "x")
	_page.SetMinText("reflections", "Off")

	_page.AddTab("Touch")
	_page.AddNumber("touch_offset_mm", "Touch height", 0, -20, 30, 1, "mm")
	_page.SetHint("touch_offset_mm", "Higher reacts before the hand reaches the glass.")
	_page.AddRows("hands")
	_page.AddBool("button_motion", "Buttons move when pressed", true)
	_page.AddFold("Vibration")
	_page.AddVibration("glass", "Touching the screen")
	_page.AddVibration("button", "Pressing a button")
	_page.AddVibration("tap", "Tap")
	_page.AddVibration("hold", "Hold")
	_page.AddVibration("star", "Star")
	_page.AddVibration("break", "Break")
	_page.AddVibration("touch", "Touch")
	_page.AddVibration("touch_hold", "Touch hold")

	_page.AddTab("Setup")
	_page.AddRows("program")
	_page.AddBool("camera", "Camera", true)
	_page.SetHint("camera", "The camera above the arrow buttons takes the game's photos. Restart the game after a change.")
	_page.AddRows("card_reader")
	_page.AddFold("Button keys")
	_page.AddRows("button_keys")
	_page.AddRows("io_board")
	_page.AddRows("advanced")


func _apply() -> void:
	# Touch: shift the sensor planes along their local up axis (the screen normal).
	var offset: float = _page.GetValue("touch_offset_mm") / 1000.0
	for panel: Node3D in _touch_rest:
		panel.position = _touch_rest[panel] + panel.basis.y.normalized() * offset

	for setting: String in _side_buttons:
		_side_buttons[setting].SetKeyByName(_page.GetValue(setting))

	var lights_on: bool = _page.GetValue("lights") and _has_power()
	var brightness: float = _page.GetValue("cabinet_light_brightness")
	for light: Light3D in _light_energy:
		light.visible = lights_on
		light.light_energy = _light_energy[light] * brightness
	for board in _boards:
		board.set_button_emission(_page.GetValue("button_brightness") if lights_on else 0.0)
	_glow.brightness = brightness if lights_on else 0.0
	_glow.set_master(lights_on)

	_camera.Enabled = _page.GetValue("camera")
	_camera_light.allowed = _page.GetValue("lights")
	_button_motion.enabled = _page.GetValue("button_motion")
	_probe.intensity = _probe_intensity * _page.GetValue("reflections")

	_screens.apply_textures()
	_screens.idle_timeout = _page.GetValue("idle_timeout")
	_fit.Enabled = _page.GetValue("fit_picture")
	_screens.screen_layout = _page.GetValue("screen_layout") as Screens.Layout
	_apply_depth()


# Off while a game of another PC shows: its layers are not here, only its flat picture.
func _apply_depth() -> void:
	var total: float = (_page.GetValue("effect_3d_depth") / 100.0) if _page.GetValue("effect_3d") else 0.0
	for screen: Node in _layers:
		screen.TotalDepth = total
	_depth.set(&"TwoPlayers", _screens.shows_two_players())
	_depth.Mode = 3 if total > 0.0 and _screens.shows_own_game() else 0
