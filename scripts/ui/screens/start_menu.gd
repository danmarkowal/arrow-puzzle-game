extends Control


const LEVEL_SELECT: PackedScene = preload("res://scenes/ui/screens/level_menu.tscn")
const OPTIONS: PackedScene = preload("res://scenes/ui/screens/options_menu.tscn")
const CREDITS: PackedScene = preload("res://scenes/ui/screens/credits.tscn")
const MAIN_SCENE_PATH := "res://scenes/game/main.tscn"


@onready var button_container: Container = $Content/UI/StartMenuButtons
@onready var overlays: Control = $Overlays


func _ready() -> void:
	MusicPlayer.play()


func _on_play_button_pressed() -> void:
	var level_menu = _open(LEVEL_SELECT)
	level_menu.level_chosen.connect(_on_level_chosen)


func _on_level_chosen(index: int) -> void:
	GameState.start_level = index
	get_tree().change_scene_to_packed(load(MAIN_SCENE_PATH) as PackedScene)


func _on_options_button_pressed() -> void:
	_open(OPTIONS)


func _on_credits_pressed() -> void:
	_open(CREDITS)


func _on_exit_button_pressed() -> void:
	get_tree().quit()


func _open(scene: PackedScene) -> Control:
	var overlay: Control = scene.instantiate()
	overlays.add_child(overlay)
	overlay.closed.connect(_close.bind(overlay))
	return overlay


func _close(overlay: Control) -> void:
	overlay.queue_free()
	button_container.process_mode = Node.PROCESS_MODE_INHERIT 
