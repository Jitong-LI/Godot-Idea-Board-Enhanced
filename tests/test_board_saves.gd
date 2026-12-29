@tool
extends EditorPlugin
# Enabled only in a disposable project by run_editor_test.py.

const MAIN := "res://examples/lantern_run/boards/Lantern Run.json"
const SPARE := "res://examples/lantern_run/boards/Spare.json"

var failed := false
var board
var plugin


func _ready():
	_run.call_deferred()


func _frames(n := 3):
	for i in n:
		await get_tree().process_frame


func _check(ok: bool, what: String):
	if not ok:
		failed = true
		push_error("FAIL " + what)
	else:
		print("PASS " + what)


func _select(path: String):
	var list = board.saved_item_list
	for i in list.item_count:
		if list.get_item_metadata(i) == path:
			list.select(i)
			list.item_selected.emit(i)
			await _frames()
			return
	_check(false, "fixture in sidebar " + path)


func _disk(path: String, id := 21, field := "text_edit_text") -> String:
	var layout = JSON.parse_string(FileAccess.get_file_as_string(path))
	for card in layout.data:
		if card.id == id:
			return card[field]
	return ""


func _body(graph) -> String:
	return graph.get_node_from_id(21).text_edit.text


func _type(field, letter: String) -> String:
	# Exercise real CodeEdit/LineEdit signals. Never set dirty or emit text_changed.
	var before: String = field.text
	field.grab_focus()
	field.deselect()
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = letter.to_upper().unicode_at(0)
		event.unicode = letter.unicode_at(0)
		event.pressed = pressed
		get_tree().root.push_input(event)
	await _frames()
	if field.text.length() != before.length() + 1 or not field.text.contains(letter):
		_check(false, "physical key reached " + field.name)
	return field.text


func _save(graph):
	graph._canvas_menu.save_button.pressed.emit()
	await _frames()


func _switch_checks(left):
	await _select(MAIN)
	_check(not left.dirty, "loading does not mark notes as edited")
	var original := _disk(MAIN)
	_check(plugin._get_unsaved_status("").is_empty(), "no exit warning for a clean layout")
	var draft := await _type(left.get_node_from_id(21).text_edit, "q")
	_check(not plugin._get_unsaved_status("").is_empty(), "quit warns about a draft")
	_check(left.dirty, "note input during startup marks the board immediately")
	# The old init timer cleared genuine edits after 1.1 seconds.
	await get_tree().create_timer(1.3).timeout
	_check(left.dirty, "a startup edit survives deferred initialization")
	await _select(SPARE)
	var dialog = board.confirmation_dialog
	_check(dialog.visible and left.save_json_file_path == MAIN, "switching prompts before replacing a note")
	if dialog.visible:
		dialog.get_cancel_button().pressed.emit()
		await _frames()
		_check(not dialog.visible and left.dirty and _body(left) == draft, "cancel keeps the draft")
		await _select(SPARE)
		dialog.get_ok_button().pressed.emit()
		await _frames()
		_check(left.save_json_file_path == SPARE and _disk(MAIN) == original, "discard switches without saving")
	await _select(MAIN)
	await get_tree().create_timer(1.3).timeout
	_check(_body(left) == original and not left.dirty, "discarded edit stays discarded")
	for id in [21, 1]:
		var kind := "note title" if id == 21 else "label"
		var header := await _type(left.get_node_from_id(id).header_line_edit, "h")
		_check(left.dirty, "typing in a " + kind + " marks the layout")
		await _save(left)
		_check(not left.dirty and _disk(MAIN, id, "header_text") == header, "toolbar persists " + kind)
	await _select(SPARE)
	_check(not dialog.visible and left.save_json_file_path == SPARE, "saved board switches without a false prompt")
	await _select(MAIN)


