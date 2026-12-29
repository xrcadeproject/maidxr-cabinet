extends Node
## Moves the ring buttons and the arrow buttons while a hand is on them. Only the caps move: the areas that feel the
## hand stay where they are, or a cap would slip out from under it.

const PRESS_SECONDS := 0.04
const RELEASE_SECONDS := 0.09
# A ring button turns around its edge at the screen. Seen from its hit area: y out of the face, -z away from the screen.
const HINGE := Vector3(0, -0.0045, -0.2717)
const TILT := deg_to_rad(-7.1)
const ARROW_TRAVEL := Vector3(0, 0, -0.003)

## Off: the buttons still work, but stand still.
var enabled := true

var _buttons: Array[MovingButton] = []


func _ready() -> void:
	_add_ring($"../Body P1/Controller P1/Buttons P1", $"../Button Hitbox P1")
	_add_ring($"../Body P2/Controller P2/Buttons P2", $"../Button Hitbox P2")
	var arrows: Node3D = $"../Side Box Front/Select"
	_buttons.append(MovingButton.new(arrows, $"../Side Box Front/Select/Cap P1", $"../Side Box Front/Select/Area3D", Vector3.ZERO, 0.0, ARROW_TRAVEL))
	_buttons.append(MovingButton.new(arrows, $"../Side Box Front/Select/Cap P2", $"../Side Box Front/Select/P2", Vector3.ZERO, 0.0, ARROW_TRAVEL))


# Both have the eight buttons in the same order.
func _add_ring(caps: Node3D, areas: Node3D) -> void:
	for i in caps.get_child_count():
		_buttons.append(MovingButton.new(caps, caps.get_child(i), areas.get_child(i), HINGE, TILT, Vector3.ZERO))


func _process(delta: float) -> void:
	for button in _buttons:
		# Held by a hand here, or by another player on their PC.
		var held: bool = enabled and (button.area.IsTouched or button.area.HeldByOther)
		button.move(1.0 if held else 0.0, delta / (PRESS_SECONDS if held else RELEASE_SECONDS))


class MovingButton:
	var area: Area3D
	var _cap: Node3D
	var _rest: Transform3D
	# From the space of the area to the one that holds the caps.
	var _place: Transform3D
	var _hinge: Vector3
	var _tilt: float
	var _travel: Vector3
	var _pressed := 0.0

	func _init(caps: Node3D, cap: Node3D, hit_area: Area3D, hinge: Vector3, tilt: float, travel: Vector3) -> void:
		area = hit_area
		_cap = cap
		_rest = cap.transform
		_place = caps.global_transform.affine_inverse() * hit_area.global_transform
		_hinge = hinge
		_tilt = tilt
		_travel = travel

	func move(goal: float, step: float) -> void:
		if _pressed == goal:
			return
		_pressed = move_toward(_pressed, goal, step)
		if _pressed == 0.0:
			_cap.transform = _rest
			return
		var turn := Basis(Vector3.RIGHT, _tilt * _pressed)
		var motion := Transform3D(turn, _hinge - turn * _hinge + _travel * _pressed)
		_cap.transform = _place * motion * _place.affine_inverse() * _rest
