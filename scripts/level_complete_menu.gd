extends Control


signal closed
signal next
signal restart
signal main_menu


@onready var steps_counter: Label = $PanelContainer/Body/Stats/StepCounter
@onready var block_counter: Label = $PanelContainer/Body/Stats/BlockCounter


func set_steps(steps: int) -> void:
	steps_counter.text = "Steps advanced: %s" % steps
	
	
func set_blocks(blocks: int) -> void:
	block_counter.text = "Blocks used: %s" % blocks


func _on_next_level_pressed() -> void:
	next.emit()


func _on_restart_pressed() -> void:
	restart.emit()


func _on_main_menu_pressed() -> void:
	main_menu.emit()
