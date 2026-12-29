extends SceneTree
## The ring and select button caps move under a hand, without a game. Run it from an XRCade checkout with this repository in mods/washer:
##   godot --headless --xr-mode off --path . --script res://mods/washer/tests/button_motion_test.gd

const SCENE := "res://mods/washer/washer_cab.tscn"
const BALL_RADIUS := 0.035
const BALL_MARGIN := 0.001
const TOUCH_GAP := 0.001
const TOUCH_DEPTH := 0.005
const RING_MIN := 0.007
const RING_MAX := 0.011
const SELECT_MIN := 0.0025
const SELECT_MAX := 0.0035
const INNER_BAND := 0.003
const INNER_MAX := 0.002
const MOTION_SECONDS := 0.4
const PHYSICS_STEPS := 3
const FAR := Vector3(0.0, 10.0, 0.0)
const WATCHDOG_SECONDS := 60.0

var _failed := 0
var _motion: Node
var _select_holder: Node3D
var _hand: Area3D
var _buttons: Array[Dictionary] = []
var _rest: Array[PackedVector3Array] = []


func _initialize() -> void:
	_run()


func _run() -> void:
	create_timer(WATCHDOG_SECONDS).timeout.connect(_timeout)
	await process_frame
	var packed: PackedScene = load(SCENE)
	if packed == null:
		_check(false, "cannot load %s" % SCENE)
		quit(1)
		return
	var cabinet: Node = packed.instantiate()
	if cabinet == null:
		_check(false, "cannot instantiate %s" % SCENE)
		quit(1)
		return
	root.add_child(cabinet)
	await process_frame
	await physics_frame
	if not _prepare(cabinet):
		cabinet.queue_free()
		quit(1)
		return
	_check(_motion.get("enabled") == true, "Button Motion is enabled by default")
	_check(_buttons.size() == 18, "all 18 button caps and hit areas are present")
	for button in _buttons:
		_rest.append(_global_vertices(button["cap"]))
	_make_hand()
	await _physics_frames()
	await _test_all_buttons()
	await _test_held_by_other()
	await _test_disabled()
	print("All tests passed." if _failed == 0 else "%d test(s) failed." % _failed)
	_hand.queue_free()
	cabinet.queue_free()
	await process_frame
	quit(0 if _failed == 0 else 1)


func _prepare(cabinet: Node) -> bool:
	var missing: Array[String] = []
	_motion = cabinet.get_node_or_null("Button Motion")
	if _motion == null:
		missing.append("Button Motion")
	elif typeof(_motion.get("enabled")) != TYPE_BOOL:
		missing.append("Button Motion.enabled")
	_select_holder = cabinet.get_node_or_null("Side Box Front/Select") as Node3D
	if _select_holder == null:
		missing.append("Side Box Front/Select")
	var rings: Dictionary = {}
	for player in [1, 2]:
		var path := "Body P%d/Controller P%d/Ring P%d" % [player, player, player]
		rings[player] = cabinet.get_node_or_null(path) as Node3D
		if rings[player] == null:
			missing.append(path)
	for player in [1, 2]:
		for number in range(1, 9):
			_add_button(cabinet, missing, "Button%d P%d" % [number, player],
					"Body P%d/Controller P%d/Buttons P%d/Button%d P%d" % [player, player, player, number, player],
					"Button Hitbox P%d/Button Hitbox %d" % [player, number], true, rings[player])
	for player in [1, 2]:
		_add_button(cabinet, missing, "Cap P%d" % player,
				"Side Box Front/Select/Cap P%d" % player,
				"Side Box Front/Select/%s" % ("Area3D" if player == 1 else "P2"), false, null)
	if not missing.is_empty():
		_check(false, "missing or invalid button motion nodes: %s" % ", ".join(PackedStringArray(missing)))
		return false
	return true


