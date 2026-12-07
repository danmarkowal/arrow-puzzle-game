extends Control


signal closed


@onready var overlays: Control = $Overlays


const LEVEL_SELECT = preload("res://scenes/level_menu.tscn")
const OPTIONS = preload("res://scenes/options_menu.tscn")
const CONFIRM_DIALOG = preload("res://scenes/confirmation_message.tscn")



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
	var confirm = _open(CONFIRM_DIALOG)
	confirm.confirmed.connect(_level_confirmed.bind(index))


func _level_confirmed(index: int) -> void:
	GameState.start_level = index
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _on_options_pressed() -> void:
	_open(OPTIONS)


func _on_main_menu_pressed() -> void:
	var confirm = _open(CONFIRM_DIALOG)
	confirm.confirmed.connect(_on_main_menu_confirmed)


func _on_main_menu_confirmed() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/start_menu.tscn")


func _open(scene: PackedScene) -> Control:
	var overlay: Control = scene.instantiate()
	overlays.add_child(overlay)
	$Panel/VBoxContainer/Container.process_mode = Node.PROCESS_MODE_DISABLED
	overlay.closed.connect(_close.bind(overlay))
	return overlay

	
func _close(overlay: Control) -> void:
	overlay.queue_free()
	overlay = null
	$Panel/VBoxContainer/Container.process_mode = Node.PROCESS_MODE_INHERIT
