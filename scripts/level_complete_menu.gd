extends Control

signal closed
signal next
signal restart
signal main_menu

func set_steps(steps: int) -> void:
	$StepCounter.text = "Steps advanced: %s" % steps
	
func set_blocks(blocks: int) -> void:
	$ArrowCounter.text = "Blocks used: %s" % blocks

func _on_next_level_pressed() -> void:
	next.emit()

func _on_restart_pressed() -> void:
	restart.emit()

func _on_main_menu_pressed() -> void:
	main_menu.emit()