func _split_checks(left, right):
	board.split_button.button_pressed = true
	await get_tree().create_timer(1.3).timeout
	_check(left.save_json_file_path == MAIN and right.save_json_file_path == MAIN, "split starts on the same file")
	var draft := await _type(left.get_node_from_id(21).text_edit, "l")
	await _save(left)
	_check(_disk(MAIN) == draft, "left save writes the edited note")
	if DisplayServer.get_name() != "headless":
		_check(get_editor_interface().save_scene() == OK, "save the scene in a rendered editor")
		await _frames(6)
		_check(_disk(MAIN) == draft, "left toolbar save survives editor scene save")
	_check(_body(right) == draft and not right.dirty, "left save refreshes a clean right pane")
	# Invoke the editor's actual save callback without headless thumbnail rendering.
	plugin._apply_changes()
	await _frames()
	_check(_disk(MAIN) == draft, "global save cannot undo the left toolbar save")
	var other := await _type(right.get_node_from_id(21).text_edit, "r")
	await _save(right)
	_check(_body(left) == other and not left.dirty, "right save refreshes a clean left pane")
	if DisplayServer.get_name() != "headless":
		_check(get_editor_interface().save_scene() == OK, "save the scene again")
		await _frames(6)
		_check(_disk(MAIN) == other, "right toolbar save survives editor scene save")
	plugin._apply_changes()
	await _frames()
	_check(_disk(MAIN) == other, "global save cannot undo the right toolbar save")
	draft = await _type(left.get_node_from_id(21).text_edit, "s")
	plugin._apply_changes()
	await _frames()
	_check(_disk(MAIN) == draft and _body(right) == draft, "global save writes a single dirty copy and refreshes its peer")

	board.right_button.button_pressed = true
	board.right_button.pressed.emit()
	await _select(SPARE)
	_check(right.save_json_file_path == SPARE and left.save_json_file_path == MAIN, "switch only the right layout")
	draft = await _type(left.get_node_from_id(21).text_edit, "a")
	other = await _type(right.get_node_from_id(21).text_edit, "b")
	plugin._apply_changes()
	await _frames()
	_check(_disk(MAIN) == draft and _disk(SPARE) == other, "distinct files save both edits independently")

	# Closing the split must offer to discard only the right-hand draft.
	var spare_on_disk := _disk(SPARE)
	draft = await _type(left.get_node_from_id(21).text_edit, "k")
	other = await _type(right.get_node_from_id(21).text_edit, "e")
	board.split_button.button_pressed = false
	await _frames()
	var dialog = board.confirmation_dialog
	_check(dialog.visible, "closing the split asks about right-hand edits")
	if dialog.visible:
		dialog.get_cancel_button().pressed.emit()
		await _frames()
		_check(board.split_button.button_pressed and right.visible and right.dirty and _body(right) == other, "cancel keeps the split and right draft")
		board.split_button.button_pressed = false
		await _frames()
		dialog.get_ok_button().pressed.emit()
		await _frames()
		_check(not right.visible and left.dirty and _body(left) == draft, "discarding the right pane leaves left edits intact")
		plugin._apply_changes()
		await _frames()
		_check(_disk(MAIN) == draft and _disk(SPARE) == spare_on_disk, "closing the split does not save the discarded draft")
	board.split_button.button_pressed = true
	await _frames()


