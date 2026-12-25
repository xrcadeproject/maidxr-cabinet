extends ReflectionProbe
## The room mirrored in the cabinet's glossy parts. It is captured once, because a live probe costs too
## much in VR, and again whenever another room is loaded around the cabinet.

## Frames to wait, so the new room's lights and meshes are drawn first.
const SETTLE_FRAMES := 3

var _frames_left := 0
@onready var _reach := max_distance


func _ready() -> void:
	XRCade.room_changed.connect(_on_room_changed)
	_recapture()


func _exit_tree() -> void:
	XRCade.room_changed.disconnect(_on_room_changed)


func _on_room_changed(_room: String) -> void:
	_recapture()


func _recapture() -> void:
	_frames_left = SETTLE_FRAMES
	set_process(true)


func _process(_delta: float) -> void:
	_frames_left -= 1
	if _frames_left > 0:
		return
	set_process(false)
	# A changed property is what makes a probe in "once" mode render again.
	max_distance = _reach + 0.01 if is_equal_approx(max_distance, _reach) else _reach
