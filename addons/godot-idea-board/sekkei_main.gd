#01. tool
@tool
#02. class_name

#03. extends
extends HSplitContainer
#-----------------------------------------------------------
#04. # docstring
## GraphEditの初期化とサイドバーの処理

#-----------------------------------------------------------
#05. signals
#-----------------------------------------------------------

#-----------------------------------------------------------
#06. enums
#-----------------------------------------------------------
enum DIALOG_TYPE{
	ADD,
	DUPLICATE,
	RENAME,
	REMOVE_CONFIRM,
	SAVE_CONFIRM
}
#-----------------------------------------------------------
#07. constants
#-----------------------------------------------------------


#-----------------------------------------------------------
#08. exported variables
#-----------------------------------------------------------

#-----------------------------------------------------------
#09. public variables
#-----------------------------------------------------------
var resource_previewer:EditorResourcePreview
var editor_interface:EditorInterface

var save_json_dir_path:String = ""

@onready var audio_stream_player = $AudioStreamPlayer

#-----------------------------------------------------------
#10. private variables
#-----------------------------------------------------------
@onready var _S = preload("res://addons/godot-idea-board/translation/translation.gd").get_translation_singleton(self)

var _is_left:bool = true

var _left_selected_text:String = ""
var _right_selected_text:String = ""

var _selected_index:int = -1
var _dialog_type:int = 0

var _confirmed_exec:Callable
#-----------------------------------------------------------
#11. onready variables
#-----------------------------------------------------------
@onready var no_data_reference_rect = $HSplitContainer/NoDataReferenceRect
@onready var sekkei_graph_1 = %SekkeiGraph1
@onready var sekkei_graph_2 = %SekkeiGraph2
@onready var sekkei_graph_3 = %SekkeiGraph3
@onready var window:Window = $Window

@onready var sidebar_v_box_container = %SidebarVBoxContainer

@onready var window_button:Button = %WindowButton
@onready var split_button:Button = %SplitButton
@onready var left_button:Button = %LeftButton
@onready var right_button:Button = %RightButton
@onready var reload_button:Button = %ReloadButton

@onready var add_button:Button = %AddButton
@onready var duplicate_button:Button = %DuplicateButton
@onready var rename_button:Button = %RenameButton
@onready var remove_button:Button = %RemoveButton

@onready var saved_item_list:ItemList = %SavedItemList

@onready var main_path_edit_button:Button = %MainPathEditButton
@onready var main_path_line_edit:LineEdit = %MainPathLineEdit


@onready var file_name_dialog:ConfirmationDialog = %FileNameDialog
@onready var file_name_line_edit:LineEdit = %FileNameLineEdit
@onready var file_name_label:Label = %FileNameLabel
@onready var file_name_message_label:Label = %FileNameMessageLabel

@onready var confirmation_dialog:ConfirmationDialog = $ConfirmationDialog
@onready var save_warning:AcceptDialog = $SaveWarning

#-----------------------------------------------------------
#12. optional built-in virtual _init method
#-----------------------------------------------------------

#-----------------------------------------------------------
#13. built-in virtual _ready method
#-----------------------------------------------------------
func _ready():
	saved_item_list.item_selected.connect(_on_item_selected)

	window_button.toggled.connect(_on_toggled_window_button)
	split_button.toggled.connect(_on_toggled_split_button)
	left_button.pressed.connect(_on_pressed_left_button)
	right_button.pressed.connect(_on_pressed_right_button)
	reload_button.pressed.connect(_on_pressed_reload_button)

	add_button.pressed.connect(_on_pressed_add_button)
	duplicate_button.pressed.connect(_on_pressed_duplicate_button)
	rename_button.pressed.connect(_on_pressed_rename_button)
	remove_button.pressed.connect(_on_pressed_remove_button)

	main_path_edit_button.pressed.connect(_on_pressed_main_path_edit_button)
	main_path_line_edit.focus_exited.connect(_on_focus_exited_main_path_line_edit)
	main_path_line_edit.text_submitted.connect(_on_text_submitted_main_path_line_edit)

	file_name_line_edit.text_changed.connect(_on_text_changed_file_name_line_edit)
	file_name_dialog.confirmed.connect(_on_confirmed_file_name_dialog)
	file_name_dialog.register_text_enter(file_name_line_edit)

	confirmation_dialog.confirmed.connect(_on_confirmed_confirmation_dialog)

	window.close_requested.connect(_on_close_requested_window)

	_translate()

