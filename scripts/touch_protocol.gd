extends RefCounted
## The touch panel's side of its serial protocol. The game sends six byte commands such as "{STAT}"; the panel
## answers the settings and, once started, reports all cells in nine byte packets. It runs on the port's thread.

const COMMAND_LENGTH := 6
const COMMAND_START := 0x7B
const COMMAND_END := 0x7D
const REPLY_START := 0x28
const REPLY_END := 0x29
# The fourth byte tells the commands apart.
const RESET := 0x45
const HALT := 0x4C
const START := 0x41
const RATIO := 0x72
const SENSITIVITY := 0x6B

## The game asked for touch reports.
var scanning := false
var _command := PackedByteArray()


## Takes any part of the incoming bytes and returns the bytes to send back.
func receive(data: PackedByteArray) -> PackedByteArray:
	var reply := PackedByteArray()
	for b in data:
		if b == COMMAND_START:
			_command.clear()
		elif _command.is_empty():
			continue
		_command.append(b)
		if _command.size() < COMMAND_LENGTH:
			continue
		if b == COMMAND_END:
			_execute(reply)
		_command.clear()
	return reply


func _execute(reply: PackedByteArray) -> void:
	match _command[3]:
		RESET, HALT:
			scanning = false
		START:
			scanning = true
		RATIO, SENSITIVITY:
			reply.append(REPLY_START)
			reply.append_array(_command.slice(1, 5))
			reply.append(REPLY_END)
