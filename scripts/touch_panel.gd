extends Node
## One player's touch panel: answers the game's setup and reports the touched cells. Its Port is COM3 (player 1) or COM4.

signal touched_changed

const TouchProtocol := preload("res://mods/washer/scripts/touch_protocol.gd")

## Bit of each cell. Five cells go into one byte of the report.
const CELLS := {
	"A1": 0, "A2": 1, "A3": 2, "A4": 3, "A5": 4,
	"A6": 8, "A7": 9, "A8": 10, "B1": 11, "B2": 12,
	"B3": 16, "B4": 17, "B5": 18, "B6": 19, "B7": 20,
	"B8": 24, "C1": 25, "C2": 26, "D1": 27, "D2": 28,
	"D3": 32, "D4": 33, "D5": 34, "D6": 35, "D7": 36,
	"D8": 40, "E1": 41, "E2": 42, "E3": 43, "E4": 44,
	"E5": 48, "E6": 49, "E7": 50, "E8": 51,
}
const REPORTED_CELLS := 0x1F1F1F1F1F1F1F
const REPORT_CELL_BYTES := 7
## The real panel reports all the time. A change is sent at once, the rest at this pace.
const REPORT_INTERVAL_MS := 20
const SCANNING_NOTE := "scanning"

## Cells the player at this PC touches.
var touched := 0
## Everything the game is told: the own touches and those of the others.
var reported: int:
	get:
		return (touched | _others) & REPORTED_CELLS

var _others := 0
var _protocol := TouchProtocol.new()
var _port: GameSerialPort


func _enter_tree() -> void:
	_port = $Port
	_port.Responder = _answer
	_port.SetRepeated(report_of(reported), REPORT_INTERVAL_MS)


func change_touch(cell: int, on: bool) -> void:
	touched = touched | (1 << cell) if on else touched & ~(1 << cell)
	_port.SetRepeated(report_of(reported), REPORT_INTERVAL_MS)
	touched_changed.emit()


## Cells that players on other PCs touch. They count together with the own ones.
func set_touched_by_others(cells: int) -> void:
	_others = cells
	_port.SetRepeated(report_of(reported), REPORT_INTERVAL_MS)


static func report_of(cells: int) -> PackedByteArray:
	var report := PackedByteArray([TouchProtocol.REPLY_START])
	for i in REPORT_CELL_BYTES:
		report.append((cells >> (i * 8)) & 0xFF)
	report.append(TouchProtocol.REPLY_END)
	return report


# Runs on the port's thread.
func _answer(data: PackedByteArray) -> PackedByteArray:
	if data.is_empty():
		# The game starts the panel once. If it did so before XRCade was restarted, go on reporting.
		_protocol.scanning = _port.SessionNote == SCANNING_NOTE
		_port.Repeating = _protocol.scanning
		return data
	var before := _protocol.scanning
	var reply := _protocol.receive(data)
	if _protocol.scanning != before:
		_port.SessionNote = SCANNING_NOTE if _protocol.scanning else ""
		_port.Repeating = _protocol.scanning
	return reply