func init():
	sekkei_graph_1.resource_previewer = resource_previewer
	sekkei_graph_1.editor_interface = editor_interface
	sekkei_graph_2.resource_previewer = resource_previewer
	sekkei_graph_2.editor_interface = editor_interface
	sekkei_graph_3.resource_previewer = resource_previewer
	sekkei_graph_3.editor_interface = editor_interface

	window_button.icon = sekkei_graph_1.get_icon("Window")
	left_button.icon = sekkei_graph_1.get_icon("PlayBackwards")
	right_button.icon = sekkei_graph_1.get_icon("Play")
	split_button.icon = sekkei_graph_1.get_icon("HSplitContainer")
	reload_button.icon = sekkei_graph_1.get_icon("Reload")

	main_path_edit_button.icon = sekkei_graph_1.get_icon("Edit")

	add_button.icon = sekkei_graph_1.get_icon("Add")
	duplicate_button.icon = sekkei_graph_1.get_icon("Duplicate")
	rename_button.icon = sekkei_graph_1.get_icon("Edit")
	remove_button.icon = sekkei_graph_1.get_icon("Remove")

#	メインのディレクトリパスを指定する

#	初期起動時はないので追加する
	if ProjectSettings.has_setting("godot_project_design_links/directory_path"):
		ProjectSettings.set_setting("godot_idea_board/directory_path", ProjectSettings.get_setting("godot_project_design_links/directory_path"))
		ProjectSettings.clear("godot_project_design_links/directory_path")
		ProjectSettings.clear("godot_project_design_links")
	if !ProjectSettings.has_setting("godot_idea_board/directory_path"):
		ProjectSettings.set_setting("godot_idea_board/directory_path", "res://addons/godot-idea-board/savedata/")
		var property_info = {
			"name": "godot_idea_board/directory_path",
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_DIR,
			"hint_string": ""
		}
		ProjectSettings.add_property_info(property_info)
		ProjectSettings.save()

	save_json_dir_path = ProjectSettings.get_setting("godot_idea_board/directory_path")
	main_path_line_edit.text = save_json_dir_path

	var dir = DirAccess.open("res://")
	if not dir.dir_exists(save_json_dir_path):
		dir.make_dir_recursive(save_json_dir_path)

	sekkei_graph_1.init(self)
	sekkei_graph_2.init(self)
	sekkei_graph_3.init(self)
	update_saved_item_list()

#-----------------------------------------------------------
#14. remaining built-in virtual methods
#-----------------------------------------------------------
func _confirm_discard(action: Callable):
	_dialog_type = DIALOG_TYPE.SAVE_CONFIRM
	confirmation_dialog.title = _S.tr("Edited data will not be saved.")
	confirmation_dialog.dialog_text = _S.tr("Edited data will not be saved.text")
	_confirmed_exec = action
	confirmation_dialog.popup_centered()


func _on_item_selected(index:int):
	if index < 0 or index >= saved_item_list.item_count:
		return
	var graph = sekkei_graph_1 if _is_left else sekkei_graph_2
	if graph.visible and graph.dirty:
		# Capture the pane before the confirmation dialog takes focus.
		_select_current(graph)
		_confirm_discard(_selected_sekkei_graph_update.bind(index, graph))
	else:
		_selected_sekkei_graph_update(index, graph)


func _select_current(graph):
	_selected_index = -1
	for i in saved_item_list.item_count:
		if saved_item_list.get_item_metadata(i) == graph.save_json_file_path:
			_selected_index = i
			saved_item_list.select(i)
			break


func _on_pressed_left_button():
	_is_left = true
	_select_current(sekkei_graph_1)

func _on_pressed_right_button():
	_is_left = false
	_select_current(sekkei_graph_2)