func _add_button(cabinet: Node, missing: Array[String], button_name: String, cap_path: String, hit_path: String,
		ring_button: bool, ring: Node3D) -> void:
	var cap_node: Node = cabinet.get_node_or_null(cap_path)
	if not (cap_node is MeshInstance3D):
		missing.append(cap_path)
		return
	var cap: MeshInstance3D = cap_node
	if cap.mesh == null or _mesh_vertices(cap.mesh).is_empty():
		missing.append(cap_path + " mesh")
		return
	var hit_node: Node = cabinet.get_node_or_null(hit_path)
	if not (hit_node is Area3D):
		missing.append(hit_path)
		return
	var hit: Area3D = hit_node
	if typeof(hit.get("IsTouched")) != TYPE_BOOL or typeof(hit.get("HeldByOther")) != TYPE_BOOL:
		missing.append(hit_path + " script")
		return
	if cap.is_ancestor_of(hit):
		missing.append(hit_path + " under cap")
		return
	var normal: Vector3
	if ring_button:
		var parent: Node = hit.get_parent()
		if ring == null or not (parent is Node3D):
			missing.append(hit_path + " parent")
			return
		normal = (parent as Node3D).global_basis.y.normalized()
	else:
		if _select_holder == null:
			missing.append("Side Box Front/Select")
			return
		normal = _select_holder.global_basis.z.normalized()
	if normal.length_squared() < 1e-12:
		missing.append(cap_path + " normal")
		return
	var surface: Dictionary = _surface_point(cap, normal)
	if surface.is_empty():
		missing.append(cap_path + " surface")
		return
	_buttons.append({
		"name": button_name,
		"ring": ring_button,
		"cap": cap,
		"hit": hit,
		"normal": normal,
		"surface": surface["point"],
		"axis_node": ring,
	})


func _surface_point(cap: MeshInstance3D, normal: Vector3) -> Dictionary:
	var mesh: Mesh = cap.mesh
	var average := Vector3.ZERO
	var count := 0
	for surface_index in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(surface_index)
		var values: Variant = arrays[Mesh.ARRAY_VERTEX]
		if values is PackedVector3Array:
			for vertex: Vector3 in values:
				average += vertex
				count += 1
	if count == 0:
		return {}
	average /= float(count)
	var inverse := cap.global_transform.affine_inverse()
	var normal_local := (inverse.basis * normal).normalized()
	if normal_local.length_squared() < 1e-12:
		return {}
	var origin := average + normal_local * 0.5
	var best := INF
	var best_position := Vector3.ZERO
	for surface_index in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(surface_index)
		var values: Variant = arrays[Mesh.ARRAY_VERTEX]
		if not (values is PackedVector3Array):
			continue
		var vertices: PackedVector3Array = values
		var index_values: Variant = arrays[Mesh.ARRAY_INDEX]
		var indices := PackedInt32Array()
		if index_values is PackedInt32Array:
			indices = index_values
		var hit := _ray_triangles(vertices, indices, origin, -normal_local)
		if not hit.is_empty() and hit["t"] < best:
			best = hit["t"]
			best_position = hit["position"]
	if is_inf(best):
		return {}
	return {"point": cap.global_transform * best_position}


func _ray_triangles(vertices: PackedVector3Array, indices: PackedInt32Array, origin: Vector3, direction: Vector3) -> Dictionary:
	var best := INF
	var best_position := Vector3.ZERO
	var indexed := indices.size() > 0
	var total := indices.size() if indexed else vertices.size()
	for i in range(0, total - 2, 3):
		var a := vertices[indices[i] if indexed else i]
		var b := vertices[indices[i + 1] if indexed else i + 1]
		var c := vertices[indices[i + 2] if indexed else i + 2]
		var edge1 := b - a
		var edge2 := c - a
		var p := direction.cross(edge2)
		var determinant := edge1.dot(p)
		if absf(determinant) < 1e-12:
			continue
		var inverse_determinant := 1.0 / determinant
		var tvec := origin - a
		var u := tvec.dot(p) * inverse_determinant
		if u < 0.0 or u > 1.0:
			continue
		var q := tvec.cross(edge1)
		var v := direction.dot(q) * inverse_determinant
		if v < 0.0 or u + v > 1.0:
			continue
		var t := edge2.dot(q) * inverse_determinant
		if t > 1e-7 and t < best:
			best = t
			best_position = origin + direction * t
	if is_inf(best):
		return {}
	return {"t": best, "position": best_position}


func _make_hand() -> void:
	_hand = Area3D.new()
	_hand.name = "RArea3D"
	root.add_child(_hand)
	var collision := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = BALL_RADIUS
	# Same 1 mm margin as the hand in main.tscn; the default would touch 1 mm away.
	sphere.margin = BALL_MARGIN
	collision.shape = sphere
	_hand.add_child(collision)
	_hand.global_position = FAR


func _physics_frames(count := PHYSICS_STEPS) -> void:
	for i in count:
		await physics_frame


