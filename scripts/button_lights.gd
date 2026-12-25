extends RefCounted
## Colours of the eight ring buttons as the LED board would show them: changes wait for the update
## command, and a fade starts from what each button shows at that moment. Colours are 0 to 1.

const COUNT := 8
const ONE := 0x31
const SEVERAL := 0x32
const FADE := 0x33
const CABINET_LEVELS := 0x39
const UPDATE := 0x3C
# The board's fade: this many steps, as many as the speed says every 8 ms.
const FADE_STEPS := 4095.0
const FADE_STEP_SECONDS := 0.008

## What the buttons show.
var shown := PackedVector3Array()
## Levels of the body, screen and side lights, once the game has sent them.
var cabinet := Vector3.ZERO
var has_cabinet := false
var is_fading := false

var _from := PackedVector3Array()
var _to := PackedVector3Array()
var _elapsed := PackedFloat32Array()
var _duration := PackedFloat32Array()
var _waiting: Array[PackedByteArray] = []


func _init() -> void:
	for list: PackedVector3Array in [shown, _from, _to]:
		list.resize(COUNT)
	_elapsed.resize(COUNT)
	_duration.resize(COUNT)


## The commands that bring back what is shown now, or will be once running fades end.
func snapshot() -> Array[PackedByteArray]:
	var commands: Array[PackedByteArray] = []
	for i in COUNT:
		var c := (_to[i] if _duration[i] > 0.0 else shown[i]) * 255.0
		commands.append(PackedByteArray([ONE, i, roundi(c.x), roundi(c.y), roundi(c.z)]))
	commands.append(PackedByteArray([UPDATE]))
	if has_cabinet:
		commands.append(PackedByteArray([CABINET_LEVELS, roundi(cabinet.x * 255.0), roundi(cabinet.y * 255.0), roundi(cabinet.z * 255.0)]))
	return commands


func execute(command: PackedByteArray) -> void:
	match command[0]:
		CABINET_LEVELS when command.size() >= 4:
			cabinet = _colour(command, 1)
			has_cabinet = true
		ONE when command.size() >= 5:
			_waiting.append(command)
		SEVERAL when command.size() >= 7:
			_waiting.append(command)
		FADE when command.size() >= 8:
			_waiting.append(command)
		UPDATE:
			for change in _waiting:
				_apply(change)
			_waiting.clear()


## Moves running fades on.
func advance(seconds: float) -> void:
	is_fading = false
	for i in COUNT:
		if _duration[i] <= 0.0:
			continue
		_elapsed[i] += seconds
		var progress := minf(_elapsed[i] / _duration[i], 1.0)
		shown[i] = _from[i].lerp(_to[i], progress)
		if progress >= 1.0:
			_duration[i] = 0.0
		else:
			is_fading = true


func _apply(c: PackedByteArray) -> void:
	if c[0] == ONE:
		_set_range(c[1], c[1] + 1, _colour(c, 2), 0.0)
		return
	var seconds := FADE_STEPS / c[7] * FADE_STEP_SECONDS if c[0] == FADE and c[7] > 0 else 0.0
	_set_range(c[1], c[2], _colour(c, 4), seconds)


func _set_range(first: int, end: int, colour: Vector3, seconds: float) -> void:
	for i in range(first, mini(end, COUNT)):
		_from[i] = shown[i]
		_to[i] = colour
		_elapsed[i] = 0.0
		_duration[i] = seconds
		if seconds <= 0.0:
			shown[i] = colour
		else:
			is_fading = true


static func _colour(c: PackedByteArray, at: int) -> Vector3:
	return Vector3(c[at], c[at + 1], c[at + 2]) / 255.0
