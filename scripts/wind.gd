extends Node2D
## 云隙风柱：视觉上的上升气流，判定矩形由 main 统一读取，避免多风柱状态冲突。

@export var area_width := 78.0
@export var area_height := 330.0


func get_area_rect() -> Rect2:
	# 精灵中心位于 (x, y_bottom - height/2)
	return Rect2(global_position.x - area_width * 0.5,
			global_position.y - area_height * 0.5,
			area_width, area_height)


func _process(delta: float) -> void:
	$Sprite2D.offset.y = -sin(Time.get_ticks_msec() * 0.0012) * 3.0
