extends SceneTree
## Notes reach the cabinet's buttons and touch cells without a game.

var _failed := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("PASS  " if ok else "FAIL  ", what)
	if not ok:
		_failed += 1


func _run() -> void:
	create_timer(40).timeout.connect(_timeout)
	await process_frame
	var notes_script: Script = load("res://mods/washer/scripts/notes.gd")
	_test_targets(notes_script)
	var cabinet: Node = load("res://mods/washer/washer_cab.tscn").instantiate()
	root.add_child(cabinet)
	await process_frame
	var game_notes: Node = cabinet.get_node("GameNotes")
	var notes: Node = cabinet.get_node("Notes")
	var missing: Array[String] = []
	for player: int in [1, 2]:
		for area: String in ["A", "B", "C", "D", "E"]:
			for place: int in 8:
				for path: String in notes_script.targets({"player": player, "area": area, "place": place}):
					if notes._areas.get(path) != cabinet.get_node_or_null(path) or not notes._areas.has(path):
						missing.append(path)
	check(missing.is_empty(), "every target is a button or cell of the cabinet %s" % [missing])
	var shown: Array[Dictionary] = [
		{"id": 1, "player": 1, "kind": "tap", "area": "B", "place": 2, "width": 1},
		{"id": 2, "player": 1, "kind": "hold", "area": "B", "place": 2, "width": 1},
	]
	game_notes.ShowNotes(shown)
	check(notes.notes.get("Touch Hitbox P1/B3", "") == "hold", "a tap and a hold on one place give hold")
	check(notes.notes.size() == 1, "the signal reaches the notes script")
	var star: Array[Dictionary] = [{"id": 3, "player": 1, "kind": "tap", "type": "star", "area": "B", "place": 2, "width": 1}]
	game_notes.ShowNotes(star)
	check(notes._types.get("Touch Hitbox P1/B3", "") == "star", "the type of a note is passed on")
	for type: String in ["tap", "hold", "star", "break", "touch", "touch_hold", "glass", "button"]:
		check(cabinet.get_node("Settings").GetValue("vibration_" + type) == 1.0, "strength of %s starts at 100 %%" % type)
	var empty: Array[Dictionary] = []
	game_notes.ShowNotes(empty)
	check(notes.notes.is_empty(), "an empty list clears the notes")
	cabinet.queue_free()
	await process_frame
	print("All tests passed." if _failed == 0 else "%d test(s) failed." % _failed)
	quit(0 if _failed == 0 else 1)


func _timeout() -> void:
	print("FAIL  timed out")
	quit(1)


func _test_targets(notes_script: Script) -> void:
	check(notes_script.targets({"player": 1, "area": "A", "place": 0})
			== ["Button Hitbox P1/Button Hitbox 1", "Touch Hitbox P1/A1"], "A targets its button and cell")
	check(notes_script.targets({"player": 2, "area": "B", "place": 2}) == ["Touch Hitbox P2/B3"], "places count from zero")
	check(notes_script.targets({"player": 2, "area": "E", "place": 2}) == ["Touch Hitbox P2/E3"], "E targets its own cell")
	check(notes_script.targets({"player": 1, "area": "C", "place": 7})
			== ["Touch Hitbox P1/C1", "Touch Hitbox P1/C2"], "C targets both center cells at any place")
	check(notes_script.targets({"player": 2, "area": "D", "place": 0}) == ["Touch Hitbox P2/D1"], "D targets its cell")
	for note: Dictionary in [
		{"player": 1, "area": "F", "place": 0},
		{"player": 0, "area": "A", "place": 0},
		{"player": 3, "area": "A", "place": 0},
		{"player": 1, "area": "A", "place": -1},
		{"player": 1, "area": "A", "place": 8},
	]:
		check(notes_script.targets(note).is_empty(), "invalid note has no target: %s" % note)
