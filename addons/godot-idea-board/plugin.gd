@tool
extends EditorPlugin

var godot_sekkei
var _board_visible := false

func _enter_tree():
	get_tree().set_meta("__editor_interface", get_editor_interface())

func _ready():
	# On first project import, plugins start before SVG textures are available.
	var filesystem = get_editor_interface().get_resource_filesystem()
	while not ResourceLoader.exists("res://addons/godot-idea-board/icon/handle.svg"):
		await filesystem.filesystem_changed

	godot_sekkei = load("res://addons/godot-idea-board/sekkei_main.tscn").instantiate()
	godot_sekkei.visible = _board_visible
	get_editor_interface().get_editor_main_screen().add_child(godot_sekkei)
	godot_sekkei.resource_previewer = get_editor_interface().get_resource_previewer()
	godot_sekkei.editor_interface = get_editor_interface()
	godot_sekkei.init()

func _exit_tree():
	if not is_instance_valid(godot_sekkei):
		return
	get_editor_interface().get_editor_main_screen().remove_child(godot_sekkei)
	godot_sekkei.queue_free()


func _has_main_screen():
	return true


func _get_plugin_name():
	return "Board"

func _get_plugin_icon():
	return get_editor_interface().get_editor_theme().get_icon("Panel", "EditorIcons")


func _make_visible(visible):
	_board_visible = visible
	if is_instance_valid(godot_sekkei):
		godot_sekkei.visible = visible


func _apply_changes():
	if is_instance_valid(godot_sekkei):
		godot_sekkei.save()


func _get_unsaved_status(for_scene: String) -> String:
	if for_scene.is_empty() and is_instance_valid(godot_sekkei):
		return godot_sekkei.unsaved_status()
	return ""


func _save_external_data():
	if is_instance_valid(godot_sekkei) and not godot_sekkei.save():
		godot_sekkei.save_recovery_copies()