func _on_toggled_window_button(button_pressed:bool):
	if button_pressed:
		if not _load_graph(sekkei_graph_3, sekkei_graph_1.save_json_file_path):
			window_button.set_pressed_no_signal(false)
			return

		var base_size = editor_interface.get_base_control().size / 2

		var win:int = DisplayServer.window_get_current_screen()
		var pos:Vector2i = DisplayServer.window_get_position()
		window.show()
		window.position = pos + Vector2i(32,32)
		window.size = base_size
	elif window.visible:
		if sekkei_graph_3.dirty:
			window_button.set_pressed_no_signal(true)
			_confirm_discard(_close_window)
		else:
			_close_window()


func _on_toggled_split_button(button_pressed:bool):
	if not button_pressed:
		if sekkei_graph_2.dirty:
			split_button.set_pressed_no_signal(true)
			_confirm_discard(_close_split)
		else:
			_close_split()
		return
	if not sekkei_graph_1.visible or not _load_graph(sekkei_graph_2, sekkei_graph_1.save_json_file_path):
		split_button.set_pressed_no_signal(false)
		return
	_right_selected_text = _left_selected_text
	_is_left = true
	left_button.disabled = false
	right_button.disabled = false
	left_button.button_pressed = true
	sekkei_graph_2.visible = true
	window_button.disabled = true


func _close_split():
	split_button.set_pressed_no_signal(false)
	_is_left = true
	left_button.disabled = true
	right_button.disabled = true
	sekkei_graph_2.visible = false
	sekkei_graph_2.dirty = false
	window_button.disabled = false
	_select_current(sekkei_graph_1)


func _on_pressed_reload_button():
	if sekkei_graph_1.dirty or (sekkei_graph_2.visible and sekkei_graph_2.dirty):
		_confirm_discard(_reload_boards)
		return
	_reload_boards()


func _reload_boards():
	save_json_dir_path = ProjectSettings.get_setting("godot_idea_board/directory_path")
	update_saved_item_list()


func _on_pressed_add_button():
	_dialog_type = DIALOG_TYPE.ADD
	file_name_dialog.title = _S.tr("Add json file.")
	file_name_dialog.dialog_text = "\n\n" + _S.tr("Add json file.")
	file_name_line_edit.text = ""
	file_name_message_label.text = ""
	file_name_dialog.popup_centered()
	_on_text_changed_file_name_line_edit(file_name_line_edit.text)
	file_name_line_edit.grab_focus()

func _on_pressed_duplicate_button():
	if _selected_index == -1 or not save(): return
	file_name_dialog.title = _S.tr("Duplicate json file.")
	file_name_dialog.dialog_text = "\n\n" + _S.tr("Duplicate json file.")+"\nOrg : " + saved_item_list.get_item_metadata(_selected_index)
	file_name_line_edit.text = saved_item_list.get_item_text(_selected_index)
	file_name_message_label.text = ""
	_dialog_type = DIALOG_TYPE.DUPLICATE
	file_name_dialog.popup_centered()
	_on_text_changed_file_name_line_edit(file_name_line_edit.text)
	file_name_line_edit.grab_focus()

func _on_pressed_rename_button():
	if _selected_index == -1 or not save(): return
	file_name_dialog.title = _S.tr("Rename json file.")
	file_name_dialog.dialog_text = "\n\n" + _S.tr("Rename json file.")+"\nOrg : " + saved_item_list.get_item_metadata(_selected_index)
	file_name_line_edit.text = saved_item_list.get_item_text(_selected_index)
	file_name_message_label.text = ""
	_dialog_type = DIALOG_TYPE.RENAME
	file_name_dialog.popup_centered()
	_on_text_changed_file_name_line_edit(file_name_line_edit.text)
	file_name_line_edit.grab_focus()

func _on_pressed_remove_button():
	if _selected_index == -1 or not save(): return
	_dialog_type = DIALOG_TYPE.REMOVE_CONFIRM
	confirmation_dialog.title = _S.tr("Delete json file.")
	confirmation_dialog.dialog_text = _S.tr("Delete json file.")
	confirmation_dialog.popup_centered()


