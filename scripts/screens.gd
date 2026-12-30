extends Node
## Decides what the screens show: the captured game, either the whole window for both players or its left half for
## player 1 and its right half for player 2, and an idle picture while no frames arrive, so the
## screens do not freeze on the last one.

## The pictures were laid out again.
signal layout_changed

enum Layout { MIRROR, SPLIT, AUTOMATIC }

## A window wider than this, in heights, shows two players next to each other.
const TWO_PLAYER_ASPECT := 0.85
## The upper picture's share of the height of a player's picture.
const TOP_SHARE := 450.0 / 1920.0
## The idle picture is laid out like the game: 1080 x 1920 with the play field at the bottom.
const IDLE_ASPECT := 1920.0 / 1080.0
const IDLE_CIRCLE := Vector3(0.5, IDLE_ASPECT - 0.5, 0.5)
# The game's frames only leave a time, this often it is looked at.
const CHECK_SECONDS := 0.1
const WHOLE := Rect2(0, 0, 1, 1)

## The ProcessCapture node. While a game of another PC shows here, its picture.
@export var capture: Node
@export var page: CabinetSettings
## Places the picture so the play field sits in the round opening.
@export var fit: GameCircleFit
@export var display_p1: MeshInstance3D
@export var display_p2: MeshInstance3D
@export var opening_p1: Node3D
@export var opening_p2: Node3D
## The upper screens. Each has a marker as first child where the play field's middle would be in its picture.
@export var top_screen_p1: MeshInstance3D
@export var top_screen_p2: MeshInstance3D
## The node that hands the game's layers to the two screens behind the glass.
@export var depth: Node
@export var layers_p1: Node
@export var layers_p2: Node
## Material the screens use in the scene; the capture writes into it.
@export var display_material: StandardMaterial3D
@export var idle_texture: Texture2D

## Seconds without a new frame before the idle picture shows. 0 = never.
var idle_timeout := 5.0
var screen_layout := Layout.AUTOMATIC:
	set(value):
		if value == screen_layout:
			return
		screen_layout = value
		apply_layout()

var _own_capture: Node
# Own copies so the players can show different halves; the scene's material stays the capture's.
var _p1: StandardMaterial3D
var _p2: StandardMaterial3D
var _top1: StandardMaterial3D
var _top2: StandardMaterial3D
var _last_frame_ms := 0
var _idle := true
var _checks := Timer.new()


func _ready() -> void:
	_p1 = display_material.duplicate()
	_p2 = display_material.duplicate()
	_top1 = display_material.duplicate()
	_top2 = display_material.duplicate()
	_use_own_materials()
	_own_capture = capture
	_listen(capture)
	_checks.wait_time = CHECK_SECONDS
	_checks.timeout.connect(_check)
	add_child(_checks)
	fit.placement_changed.connect(_place_pictures)
	apply_textures()
	apply_layout()


func _enter_tree() -> void:
	if _p1 != null:
		_use_own_materials()


# A mesh that is freed together with the last user of its material makes Godot look the material up once more.
func _exit_tree() -> void:
	for screen in [display_p1, display_p2, top_screen_p1, top_screen_p2]:
		screen.material_override = null


## Shows a picture that comes from somewhere else, null for the captured game again.
func show_source(source: Node) -> void:
	if source == null:
		source = _own_capture
	if source == capture:
		return
	capture = source
	if source != _own_capture:
		_listen(source)
	fit.SetCapture(source)
	_set_idle(true)
	apply_textures()
	apply_layout()


## Two players next to each other in the picture.
func shows_two_players() -> bool:
	if screen_layout != Layout.AUTOMATIC:
		return screen_layout == Layout.SPLIT
	var size := Vector2(capture.get_frame_size())
	return size.y > 0 and size.x / size.y > TWO_PLAYER_ASPECT


## True while the picture is the game of this PC, not one that comes from another PC.
func shows_own_game() -> bool:
	return capture == _own_capture


