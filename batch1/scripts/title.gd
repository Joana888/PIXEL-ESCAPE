extends Control
## 标题页：静态封面负责构图，界面只留一处轻微呼吸的开始提示。

@onready var start_hint: Label = $StartHint


func _ready() -> void:
	var tw := create_tween().set_loops()
	tw.tween_property(start_hint, "modulate:a", 0.52, 1.4)
	tw.tween_property(start_hint, "modulate:a", 1.0, 1.4)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("start") or event.is_action_pressed("ui_accept"):
		get_tree().change_scene_to_file("res://scenes/prologue.tscn")