func _on_pressed_main_path_edit_button():
	main_path_edit_button.release_focus()
	main_path_line_edit.editable = true
	main_path_line_edit.grab_focus()
	main_path_line_edit.select_all()
	main_path_line_edit.mouse_filter = Control.MOUSE_FILTER_PASS

func _on_focus_exited_main_path_line_edit():
	if !main_path_line_edit.text.ends_with("/"):
		main_path_line_edit.text = main_path_line_edit.text + "/"
	var new_text = main_path_line_edit.text
	main_path_line_edit.editable = false
	var dir = DirAccess.open("res://")
	if !dir.dir_exists(new_text):
		printerr(_S.tr("main_dir_not_exists") % new_text)
		return
	ProjectSettings.set_setting("godot_idea_board/directory_path", new_text)
	ProjectSettings.save()
	print(_S.tr("main_changed_dir_path") % ProjectSettings.get_setting("godot_idea_board/directory_path"))
	save_json_dir_path = new_text
	main_path_line_edit.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _on_text_submitted_main_path_line_edit(_new_text:String):
	main_path_line_edit.release_focus()

func _on_text_changed_file_name_line_edit(new_text:String):
	if new_text.is_valid_filename() or new_text == "":
		file_name_message_label.text = ""
	else:
		file_name_message_label.text = _S.tr("[{0}.json] is invalid name.") % new_text

	var filepath = save_json_dir_path + file_name_line_edit.text + ".json"
	if FileAccess.file_exists(filepath):
		file_name_message_label.text = _S.tr("[{0}] is already exists.") % filepath


func _on_confirmed_file_name_dialog():
	var filepath = save_json_dir_path + file_name_line_edit.text + ".json"
	if !file_name_line_edit.text.is_valid_filename():
		printerr(tr("[{0}] is invalid filepath.") % file_name_line_edit.text)
		return
	if FileAccess.file_exists(filepath):
		printerr(tr("[{0}] is already exists.", filepath))
		return

	match _dialog_type:
		DIALOG_TYPE.ADD:
			var file = FileAccess.open(filepath,FileAccess.WRITE)
			file.store_string("{}")
		DIALOG_TYPE.DUPLICATE:
			var dir = DirAccess.open("res://")
			var old_filepath = saved_item_list.get_item_metadata(_selected_index)
			dir.copy(old_filepath, filepath)
			pass
		DIALOG_TYPE.RENAME:
			var dir = DirAccess.open("res://")
			var old_filepath = saved_item_list.get_item_metadata(_selected_index)
			dir.rename(old_filepath, filepath)
	editor_interface.get_resource_filesystem().scan()
	_on_pressed_reload_button.call_deferred()


func _on_confirmed_confirmation_dialog():
	match _dialog_type:
		DIALOG_TYPE.REMOVE_CONFIRM:
			# 削除確定
			var filepath = saved_item_list.get_item_metadata(_selected_index)
			if !FileAccess.file_exists(filepath):
				printerr(_S.tr("[{0}] is not exists.") % filepath)
				_on_pressed_reload_button.call_deferred()
				return
			var dir = DirAccess.open("res://")
			dir.remove(filepath)

			_on_pressed_reload_button.call_deferred()
			# 非表示状態にする
			sekkei_graph_1.visible = false
			no_data_reference_rect.visible = true
		DIALOG_TYPE.SAVE_CONFIRM:
			_confirmed_exec.call()
			pass
		_:
			pass


func _on_close_requested_window():
	if sekkei_graph_3.dirty:
		window.always_on_top = false
		_dialog_type = DIALOG_TYPE.SAVE_CONFIRM
		confirmation_dialog.title = _S.tr("Edited data will not be saved.")
		confirmation_dialog.dialog_text = _S.tr("Edited data will not be saved.text")
		_confirmed_exec = _close_window
		confirmation_dialog.popup_centered()
		window.always_on_top = true
	else:
		_close_window()