func apply_layout() -> void:
	if _p1 == null:
		return
	fit.Region = Rect2(0, 0, 0.5, 1) if shows_two_players() else WHOLE
	_place_pictures()
	_place_layers()
	layout_changed.emit()


## Gives the screens the right picture, and its brightness and warmth. Call it after those changed.
func apply_textures() -> void:
	var texture: Texture2D = idle_texture if _idle else _capture_texture()
	for material in [_p1, _p2, _top1, _top2]:
		material.emission_enabled = true
		material.emission_texture = texture
		page.ApplyPicture(material)


func _check() -> void:
	if idle_timeout > 0.0 and Time.get_ticks_msec() - _last_frame_ms > idle_timeout * 1000.0:
		_set_idle(true)
		apply_textures()
		apply_layout()
	elif _p1.emission_texture != _capture_texture():
		# The capture texture object should never change, but follow it if it does.
		apply_textures()


func _listen(source: Node) -> void:
	source.frame_received.connect(func() -> void:
		if capture == source:
			_on_frame())
	source.frame_size_changed.connect(func(_size: Vector2i) -> void:
		if capture == source:
			apply_layout())


func _set_idle(idle: bool) -> void:
	_idle = idle
	if idle:
		_checks.stop()
	else:
		_checks.start()


func _on_frame() -> void:
	_last_frame_ms = Time.get_ticks_msec()
	if _idle:
		_set_idle(false)
		apply_textures()
		apply_layout()


func _capture_texture() -> Texture2D:
	return capture.texture if capture.texture else display_material.emission_texture


func _use_own_materials() -> void:
	display_p1.material_override = _p1
	display_p2.material_override = _p2
	top_screen_p1.material_override = _top1
	top_screen_p2.material_override = _top2


func _place_pictures() -> void:
	if not is_inside_tree():
		return
	var first: Rect2 = fit.Region
	var second := Rect2(Vector2(0.5 if shows_two_players() else 0.0, 0), first.size)
	_place_picture(_p1, display_p1, opening_p1, first)
	_place_picture(_p2, display_p2, opening_p2, second)
	_place_top_picture(_top1, top_screen_p1, first)
	_place_top_picture(_top2, top_screen_p2, second)


func _place_layers() -> void:
	var two := shows_two_players()
	depth.LayerArea = layer_area(Vector2(capture.get_frame_size()), two)
	depth.set(&"TwoPlayers", two) # an XRCade without it ignores this
	layers_p1.Region = Rect2(0, 0, 0.5, 1) if two else WHOLE
	layers_p2.Region = Rect2(0.5, 0, 0.5, 1) if two else WHOLE


## The part of a window that holds the play field: the lower square of each player's region, or all of it.
static func layer_area(window: Vector2, two_players: bool) -> Rect2:
	var players := 2.0 if two_players else 1.0
	var aspect := window.y * players / window.x if window.x > 0.0 else 0.0
	return WHOLE if aspect <= 1.0 else Rect2(0.0, 1.0 - 1.0 / aspect, 1.0, 1.0 / aspect)


func _place_picture(material: StandardMaterial3D, screen: MeshInstance3D, opening: Node3D, region: Rect2) -> void:
	if _idle:
		fit.PlaceKnownMaterial(material, screen, opening, IDLE_CIRCLE, IDLE_ASPECT)
	else:
		fit.PlaceMaterial(material, screen, opening, region)


func _place_top_picture(material: StandardMaterial3D, screen: MeshInstance3D, region: Rect2) -> void:
	if not _idle and fit.Enabled and fit.HasCircle:
		var middle: Node3D = screen.get_child(0)
		fit.PlaceMaterial(material, screen, middle, region)
		return
	if _idle:
		region = WHOLE
	fit.PlaceMaterial(material, screen, null, Rect2(region.position, Vector2(region.size.x, region.size.y * TOP_SHARE)))
