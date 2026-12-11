extends "res://scripts/ui/components/ui_button.gd"


@export var icon_texture: AtlasTexture


@onready var texture: TextureRect = %Icon


var end_x: float
var tween: Tween


func _ready() -> void:
	super._ready()
	end_x = texture.position.x
	texture.texture = icon_texture
	texture.modulate.a = 0 #opacity


func _on_mouse_entered() -> void:
	slide_icon()

func _on_mouse_exited() -> void:
	hide_icon()

func slide_icon() -> void:
	#var end_x := texture.position.x
	texture.position.x = end_x - 100
	if tween:
		tween.kill()

	tween = create_tween().set_parallel(true)
	#change trans to TRANS_SPRING for little bounce at the end
	tween.tween_property(texture, "position:x", end_x, 0.2).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	tween.tween_property(texture, "modulate:a", 1, 0.2)

func hide_icon() -> void:
	if tween:
		tween.kill()
	tween = create_tween()
	tween.tween_property(texture, "modulate:a", 0, 0.15) 