#-----------------------------------------------------------
#15. public methods
#-----------------------------------------------------------
func _open_graphs() -> Array:
	var graphs := []
	if sekkei_graph_1.visible:
		graphs.append(sekkei_graph_1)
	if sekkei_graph_2.visible:
		graphs.append(sekkei_graph_2)
	if window.visible:
		graphs.append(sekkei_graph_3)
	return graphs


func unsaved_status() -> String:
	for graph in _open_graphs():
		if graph.dirty:
			return _S.tr("board_unsaved")
	return ""


func save_recovery_copies():
	# Godot can proceed to exit after calling _save_external_data. If a
	# conflict blocked the requested save, retain each draft outside res://.
	var directory := "user://idea-board-recovery"
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		push_error("Cannot create " + directory)
		return
	for graph in _open_graphs():
		if not graph.dirty:
			continue
		var contents := JSON.stringify(graph.layout_data())
		var stem: String = graph.save_json_file_path.get_file().get_basename()
		var filename := "%s-%s-%s.json" % [stem, graph.name, contents.sha256_text().left(16)]
		var path := directory.path_join(filename)
		if not FileAccess.file_exists(path) or FileAccess.get_file_as_string(path) != contents:
			if not _write_complete(path, contents):
				push_error("Cannot save draft " + path)
				continue
			print("Idea Board recovery copy saved to ", path)


func _warn(key: String, path: String) -> bool:
	save_warning.title = _S.tr("board_save_warning")
	save_warning.dialog_text = _S.tr(key) % path
	if save_warning.is_inside_tree() and not save_warning.visible:
		save_warning.popup_centered()
	return false


func save() -> bool:
	# An editor-wide save may run even while Board is hidden.
	var ok := true
	var visited := {}
	for graph in _open_graphs():
		var path: String = graph.save_json_file_path
		if graph.dirty and not visited.has(path):
			visited[path] = true
			if not save_graph(graph):
				ok = false
	return ok


func save_graph(source) -> bool:
	var path: String = source.save_json_file_path
	if path.is_empty():
		return false
	var peers := []
	for graph in _open_graphs():
		if graph == source or graph.save_json_file_path != path:
			continue
		if graph.dirty:
			return _warn("board_save_conflict", path)
		peers.append(graph)

	# A different editor process may have changed or removed this file.
	if path == source.loaded_path:
		if not FileAccess.file_exists(path) or FileAccess.get_file_as_string(path).sha256_text() != source.loaded_version:
			return _warn("board_disk_changed", path)
	var data: Dictionary = source.layout_data()
	var contents := JSON.stringify(data)
	if not _write_complete(path, contents):
		return _warn("board_write_failed", path)

	source.loaded_path = path
	source.loaded_version = contents.sha256_text()
	source.dirty = false
	for peer in peers:
		if not peer.is_inside_tree():
			continue # Godot may request a final save after detaching the screen.
		var old_zoom: float = peer.zoom
		var old_scroll: Vector2 = peer.scroll_offset
		peer.load_layout(path, contents, data)
		peer.zoom = old_zoom
		peer.scroll_offset = old_scroll
	return true


func _write_complete(path: String, contents: String) -> bool:
	var temp_path := path + ".tmp-" + str(OS.get_process_id()) + "-" + str(Time.get_ticks_usec())
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if not file:
		return false
	file.store_string(contents)
	file.flush()
	var success := file.get_error() == OK and file.get_length() == contents.to_utf8_buffer().size()
	file.close()
	# Replace the layout only after a complete write in the same directory.
	if not success or DirAccess.rename_absolute(temp_path, path) != OK:
		DirAccess.remove_absolute(temp_path)
		return false
	return true


func get_save_files() -> Array[String]:
	var files:Array[String] = []
	var dir = DirAccess.open(save_json_dir_path)
	if not dir:
		return files
	for file in dir.get_files():
		if file.get_extension() == "json":
			files.append(file)
		pass
	return files

func update_saved_item_list():
	var save_file_paths = get_save_files()
