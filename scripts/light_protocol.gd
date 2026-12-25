extends RefCounted
## Splits the LED board's serial stream into commands: E0, receiver, source, length, data, checksum,
## where D0 marks an escaped byte. It runs on the port's thread.

const SYNC := 0xE0
const ESCAPE := 0xD0
const HEADER_LENGTH := 3


## Command holds the command byte and its data; it is only valid when intact.
class Frame:
	var receiver: int
	var source: int
	var command: PackedByteArray
	var intact: bool


## Frames that could not be used because their checksum was wrong.
var damaged := 0

var _frame := PackedByteArray()
var _sum := 0
var _in_frame := false
var _escaped := false


## Returns every complete frame, damaged ones too: the board asks for those again.
func receive(data: PackedByteArray) -> Array[Frame]:
	var frames: Array[Frame] = []
	for raw in data:
		if raw == SYNC:
			_frame.clear()
			_sum = 0
			_in_frame = true
			_escaped = false
			continue
		if not _in_frame:
			continue
		if raw == ESCAPE and not _escaped:
			_escaped = true
			continue
		var b := (raw + 1) & 0xFF if _escaped else raw
		_escaped = false
		_frame.append(b)
		var size := _frame.size()
		if size < HEADER_LENGTH or size < HEADER_LENGTH + _frame[2] + 1:
			_sum += b
			continue
		_in_frame = false
		var frame := Frame.new()
		frame.receiver = _frame[0]
		frame.source = _frame[1]
		frame.command = _frame.slice(HEADER_LENGTH, size - 1)
		frame.intact = _sum & 0xFF == b
		if not frame.intact:
			damaged += 1
		frames.append(frame)
	return frames
