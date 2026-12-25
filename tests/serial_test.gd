extends SceneTree
## The touch and light protocols of MaiDXR, without a game. Run it from an XRCade checkout with this repository in mods/washer:
##   godot --headless --xr-mode off --path . --script res://mods/washer/tests/serial_test.gd

const ButtonLights := preload("res://mods/washer/scripts/button_lights.gd")
const LightAnswers := preload("res://mods/washer/scripts/light_answers.gd")
const LightProtocol := preload("res://mods/washer/scripts/light_protocol.gd")
const TopLight := preload("res://mods/washer/scripts/top_light.gd")
const TouchPanel := preload("res://mods/washer/scripts/touch_panel.gd")
const TouchProtocol := preload("res://mods/washer/scripts/touch_protocol.gd")

var _failed := 0
var _board := LightAnswers.new()


func _initialize() -> void:
	_test_touch()
	_test_reports()
	_test_light_stream()
	_test_light_answers()
	_test_button_lights()
	_test_top_light()
	print("All tests passed." if _failed == 0 else "%d test(s) failed." % _failed)
	quit(0 if _failed == 0 else 1)


func _check(ok: bool, what: String) -> void:
	print("PASS  " if ok else "FAIL  ", what)
	if not ok:
		_failed += 1


func _hex(text: String) -> PackedByteArray:
	return text.replace(" ", "").hex_decode()


func _near(a: Vector3, r: float, g: float, b: float) -> bool:
	return a.distance_to(Vector3(r, g, b)) < 0.01


func _test_touch() -> void:
	var touch := TouchProtocol.new()
	_check(touch.receive("{RSET}{HALT}".to_ascii_buffer()).is_empty() and not touch.scanning, "two commands in one read are both taken")
	_check(touch.receive("{LAr2}".to_ascii_buffer()) == "(LAr2)".to_ascii_buffer(), "ratio setting is confirmed")
	_check(touch.receive("{LAk(}{RBk(}".to_ascii_buffer()) == "(LAk()(RBk()".to_ascii_buffer(), "two sensitivity settings are confirmed in order")
	_check(touch.receive("{ST".to_ascii_buffer()).is_empty() and not touch.scanning, "half a command waits")
	touch.receive("AT}".to_ascii_buffer())
	_check(touch.scanning, "the second half completes it")
	touch.receive("xx{RS{HALT}".to_ascii_buffer())
	_check(not touch.scanning, "noise and a cut-off command do not hide the next one")
	var other := TouchProtocol.new()
	touch.receive("{STAT}".to_ascii_buffer())
	other.receive("{RSET}".to_ascii_buffer())
	_check(touch.scanning and not other.scanning, "resetting one player's panel leaves the other one running")


func _test_reports() -> void:
	_check(TouchPanel.report_of(0) == _hex("28 00 00 00 00 00 00 00 29"), "nothing touched")
	_check(TouchPanel.CELLS.size() == 34, "34 cells")
	var all := 0
	for cell: String in TouchPanel.CELLS:
		all |= 1 << TouchPanel.CELLS[cell]
	_check(TouchPanel.report_of(all) == _hex("28 1F 1F 1F 1F 1F 1F 0F 29"), "every cell has a bit of its own, five in a byte")
	_check(TouchPanel.report_of(1 << TouchPanel.CELLS["A1"] | 1 << TouchPanel.CELLS["C1"] | 1 << TouchPanel.CELLS["E8"])
			== _hex("28 01 00 00 02 00 00 08 29"), "A1, C1 and E8")


func _parse(stream: PackedByteArray, slice: int) -> Dictionary:
	var parser := LightProtocol.new()
	var commands: Array[PackedByteArray] = []
	for i in range(0, stream.size(), slice):
		for frame in parser.receive(stream.slice(i, i + slice)):
			if frame.intact:
				commands.append(frame.command)
	return {"commands": commands, "damaged": parser.damaged}


func _test_light_stream() -> void:
	var stream := _hex("E0 11 01 04 39 FF FF FF 4C E0 11 01 08 32 00 08 00 46 E9 26 00 A9 E0 11 01 08 33 00 08 00 FF FF 32 08 8D E0 11 01 01 3C 4F")
	var whole := _parse(stream, stream.size())
	_check(whole.commands.size() == 4 and whole.damaged == 0, "four frames in one read")
	_check(_parse(stream, 1) == whole, "same frames byte by byte")
	# Colour E0 D0 10: the first two are escaped as D0 DF and D0 CF.
	var escaped := _parse(_hex("E0 11 01 05 31 02 D0 DF D0 CF 10 0A"), 3)
	_check(escaped.damaged == 0 and escaped.commands == [_hex("31 02 E0 D0 10")], "escaped colour bytes")
	var broken := _parse(_hex("E0 11 01 05 31 02 FF E0 11 01 01 3C 4F E0 11 01 01 3C 50"), 4)
	_check(broken.commands == [_hex("3C")] and broken.damaged == 1, "a cut-off frame and a wrong checksum are dropped, the good one stays")


func _ask(command: String, sum_error := 0) -> PackedByteArray:
	var c := _hex(command)
	var plain := PackedByteArray([0x11, 0x01, c.size()]) + c
	var sum := sum_error
	for b in plain:
		sum += b
	plain.append(sum & 0xFF)
	var wire := PackedByteArray([0xE0])
	for b in plain:
		if b == 0xE0 or b == 0xD0:
			wire.append_array([0xD0, b - 1])
		else:
			wire.append(b)
	var frames := LightProtocol.new().receive(wire)
	assert(frames.size() == 1)
	return _board.answer(frames[0])


