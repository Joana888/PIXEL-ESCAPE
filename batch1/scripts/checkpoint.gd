extends Node2D
## 存灯石：靠近后亮起，成为坠落时的回落点。

var is_lit := false

@onready var sprite: Sprite2D = $Sprite2D
@onready var halo: Sprite2D = $Halo


func _ready() -> void:
	halo.visible = false
	sprite.modulate = Color(0.75, 0.68, 0.70, 0.9)


func light_up() -> void:
	if is_lit:
		return
	is_lit = true
	halo.visible = true
	sprite.modulate = Color(1, 1, 1, 1)
	var tw := create_tween()
	tw.tween_property(halo, "modulate:a", 0.75, 0.5)
	tw.tween_property(halo, "scale", Vector2.ONE * 1.25, 0.7)
