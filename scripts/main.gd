extends "res://scripts/level_base.gd"
## 第一关 · 绯樱渡（粉色）：点亮灯塔后进入第二关（月镜湖）。

func _ready() -> void:
	target_count = 12
	next_scene = "res://scenes/level2.tscn"
	fade_tint = Color(0.10, 0.04, 0.07, 0.0)
	ending_line = "第一盏灯亮了"
	shaft_alpha = 0.11
	super._ready()
