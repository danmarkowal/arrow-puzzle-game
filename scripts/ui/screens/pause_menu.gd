extends Control

class_name PauseMenu

signal closed


const LEVEL_SELECT: PackedScene = preload("res://scenes/ui/screens/level_menu.tscn")
const OPTIONS: PackedScene = preload("res://scenes/ui/screens/options_menu.tscn")
const CONFIRM_DIALOG: PackedScene = preload("res://scenes/ui/components/confirmation_message.tscn")
const MAIN_SCENE_PATH := "res://scenes/game/main.tscn"
const START_MENU_PATH := "res://scenes/ui/screens/start_menu.tscn"


@onready var overlays: Control = $Overlays
@onready var button_container = $Panel/VBoxContainer/Container


var build_manager: BuildManager


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("PauseMenuToggle"):
		closed.emit()
		get_viewport().set_input_as_handled()


func _on_continue_pressed() -> void:
	closed.emit()


func _on_level_select_pressed() -> void:
	var level_menu = _open(LEVEL_SELECT)
	level_menu.level_chosen.connect(_on_level_chosen)


func _on_level_chosen(index: int) -> void:
	if build_manager.user_layer.get_used_cells().is_empty():
		_level_confirmed(index)
		return
	var confirm = _open(CONFIRM_DIALOG)
	confirm.confirmed.connect(_level_confirmed.bind(index))


func _level_confirmed(index: int) -> void:
	GameState.start_level = index
	get_tree().paused = false
	get_tree().change_scene_to_packed(load(MAIN_SCENE_PATH) as PackedScene)


func _on_options_pressed() -> void:
	_open(OPTIONS)


func _on_main_menu_pressed() -> void:
	var confirm = _open(CONFIRM_DIALOG)
	confirm.confirmed.connect(_on_main_menu_confirmed)


func _on_main_menu_confirmed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_packed(load(START_MENU_PATH) as PackedScene)


func _open(scene: PackedScene) -> Control:
	var overlay: Control = scene.instantiate()
	add_child(overlay)
	overlay.closed.connect(_close.bind(overlay))
	return overlay


func _close(overlay: Control) -> void:
	overlay.queue_free()
	overlay = null
	button_container.process_mode = Node.PROCESS_MODE_INHERIT 
