@tool
extends EditorPlugin
# Enabled only in the throwaway project built by run_editor_test.py.

const LAYOUT = "res://examples/lantern_run/boards/Lantern Run.json"
const CANAL = "res://examples/lantern_run/glass_canal.tscn"
var failed := false


func _ready():
	_run.call_deferred()


func _frames(n: int = 3):
	for i in n:
		await get_tree().process_frame


func _check(ok: bool, what: String):
	if not ok:
		failed = true
		push_error("FAIL " + what)
	else:
		print("PASS " + what)


func _key(code, command := false, shift := false):
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.pressed = down
		event.command_or_control_autoremap = command
		event.shift_pressed = shift
		get_tree().root.push_input(event)


func _type(bar, text: String):
	bar.query.text = text
	bar.query.text_changed.emit(text)


func _run():
	var screen = get_editor_interface().get_editor_main_screen()
	for i in 300:
		if screen.find_child("SekkeiMain", true, false):
			break
		await _frames(1)
	var board = screen.find_child("SekkeiMain", true, false)
	_check(board != null, "plugin initializes on first import")
	if DisplayServer.get_name() != "headless":
		for i in 300:
			if get_editor_interface().get_edited_scene_root() and not get_editor_interface().get_resource_filesystem().is_scanning():
				break
			await _frames(1)
		await _frames(12)
	get_editor_interface().set_main_screen_editor("Board")
	await _frames()
	_check(board.select_by_json_path(LAYOUT), "load the shared layout")
	var graph = board.sekkei_graph_1
	var bar = graph.search_bar
	var original = FileAccess.get_file_as_string(LAYOUT)
	await get_tree().create_timer(1.3).timeout
	graph.grab_focus()
	_key(KEY_F, true)
	await _frames()
	_check(bar.visible and bar.query.has_focus(), "board shortcut focuses the query")
	_type(bar, "   ")
	_check(bar._hits.is_empty() and bar.open.disabled, "whitespace query")
	_type(bar, "GlaSsCANAL")
	_check(bar._hits.size() == 1 and bar.open.tooltip_text == CANAL, "scene root name")
	_type(bar, "glass_canal.tscn")
	_check(bar._hits[0].node.path == CANAL, "filename ranked above linked mentions")
	_type(bar, "#brid")
	_check(bar._hits.is_empty(), "hashtags match whole tags")
	_type(bar, " #BRIDGE   撤步 ")
	_check(bar._hits.size() == 1 and bar.open.tooltip_text == CANAL, "Unicode note and hashtag")
	_type(bar, "灯火接力")
	_check(bar._hits.size() == 1 and bar.open.disabled, "label without a scene")
	_type(bar, "#灯笼")
	bar.matches.about_to_popup.emit()
	_check(bar.matches.get_popup().item_count == 2, "result list")
	_key(KEY_ENTER)
	_check(bar._current == 1, "next result")
	_key(KEY_ENTER)
	_check(bar._current == 0, "wrap forward")
	_key(KEY_ENTER, false, true)
	_check(bar._current == 1, "wrap backward")
	graph.zoom = 0.55
	var zoom_before = graph.zoom
	_type(bar, "#塌桥")
	await _frames()
	var note = graph.get_node_from_id(21)
	_check(note.selected and graph.zoom == zoom_before, "select card without changing zoom")
	_check(note.get_rect().position.y > bar.get_rect().end.y, "title stays clear of the search bar")
	_type(bar, "GlassCanal")
	await _frames()
	_check(graph.get_node_from_id(22).get_rect().get_center().distance_to(graph.size / 2) < 2, "center at non-unit zoom")
	_check(not graph.dirty, "search leaves a clean layout clean")
	_type(bar, "lantern_run.gd")
	_check(bar.choose.visible and bar.choose.get_popup().item_count == 2, "both scenes offered for shared script")
	_key(KEY_ENTER, true)
	await _frames()
	_check(bar.choose.get_popup().visible and graph.is_visible_in_tree(), "ask before opening one of several scenes")
	bar.choose.get_popup().hide()
	bar.query.grab_focus()
	_type(bar, "#塌桥")
	_key(KEY_DOWN, true)
	_check(graph.is_visible_in_tree(), "modified arrow never opens a scene")
	_key(KEY_ENTER, true)
	await _frames(8)
	_check(get_editor_interface().get_edited_scene_root().scene_file_path == CANAL, "open the connected level")
	_check(FileAccess.get_file_as_string(LAYOUT) == original, "no implicit board save")
	get_editor_interface().set_main_screen_editor("Board")
	await _frames()
	# Make the content differ from the saved JSON. Never write it back.
	note.text_edit.grab_focus()
	note.text_edit.insert_text_at_caret("临时编辑 #jam-test ")
	await _frames()
	_key(KEY_F, true)
	_check(bar.query.has_focus(), "shortcut also works in an edited note")
	_type(bar, "#Jam-Test 临时")
	_check(bar._hits.size() == 1 and graph.dirty, "find unsaved edits and preserve dirty state")
	graph.get_node_from_id(42).queue_free()
	bar.open.pressed.emit()
	_check(bar.open.disabled and graph.is_visible_in_tree(), "deleted connection invalidates open action")
	_key(KEY_ESCAPE)
	_check(not bar.visible and graph.has_focus(), "escape restores canvas focus")
	board.split_button.button_pressed = true
	await _frames(8)
	var right = board.sekkei_graph_2
	right.grab_focus()
	_key(KEY_F, true)
	_check(right.search_bar.visible and not bar.visible, "shortcut targets the focused split pane")
	_type(right.search_bar, "#jam-test")
	_check(right.search_bar._hits.is_empty(), "no leaking edits between panes")
	board.split_button.button_pressed = false

	var scaled = JSON.parse_string(original)
	scaled.editor_scale = get_editor_interface().get_editor_scale() / 1.25
	graph.reset(scaled)
	await _frames(8)
	var scaled_note = graph.get_node_from_id(21)
	_check(graph.snapping_distance == 20 and scaled_note.position_offset == Vector2(600, 260), "positions and snapping scale together")
	_check(scaled.data[3].position_offset_x == 480, "scaling leaves input layout intact")
	# Round-trip the board, saving only to a separate file in the disposable copy.
	var round_trip = "res://roundtrip.json"
	graph.save_json_file_path = round_trip
	graph.save()
	var saved = JSON.parse_string(FileAccess.get_file_as_string(round_trip))
	graph.reset(saved)
	await _frames(8)
	bar.start()
	_type(bar, "#塌桥")
	_check(bar.open.tooltip_text == CANAL, "saved note retains its exact scene link")
	graph.reset({"data": [
		{"id": 101, "node": "Label", "header_text": "同名", "position_offset_x": 15, "selectable": false},
		{"id": 101, "node": "Label", "header_text": "同名", "position_offset_x": 1200},
		{"id": 102, "node": "File", "path": "res://missing.tscn", "position_offset_x": 0},
		{"id": 103, "node": "File", "path": "res://third.tscn", "position_offset_x": 0},
		{"id": 104, "node": "LineHandle", "from_node_id": 101, "to_node_id": 103, "is_main_handle": true}
	]})
	await _frames(12)
	bar.start()
	_type(bar, "同名")
	_check(bar._hits.size() == 2 and bar.open.disabled, "ambiguous saved IDs do not imply a scene")
	_check(not bar._hits[0].node.selectable and bar._outline.visible, "locked card highlighted without unlocking")
	var first = graph.scroll_offset.x
	bar._cycle(1)
	_check(graph.scroll_offset.x > first + 500, "duplicate IDs navigate by live instance")
	_type(bar, "missing.tscn")
	_check(bar._hits.size() == 1 and bar.open.disabled, "missing scene still searchable")
	bar._hits[0].node.queue_free()
	await _frames()
	_check(bar._hits.is_empty(), "deleted search result invalidated")
	_type(bar, "third.tscn")
	bar.open.pressed.emit()
	await _frames(8)
	_check(get_editor_interface().get_edited_scene_root() is Node3D, "open a 3D scene")
	get_editor_interface().set_main_screen_editor("Board")
	await _frames()
	var legacy = JSON.parse_string(FileAccess.get_file_as_string("res://addons/godot-idea-board/savedata/help.json"))
	graph.reset(legacy)
	await _frames(16)
	bar.start()
	_type(bar, "Nested group")
	_check(not bar._hits.is_empty() and bar._hits[0].node.graph_node_type == "Group", "find a group on the original help board")
	_type(bar, "hoge.json")
	_check(bar._hits.size() >= 3, "find old text and file cards")
	_check(FileAccess.get_file_as_string(LAYOUT) == original, "source layout unchanged at end")
	if not failed:
		print("Board search passed")
	get_tree().quit(1 if failed else 0)
