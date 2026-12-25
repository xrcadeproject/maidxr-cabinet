extends RefCounted
## The LED board's answers to the game. At startup the game asks which board it is, tests its settings
## memory and waits for a confirmation of every command; without them it reports the board as faulty.
## One for each board. It runs on the port's thread.

const LightProtocol := preload("res://mods/washer/scripts/light_protocol.gd")

const DONE := 1
const CHECKSUM_ERROR := 2
const COMMAND_UNKNOWN := 3
const PARAMETER_ERROR := 4

const RESET := 0x10
const SET_TIMEOUT := 0x11
const WRITE_MEMORY := 0x7B
const READ_MEMORY := 0x7C
const ANSWERS_ON := 0x7D
const ANSWERS_OFF := 0x7E
const BOARD_INFO := 0xF0
const BOARD_STATUS := 0xF1
const FIRMWARE_SUM := 0xF2
const PROTOCOL_VERSION := 0xF3
## Commands that only need a confirmation: colours, currents, cabinet levels and updates.
const CONFIRMED: Array[int] = [RESET, 0x31, 0x32, 0x33, 0x39, 0x3B, 0x3C, 0x3F, 0x82, ANSWERS_ON]

# "15070-04", an end mark and the firmware revision.
const INFO: Array[int] = [0x31, 0x35, 0x30, 0x37, 0x30, 0x2D, 0x30, 0x34, 0xFF, 0x90]
const FIRMWARE_CHECKSUM: Array[int] = [0xAD, 0xF7]
const APPLICATION_MODE_1_0: Array[int] = [1, 1, 0]

var _memory := PackedByteArray()
var _timeout := 0
var _silent := false


func _init() -> void:
	_memory.resize(256)


## The bytes to send back for one received frame; empty when the board stays silent.
func answer(frame: LightProtocol.Frame) -> PackedByteArray:
	if not frame.intact:
		return _pack(frame, CHECKSUM_ERROR, 0, DONE)
	var c := frame.command
	if c.is_empty():
		return PackedByteArray()
	var command := c[0]
	if command == ANSWERS_OFF or command == ANSWERS_ON:
		_silent = command == ANSWERS_OFF
	elif command == RESET:
		_silent = false
	if _silent:
		return PackedByteArray()
	match command:
		BOARD_INFO:
			return _pack(frame, DONE, command, DONE, INFO)
		BOARD_STATUS:
			return _pack(frame, DONE, command, DONE, [0, _timeout, 0, 0])
		FIRMWARE_SUM:
			return _pack(frame, DONE, command, DONE, FIRMWARE_CHECKSUM)
		PROTOCOL_VERSION:
			return _pack(frame, DONE, command, DONE, APPLICATION_MODE_1_0)
		SET_TIMEOUT when c.size() >= 2:
			_timeout = c[1]
			return _pack(frame, DONE, command, DONE, [_timeout])
		WRITE_MEMORY when c.size() >= 3:
			_memory[c[1]] = c[2]
			return _pack(frame, DONE, command, DONE)
		READ_MEMORY when c.size() >= 2:
			return _pack(frame, DONE, command, DONE, [_memory[c[1]]])
		SET_TIMEOUT, WRITE_MEMORY, READ_MEMORY:
			return _pack(frame, DONE, command, PARAMETER_ERROR)
	return _pack(frame, DONE, command, DONE if command in CONFIRMED else COMMAND_UNKNOWN)


func _pack(to: LightProtocol.Frame, status: int, command: int, report: int, data: Array[int] = []) -> PackedByteArray:
	var plain: Array[int] = [to.source, to.receiver, data.size() + 3, status, command, report]
	plain.append_array(data)
	var packed := PackedByteArray([LightProtocol.SYNC])
	var sum := 0
	for b in plain:
		sum += b
		_escape(packed, b)
	_escape(packed, sum & 0xFF)
	return packed


func _escape(packed: PackedByteArray, b: int) -> void:
	if b == LightProtocol.SYNC or b == LightProtocol.ESCAPE:
		packed.append(LightProtocol.ESCAPE)
		b -= 1
	packed.append(b)
