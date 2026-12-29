extends SceneTree
# godot --headless --path . --script res://tests/test_lantern_run.gd

const KEYS := {
	"R": KEY_RIGHT, "L": KEY_LEFT, "D": KEY_DOWN, "U": KEY_UP,
	"d": KEY_D, "w": KEY_W, "Z": KEY_Z, "!": KEY_R, "E": KEY_ENTER,
}


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		push_error("Lantern Run failed: " + what)
		quit(1)


func _press(actions: String) -> void:
	for letter in actions:
		for pressed in [true, false]:
			var event := InputEventKey.new()
			event.keycode = KEYS[letter]
			event.pressed = pressed
			root.push_input(event)
		# The last key can switch scenes. Let the new scene enter the tree.
		await process_frame
		await process_frame


func _run() -> void:
	# Also fail if a script error interrupts the coroutine.
	create_timer(10.0).timeout.connect(_check.bind(false, "timeout"))
	var err := change_scene_to_file("res://examples/lantern_run/glow_pier.tscn")
	_check(err == OK, "load Glow Pier")
	await process_frame
	await process_frame
	await _press("LUZ")
	_check(current_scene.route.size() == 1, "water and undo at start")
	await _press("ddwwd")
	_check(current_scene._lit() == 1, "light a lantern")
	await _press("Z")
	_check(current_scene._lit() == 0, "undo lighting")
	await _press("!RRDDRRRRRRRUUR")
	_check(current_scene._lit() == 1 and current_scene.route[-1] == Vector2i(9, 2), "locked gate")
	await _press("!RRUURRDDRRDDRRRUUR")
	_check(current_scene.name == "GlassCanal" and current_scene._lit() == 0, "enter Glass Canal")
	await _press("RRUD")
	_check(current_scene.route[-1] == Vector2i(2, 1), "cannot cross a collapsed bridge")
	await _press("ZZ")
	_check(current_scene.route[-1] == Vector2i(1, 2), "undo back to the riverbank")
	await _press("R")
	_check(current_scene.route[-1] == Vector2i(2, 2), "undo restores the bridge")
	await _press("!RRUURRDDDRDUURRUURRDDR")
	_check(current_scene.won and current_scene._lit() == 3, "finish both stages")
	await _press("E")
	_check(current_scene.name == "GlowPier" and current_scene._lit() == 0, "restart")
	await process_frame
	print("Lantern Run passed")
	quit()