func _conflict_checks(left, right):
	board.right_button.button_pressed = true
	board.right_button.pressed.emit()
	await _select(MAIN)
	await get_tree().create_timer(1.3).timeout
	_check(left.save_json_file_path == MAIN and right.save_json_file_path == MAIN, "both panes target the same file for conflict test")
	var before := FileAccess.get_file_as_string(MAIN)
	var draft := await _type(left.get_node_from_id(21).text_edit, "x")
	var other := await _type(right.get_node_from_id(21).text_edit, "y")
	plugin._apply_changes()
	await _frames()
	_check(FileAccess.get_file_as_string(MAIN) == before, "conflicting drafts cannot overwrite the file")
	_check(left.dirty and right.dirty and _body(left) == draft and _body(right) == other, "both conflicting drafts survive")
	var warning = board.get("save_warning")
	_check(warning != null and warning.visible, "global save explains the conflict")
	if not warning or not warning.visible:
		return
	plugin._save_external_data()
	var recovered := []
	var folder := "user://idea-board-recovery"
	for name in DirAccess.get_files_at(folder):
		recovered.append(_disk(folder.path_join(name)))
	_check(draft in recovered and other in recovered, "failed external save keeps both drafts as recovery files")
	_check(FileAccess.get_file_as_string(MAIN) == before, "recovery leaves the shared JSON untouched")
	warning.get_ok_button().pressed.emit()
	await _frames()
	await _save(left)
	_check(warning.visible and FileAccess.get_file_as_string(MAIN) == before, "toolbar save also blocks conflicting edits")
	warning.get_ok_button().pressed.emit()
	await _frames()
	await _select(MAIN)
	_check(board.confirmation_dialog.visible, "reloading the right draft requires an explicit discard")
	if not board.confirmation_dialog.visible:
		return
	board.confirmation_dialog.get_ok_button().pressed.emit()
	await _frames()
	_check(left.dirty and not right.dirty and _body(left) == draft, "discarding one draft keeps the other")
	await _save(left)
	_check(_disk(MAIN) == draft and _body(right) == draft, "resolved conflict can be saved and shared again")


func _external_change_check(left):
	# Simulate a teammate editing the disposable JSON outside the Godot editor.
	var draft := await _type(left.get_node_from_id(21).text_edit, "z")
	var layout = JSON.parse_string(FileAccess.get_file_as_string(MAIN))
	for card in layout.data:
		if card.id == 21:
			card.text_edit_text = "External edit"
	var file = FileAccess.open(MAIN, FileAccess.WRITE)
	file.store_string(JSON.stringify(layout))
	file.close()
	await _save(left)
	var warning = board.get("save_warning")
	_check(warning != null and warning.visible, "warn about an external edit")
	_check(_disk(MAIN) == "External edit" and left.dirty and _body(left) == draft, "external edit and local draft both survive")
	if warning and warning.visible:
		warning.get_ok_button().pressed.emit()
		await _frames()


func _run():
	var screen = get_editor_interface().get_editor_main_screen()
	for i in 300:
		board = screen.find_child("SekkeiMain", true, false)
		if board:
			break
		await _frames(1)
	for node in get_tree().root.find_children("*", "EditorPlugin", true, false):
		if node.get_script() and node.get_script().resource_path == "res://addons/godot-idea-board/plugin.gd":
			plugin = node
			break
	if not board or not plugin:
		_check(false, "board and save callback loaded")
		get_tree().quit(1)
		return
	# Let the initial scene finish opening before requesting focus. No wait
	# is inserted between opening the board layout and typing the first edit.
	if DisplayServer.get_name() != "headless":
		for i in 300:
			if get_editor_interface().get_edited_scene_root() and not get_editor_interface().get_resource_filesystem().is_scanning():
				break
			await _frames(1)
		await _frames(12)
	get_editor_interface().set_main_screen_editor("Board")
	await _frames()
	await _switch_checks(board.sekkei_graph_1)
	var unrelated := "res://examples/lantern_run/boards/Unrelated.json"
	await _select(unrelated)
	_check(board.save_warning.visible and board.sekkei_graph_1.save_json_file_path == MAIN, "ordinary JSON is never opened as a board")
	if board.save_warning.visible:
		board.save_warning.get_ok_button().pressed.emit()
		await _frames()
	await _save(board.sekkei_graph_1)
	_check(FileAccess.get_file_as_string(unrelated) == '{"score":7}', "a board save leaves unrelated JSON intact")
	await _split_checks(board.sekkei_graph_1, board.sekkei_graph_2)
	await _conflict_checks(board.sekkei_graph_1, board.sekkei_graph_2)
	await _external_change_check(board.sekkei_graph_1)
	if not failed:
		print("Board saves passed")
	get_tree().quit(1 if failed else 0)
