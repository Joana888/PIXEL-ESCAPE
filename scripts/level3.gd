extends "res://scripts/level_base.gd"
## 鸣风谷

func _ready() -> void:
	target_count = $Echoes.get_child_count()
	next_scene = "res://scenes/level4.tscn"
	fade_tint = Color(0.04, 0.20, 0.19, 0.0)
	ending_line = "风又吹过了山谷"
	shaft_alpha = 0.10
	super._ready()
	# 只有这一段后续还有回声时才引路，途中过早掉出风柱后依旧能沿箭头重试。
	for wind in wind_root.get_children():
		var following:Node2D=wind.target
		var seen: Array[Node2D]=[]
		while is_instance_valid(following) and not seen.has(following):
			seen.append(following)
			for echo in echo_root.get_children():
				var at=echo.get("platform")
				if at is NodePath and echo.get_node_or_null(at)==following:
					wind.route_echoes.append(echo)
			if not following.has_method("drift"):break
			following=following.target

# 和绒灯使用同一个物理时钟，移动的风柱、上升范围与回声保持同步。
func _physics_process(dt:float) -> void:
	if not impact.active and not lit:
		for i in wind_root.get_child_count():
			var wind=wind_root.get_child(i)
			wind.drift(dt)
			_wind_rects[i]=wind.get_area_rect()
	super._physics_process(dt)
