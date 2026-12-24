extends "res://scripts/level_base.gd"
## 第二关 · 蓝色城堡：第一关灯塔点亮后进入，点亮右端灯塔后返回标题。

func _ready() -> void:
	target_count = 8
	next_scene = "res://scenes/title.tscn"
	fade_tint = Color(0.02, 0.04, 0.12, 0.0)
	ending_line = "灯亮了"
	shaft_alpha = 0.12
	super._ready()