func _motion_settle() -> void:
	await create_timer(MOTION_SECONDS).timeout


func _wait_until_rest(cap: MeshInstance3D, rest: PackedVector3Array) -> bool:
	var deadline := Time.get_ticks_msec() + int(MOTION_SECONDS * 1000.0)
	while Time.get_ticks_msec() < deadline:
		if _same_vertices(_global_vertices(cap), rest):
			return true
		await process_frame
	return _same_vertices(_global_vertices(cap), rest)


func _mesh_vertices(mesh: Mesh) -> PackedVector3Array:
	var all := PackedVector3Array()
	if mesh == null:
		return all
	for surface_index in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(surface_index)
		var values: Variant = arrays[Mesh.ARRAY_VERTEX]
		if values is PackedVector3Array:
			all.append_array(values)
	return all


func _global_vertices(cap: MeshInstance3D) -> PackedVector3Array:
	var vertices := _mesh_vertices(cap.mesh)
	var xform := cap.global_transform
	var out := PackedVector3Array()
	out.resize(vertices.size())
	for i in vertices.size():
		out[i] = xform * vertices[i]
	return out


func _same_vertices(a: PackedVector3Array, b: PackedVector3Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if not a[i].is_equal_approx(b[i]):
			return false
	return true


func _touched_names() -> Array[String]:
	var names: Array[String] = []
	for button in _buttons:
		var hit: Node = button["hit"]
		if hit.get("IsTouched") == true:
			names.append(button["name"])
	return names


func _only_cap_moved(active: int) -> bool:
	for i in _buttons.size():
		if i == active:
			continue
		var cap: MeshInstance3D = _buttons[i]["cap"]
		if not _same_vertices(_global_vertices(cap), _rest[i]):
			return false
	return true


func _against_normal(current: PackedVector3Array, rest: PackedVector3Array, normal: Vector3) -> float:
	if current.size() != rest.size():
		return -INF
	var highest := -INF
	for i in current.size():
		var against := -(current[i] - rest[i]).dot(normal)
		if against > highest:
			highest = against
	return highest


func _inner_edge_move(current: PackedVector3Array, rest: PackedVector3Array, ring: Node3D) -> float:
	if current.size() != rest.size():
		return INF
	var origin := ring.global_position
	var axis := ring.global_basis.y.normalized()
	var radius := PackedFloat32Array()
	radius.resize(rest.size())
	var minimum := INF
	for i in rest.size():
		var relative := rest[i] - origin
		var radial := relative - axis * relative.dot(axis)
		var distance := radial.length()
		radius[i] = distance
		if distance < minimum:
			minimum = distance
	var highest := 0.0
	for i in rest.size():
		if radius[i] <= minimum + INNER_BAND:
			var moved := (current[i] - rest[i]).length()
			if moved > highest:
				highest = moved
	return highest


func _find(button_name: String) -> int:
	for i in _buttons.size():
		if _buttons[i]["name"] == button_name:
			return i
	return -1


func _test_all_buttons() -> void:
	for index in _buttons.size():
		await _test_button(index)


func _test_button(index: int) -> void:
	var button: Dictionary = _buttons[index]
	var button_name: String = button["name"]
	var cap: MeshInstance3D = button["cap"]
	var hit: Node = button["hit"]
	var normal: Vector3 = button["normal"]
	var surface: Vector3 = button["surface"]
	var rest: PackedVector3Array = _rest[index]
	var ring_button: bool = button["ring"]
	var low := RING_MIN if ring_button else SELECT_MIN
	var high := RING_MAX if ring_button else SELECT_MAX

	_hand.global_position = surface + normal * (BALL_RADIUS + TOUCH_GAP)
	await _physics_frames()
	_check(hit.get("IsTouched") == false, "%s: not touched 1 mm in front" % button_name)
	_check(_same_vertices(_global_vertices(cap), rest), "%s: cap stays at rest 1 mm in front" % button_name)

	_hand.global_position = surface + normal * (BALL_RADIUS - TOUCH_DEPTH)
	await _physics_frames()
	_check(hit.get("IsTouched") == true, "%s: touched 5 mm below surface" % button_name)
	var touched := _touched_names()
	_check(touched.size() == 1 and touched[0] == button_name,
			"%s: only this button is touched %s" % [button_name, touched])
	await _motion_settle()
	var pressed_touched := _touched_names()
	_check(pressed_touched.size() == 1 and pressed_touched[0] == button_name,
			"%s: only this button stays touched %s" % [button_name, pressed_touched])
	var current := _global_vertices(cap)
	var moved := _against_normal(current, rest, normal)
	_check(moved >= low and moved <= high, "%s: cap moves %.2f mm against the normal (%.1f..%.1f mm)" % [
			button_name, moved * 1000.0, low * 1000.0, high * 1000.0])
	_check(_only_cap_moved(index), "%s: only this cap moved" % button_name)
	if ring_button:
		var inner := _inner_edge_move(current, rest, button["axis_node"])
		_check(inner < INNER_MAX, "%s: inner edge moves %.2f mm (< 2 mm)" % [button_name, inner * 1000.0])

	_hand.global_position = FAR
	await _physics_frames()
	var away := _touched_names()
	_check(away.is_empty(), "%s: no button touched with the ball far away %s" % [button_name, away])
	_check(await _wait_until_rest(cap, rest), "%s: cap is back exactly within 0.4 s" % button_name)


func _test_held_by_other() -> void:
	for button_name in ["Button1 P1", "Cap P1"]:
		var index := _find(button_name)
		if index < 0:
			_check(false, "%s: present for the HeldByOther test" % button_name)
			continue
		var button: Dictionary = _buttons[index]
		var cap: MeshInstance3D = button["cap"]
		var hit: Node = button["hit"]
		var normal: Vector3 = button["normal"]
		var rest: PackedVector3Array = _rest[index]
		var low := RING_MIN if button["ring"] else SELECT_MIN
		var high := RING_MAX if button["ring"] else SELECT_MAX
		hit.set("HeldByOther", true)
		_check(hit.get("IsTouched") == false, "%s: HeldByOther alone leaves IsTouched false" % button_name)
		await _motion_settle()
		var moved := _against_normal(_global_vertices(cap), rest, normal)
		_check(moved >= low and moved <= high, "%s: HeldByOther moves the cap %.2f mm (%.1f..%.1f mm)" % [
				button_name, moved * 1000.0, low * 1000.0, high * 1000.0])
		hit.set("HeldByOther", false)
		_check(await _wait_until_rest(cap, rest), "%s: HeldByOther false brings the cap back within 0.4 s" % button_name)


func _test_disabled() -> void:
	for button_name in ["Button1 P1", "Cap P1"]:
		var index := _find(button_name)
		if index < 0:
			_check(false, "%s: present for the disabled test" % button_name)
			continue
		var button: Dictionary = _buttons[index]
		var cap: MeshInstance3D = button["cap"]
		var hit: Node = button["hit"]
		var normal: Vector3 = button["normal"]
		var surface: Vector3 = button["surface"]
		var rest: PackedVector3Array = _rest[index]
		var low := RING_MIN if button["ring"] else SELECT_MIN
		var high := RING_MAX if button["ring"] else SELECT_MAX

		_motion.set("enabled", true)
		_hand.global_position = surface + normal * (BALL_RADIUS - TOUCH_DEPTH)
		await _physics_frames()
		await _motion_settle()
		var moved := _against_normal(_global_vertices(cap), rest, normal)
		_check(moved >= low and moved <= high, "%s: pressed before switching motion off" % button_name)
		_motion.set("enabled", false)
		_check(hit.get("IsTouched") == true, "%s: still touched while motion is switched off" % button_name)
		_check(await _wait_until_rest(cap, rest), "%s: switching motion off while pressed returns the cap" % button_name)
		_hand.global_position = FAR
		await _physics_frames()
		_check(hit.get("IsTouched") == false, "%s: released after switching motion off" % button_name)

		_motion.set("enabled", false)
		_hand.global_position = surface + normal * (BALL_RADIUS - TOUCH_DEPTH)
		await _physics_frames()
		_check(hit.get("IsTouched") == true, "%s: touched while motion is disabled" % button_name)
		await _motion_settle()
		_check(_same_vertices(_global_vertices(cap), rest), "%s: cap stays at rest while motion is disabled" % button_name)
		_hand.global_position = FAR
		await _physics_frames()
		_check(hit.get("IsTouched") == false, "%s: released while motion is disabled" % button_name)
		_motion.set("enabled", true)


func _timeout() -> void:
	print("FAIL  timed out")
	quit(1)


func _check(ok: bool, what: String) -> void:
	print("PASS  " if ok else "FAIL  ", what)
	if not ok:
		_failed += 1
