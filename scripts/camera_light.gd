extends MeshInstance3D
## The red lamp on the player camera. It glows while the game has the camera on.

const FADE_SECONDS := 0.15

@export var camera: GameCamera

## Off while the cabinet lights are switched off.
var allowed := true:
	set(value):
		allowed = value
		_refresh()

var _on := false
var _fade: Tween


func _ready() -> void:
	camera.opened.connect(_switch.bind(true))
	camera.closed.connect(_switch.bind(false))
	_show_level(0.0)
	_switch(camera.IsOpen)


func _switch(on: bool) -> void:
	_on = on
	_refresh()


func _refresh() -> void:
	if not is_node_ready():
		return
	if _fade:
		_fade.kill()
	_fade = create_tween()
	var level: float = _material().get_shader_parameter(&"level")
	_fade.tween_method(_show_level, level, 1.0 if _on and allowed else 0.0, FADE_SECONDS)


func _show_level(level: float) -> void:
	_material().set_shader_parameter(&"level", level)
	visible = level > 0.0


func _material() -> ShaderMaterial:
	return mesh.surface_get_material(0)
