extends "res://scripts/level_base.gd"
## 第二关 · 月镜湖

func _ready() -> void:
	target_count = 8
	next_scene = "res://scenes/level3.tscn"
	fade_tint = Color(0.02, 0.04, 0.12, 0.0)
	ending_line = "水面倒映出通往山谷的灯火"
	shaft_alpha = 0.12
	super._ready()
