extends SceneTree
## The lamp on the player camera, without a game. Run it from an XRCade checkout with this repository in mods/washer:
##   godot --headless --xr-mode off --path . --script res://mods/washer/tests/camera_light_test.gd

var _failed := 0


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	var cabinet: Node = load("res://mods/washer/washer_cab.tscn").instantiate()
	root.add_child(cabinet)
	var camera: GameCamera = cabinet.get_node("GameCamera")
	var light: MeshInstance3D = cabinet.get_node("Camera Light")
	await _settle()
	_check(not light.visible, "dark while the camera is off")
	camera.opened.emit()
	await _settle()
	_check(light.visible and _level(light) == 1.0, "glows when the game turns the camera on")
	light.set("allowed", false)
	await _settle()
	_check(not light.visible, "dark when the cabinet lights are switched off")
	light.set("allowed", true)
	await _settle()
	_check(light.visible, "back with the cabinet lights")
	camera.closed.emit()
	await _settle()
	_check(not light.visible, "dark when the game turns the camera off")
	print("All tests passed." if _failed == 0 else "%d test(s) failed." % _failed)
	cabinet.queue_free()
	await process_frame
	quit(0 if _failed == 0 else 1)


func _settle() -> void:
	await create_timer(0.4).timeout


func _level(light: MeshInstance3D) -> float:
	return light.mesh.surface_get_material(0).get_shader_parameter(&"level")


func _check(ok: bool, what: String) -> void:
	print("PASS  " if ok else "FAIL  ", what)
	if not ok:
		_failed += 1
