extends Control


signal closed
signal next
signal restart
signal main_menu


@export var steps_label: Label
@export var blocks_label: Label


func set_steps(steps: int) -> void:
	steps_label.text = "Steps advanced: %s" % steps


func set_blocks(blocks: int) -> void:
	blocks_label.text = "Blocks used: %s" % blocks


func _on_next_level_pressed() -> void:
	next.emit()


func _on_restart_pressed() -> void:
	restart.emit()


func _on_main_menu_pressed() -> void:
	main_menu.emit()
