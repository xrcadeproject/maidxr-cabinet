extends Node

# Of several notes on one place, the one that asks most of the hand.
const RANK := {"trace": 1, "swipe": 2, "tap": 3, "hold": 4}

# Kind and type of the note on each path.
var notes: Dictionary = {}
var _types: Dictionary = {}
# Buttons and touch areas by group and name, as targets() writes them.
var _areas: Dictionary = {}

@onready var _cabinet: Node = get_parent()
@onready var _game_notes: GameNotes = $"../GameNotes"


func _ready() -> void:
	for group: Node in _cabinet.get_children():
		for area: Node in group.get_children():
			if area is Area3D:
				_areas["%s/%s" % [group.name, area.name]] = area
	_game_notes.changed.connect(_on_changed)


func _exit_tree() -> void:
	if is_instance_valid(_game_notes) and _game_notes.changed.is_connected(_on_changed):
		_game_notes.changed.disconnect(_on_changed)
	for path: String in notes:
		_set_note(path, "", "")
	notes.clear()


func _on_changed(changed: Array[Dictionary]) -> void:
	var next: Dictionary = {}
	var types: Dictionary = {}
	for note: Dictionary in changed:
		var kind: String = String(note.get("kind", ""))
		if not RANK.has(kind):
			continue
		for path: String in targets(note):
			if RANK[kind] > RANK.get(next.get(path, ""), 0):
				next[path] = kind
				types[path] = String(note.get("type", ""))
	for path: String in notes:
		if not next.has(path):
			_set_note(path, "", "")
	for path: String in next:
		if notes.get(path, "") != next[path] or _types.get(path, "") != types[path]:
			_set_note(path, next[path], types[path])
	notes = next
	_types = types


func _set_note(path: String, kind: String, type: String) -> void:
	var area: Variant = _areas.get(path)
	if is_instance_valid(area):
		XRCade.SetTypedNote(area, kind, type)


static func targets(note: Dictionary) -> Array[String]:
	var result: Array[String] = []
	var player: int = int(note.get("player", 0))
	var place: int = int(note.get("place", -1))
	if player < 1 or player > 2 or place < 0 or place > 7:
		return result
	var area: String = String(note.get("area", ""))
	var number: int = place + 1
	match area:
		"A":
			result.append("Button Hitbox P%d/Button Hitbox %d" % [player, number])
			result.append("Touch Hitbox P%d/A%d" % [player, number])
		"B", "E":
			result.append("Touch Hitbox P%d/%s%d" % [player, area, number])
		"C":
			result.append("Touch Hitbox P%d/C1" % player)
			result.append("Touch Hitbox P%d/C2" % player)
		"D":
			result.append("Touch Hitbox P%d/D%d" % [player, number])
	return result