func _test_light_answers() -> void:
	_check(_ask("10") == _hex("E0 01 11 03 01 10 01 27"), "reset is confirmed from board to game")
	_check(_ask("F0") == _hex("E0 01 11 0D 01 F0 01") + "15070-04".to_ascii_buffer() + _hex("FF 90 2E"), "the board names its type and firmware")
	_check(_ask("F1") == _hex("E0 01 11 07 01 F1 01 00 00 00 00 0C") and _ask("F3") == _hex("E0 01 11 06 01 F3 01 01 01 00 0F"),
			"status and protocol version")
	_check(_ask("F2") == _hex("E0 01 11 05 01 F2 01 AD F7 AF"), "checksum of the firmware")
	var memory := true
	for i in 8:
		memory = memory and _ask("7B%02X%02X" % [i, i * 3]).size() == 8 and _ask("7C%02X" % i)[7] == i * 3
	_check(memory, "settings memory reads back what was written")
	var special := _ask("7C 00") if _ask("7B 00 E0").size() == 8 else PackedByteArray()
	_check(special[7] == 0xD0 and special[8] == 0xDF, "special bytes in an answer are escaped")
	_check(["3F 00 0A 01 3F 3F 3F", "3B", "32 00 20 00 00 00 00 00", "39 00 00 00", "3C", "31 00 01 02 03"].all(
			func(c: String) -> bool: return _ask(c)[4] == 1 and _ask(c)[6] == 1), "every light command of the setup is confirmed")
	_check(_ask("3C", 1)[4] == 2, "a wrong checksum is reported, so the game sends again")
	_check(_ask("55")[6] == 3 and _ask("7B 00")[6] == 4, "unknown commands and missing parameters are reported")
	_check(_ask("7E").is_empty() and _ask("3C").is_empty() and _ask("7D").size() == 8 and _ask("3C").size() == 8, "answers can be switched off and on")


func _run(lights: ButtonLights, commands: Array[String]) -> void:
	for command in commands:
		lights.execute(_hex(command))


func _test_button_lights() -> void:
	var lights := ButtonLights.new()
	_run(lights, ["32 00 20 00 FF 00 00 00"])
	_check(_near(lights.shown[0], 0, 0, 0), "colours wait for the update command")
	_run(lights, ["3C"])
	_check(_near(lights.shown[0], 1, 0, 0) and _near(lights.shown[7], 1, 0, 0), "a range longer than the ring sets all eight")
	_run(lights, ["31 03 00 00 FF", "3C"])
	_check(_near(lights.shown[3], 0, 0, 1) and _near(lights.shown[2], 1, 0, 0), "a single button")
	_run(lights, ["33 00 08 00 00 FF 00 20", "3C"])
	var duration := 4095.0 / 0x20 * 0.008
	lights.advance(duration / 2)
	_check(lights.is_fading and _near(lights.shown[3], 0, 0.5, 0.5) and _near(lights.shown[2], 0.5, 0.5, 0), "each button fades from its own colour")
	lights.advance(duration)
	_check(_near(lights.shown[3], 0, 1, 0) and not lights.is_fading, "the fade ends on its target")
	_run(lights, ["33 00 08 00 FF FF FF 00", "3C"])
	_check(_near(lights.shown[5], 1, 1, 1) and not lights.is_fading, "fade speed 0 is immediate")
	_check(not lights.has_cabinet, "no cabinet level before the game sends one")
	_run(lights, ["39 FF 80 00"])
	_check(lights.has_cabinet and _near(lights.cabinet, 1, 0.5, 0), "cabinet levels apply at once")
	_run(lights, ["31 01", "3C"])
	_check(_near(lights.shown[1], 1, 1, 1), "a command that is too short is ignored")

	_run(lights, ["31 02 E0 D0 10", "33 06 08 00 00 FF 00 20", "3C"])
	lights.advance(0.1)
	var again := ButtonLights.new()
	for command in lights.snapshot():
		again.execute(command)
	_check(again.shown.slice(0, 6) == lights.shown.slice(0, 6) and _near(again.shown[7], 0, 1, 0) and again.cabinet == lights.cabinet,
			"a snapshot brings back every button, the end of a running fade and the cabinet levels")


func _test_top_light() -> void:
	var red := Vector3.RIGHT
	var blue := Vector3.BACK
	var idle := PackedVector3Array([TopLight.IDLE, TopLight.IDLE])
	var top := TopLight.new()
	top.advance(0.01)
	_check(top.shown == idle, "light box: white without a game")
	top.let_go()
	_check(not top.advance(0.01) and top.shown == idle, "light box: still white when a game ends that sent no colour")
	top.take([Color.RED, Color.BLUE])
	_check(top.shown == PackedVector3Array([red, blue]), "light box: player 1 red, player 2 blue, at once")
	for i in 500:
		top.advance(0.01)
	_check(top.shown == PackedVector3Array([red, blue]), "light box: keeps a colour that is sent once")
	top.take([Color.BLACK, Color.BLACK])
	_check(top.shown[0] == Vector3.ZERO, "light box: the game may switch it off")
	top.take([Color.RED, Color.BLUE])
	top.let_go()
	top.advance(0.5)
	_check(top.shown[0].distance_to(red.lerp(TopLight.IDLE, 0.5)) < 0.001, "light box: half way back after half a second")
	top.advance(0.6)
	_check(top.shown == idle and not top.advance(0.1), "light box: white again after a second")
	top.take([Color.RED, Color.BLUE, Color.GREEN])
	_check(top.shown == idle, "light box: ignores a profile with another number of LEDs")