#	var selected_texts:Array[String] = []
#	for index in saved_item_list.get_selected_items():
#		selected_texts.append(saved_item_list.get_item_text(index))
	saved_item_list.clear()
	var index:int = 0
	for json_path in save_file_paths:
		saved_item_list.add_item(json_path.get_basename())
		saved_item_list.set_item_metadata(index, save_json_dir_path + json_path)
		saved_item_list.set_item_tooltip(index, save_json_dir_path + json_path)
		index += 1

	if index == 0:
		# 空だったら非表示にする
		sekkei_graph_1.visible = false
		no_data_reference_rect.visible = true
	else:
		sekkei_graph_1.visible = true
		no_data_reference_rect.visible = false

#	読み込みなおす
	var exists_left := false
	var exists_right := false
	for item_index in saved_item_list.item_count:
		if saved_item_list.get_item_text(item_index) == _left_selected_text:
			exists_left = _selected_sekkei_graph_update(item_index, sekkei_graph_1)
		if split_button.button_pressed and saved_item_list.get_item_text(item_index) == _right_selected_text:
			exists_right = _selected_sekkei_graph_update(item_index, sekkei_graph_2)
	if split_button.button_pressed and (not exists_left or not exists_right):
		_close_split()
	if not exists_left:
		_selected_index = -1
		sekkei_graph_1.visible = false
		no_data_reference_rect.visible = true
	else:
		_select_current(sekkei_graph_1 if _is_left else sekkei_graph_2)
	main_path_line_edit.text = save_json_dir_path


func select_by_json_path(path:String, graph = null) -> bool:
	if not graph:
		graph = sekkei_graph_1 if _is_left else sekkei_graph_2
	if graph.dirty:
		return false
	for index in saved_item_list.item_count:
		if saved_item_list.get_item_metadata(index) == path:
			return _selected_sekkei_graph_update(index, graph)
	return false


func _load_graph(graph, path: String) -> bool:
	if path.is_empty():
		return false
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		return _warn("board_load_failed", path)
	var contents := file.get_as_text()
	var parsed := JSON.new()
	if parsed.parse(contents) != OK or not parsed.data is Dictionary:
		return _warn("board_load_failed", path)
	# A new layout starts as {}. Never reinterpret unrelated JSON as an
	# empty board or silently drop card types this editor cannot round-trip.
	var data: Dictionary = parsed.data
	if not data.is_empty() and not data.get("data") is Array:
		return _warn("board_load_failed", path)
	for card in data.get("data", []):
		if not card is Dictionary or card.get("node") not in ["Label", "TextDocument", "Group", "Link", "File", "LineHandle"]:
			return _warn("board_load_failed", path)
	graph.load_layout(path, contents, data)
	return true


func _selected_sekkei_graph_update(index:int, graph) -> bool:
	if not _load_graph(graph, saved_item_list.get_item_metadata(index)):
		_select_current(graph)
		return false
	_selected_index = index
	if graph == sekkei_graph_1:
		_left_selected_text = saved_item_list.get_item_text(index)
		sekkei_graph_1.visible = true
	elif graph == sekkei_graph_2:
		_right_selected_text = saved_item_list.get_item_text(index)
	no_data_reference_rect.visible = false
	saved_item_list.select(index, true)
	return true


func _close_window():
	window.hide()
	window_button.set_pressed_no_signal(false)
	sekkei_graph_3.dirty = false

#
# 翻訳
#
func _translate():
	window_button.tooltip_text = _S.tr("tooltip_main_window_button")
	split_button.tooltip_text = _S.tr("tooltip_main_split_button")
	left_button.tooltip_text = _S.tr("tooltip_main_left_button")
	right_button.tooltip_text = _S.tr("tooltip_main_right_button")
	reload_button.tooltip_text = _S.tr("tooltip_main_reload_button")
	add_button.tooltip_text = _S.tr("tooltip_main_add_button")
	duplicate_button.tooltip_text = _S.tr("tooltip_main_duplicate_button")
	rename_button.tooltip_text = _S.tr("tooltip_main_rename_button")
	remove_button.tooltip_text = _S.tr("tooltip_main_remove_button")
	main_path_line_edit.tooltip_text = _S.tr("tooltip_main_main_path_line_edit")
	main_path_edit_button.tooltip_text = _S.tr("tooltip_main_main_path_line_edit")
