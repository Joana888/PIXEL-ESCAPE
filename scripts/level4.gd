extends "res://scripts/level_base.gd"
## 琥珀林。先折回左侧树冠，再沿第二棵树左右交替攀高。
## 金羽只推荐线路，不限制拾取顺序。掉队后从所在支点引回漏掉的回声。

var _branches := PackedVector2Array()
var _aim := Vector2.ZERO

func _ready() -> void:
	target_count = $Echoes.get_child_count()
	next_scene = "res://scenes/level5.tscn"
	fade_tint = Color(0.28, 0.10, 0.04, 0.0)
	ending_line = "林间的灯次第亮起"
	shaft_alpha = 0.10
	for echo in echo_root.get_children():
		_branches.append(echo.position)
	super._ready()

func _process(delta: float) -> void:
	super._process(delta)
	if not is_inside_tree(): return
	queue_redraw()
	if lit or impact.active or echo_root.get_child_count() == 0: return
	var next := echo_root.get_child(0) as Node2D
	var goal := int(next.name.trim_prefix("Echo"))
	var p: Vector2 = player.position
	var span := next.position - p
	if absf(span.x) <= 325.0 and span.y >= -297.0:
		_aim = next.position
	elif player.in_wind:
		_aim = _branches[3] if p.x < 1150.0 else _branches[12]
	elif player.is_on_floor() or _aim == Vector2.ZERO:
		_aim = _waypoint(p, goal)

func _waypoint(p: Vector2, goal: int) -> Vector2:
	# 存灯石下方的地面与上层分开找路，避免从谷底直指够不到的高台。
	if p.y > 422.0:
		if p.x < 500.0: return _branches[1]
		if p.x < 1150.0: return $Winds/Wind0.position
		if p.x < 1800.0: return _branches[12]
		return _branches[22]
	var near := 0
	for i in _branches.size():
		if p.distance_squared_to(_branches[i]) < p.distance_squared_to(_branches[near]):
			near = i
	return _branches[near + signi(goal - near)]

func _draw() -> void:
	if lit or impact.active or echo_root.get_child_count() == 0: return
	var start: Vector2 = player.position - Vector2(0, 10)
	var to_target := _aim - start
	if to_target.length() < 62.0: return
	var dir := to_target.normalized()
	var side := dir.orthogonal()
	var beat := sin(_t * 5.0)
	var tip := start + dir * (61.0 + beat * 3.0)
	var plume := PackedVector2Array([tip, tip-dir*14+side*7, tip-dir*10, tip-dir*14-side*7])
	draw_polyline(plume + PackedVector2Array([tip]), Color("5c2a38ce"), 3.5, true)
	draw_colored_polygon(plume, Color("ffe694"))
	draw_line(tip-dir*8, tip, Color("fff8de"), 2.0, true)
	for i in 3:
		var u := fposmod(_t * 0.96 + i/3.0, 1.0)
		var spark := tip + dir * u * minf(62.0, to_target.length()-65.0)
		draw_circle(spark, sin(PI*u)*2.3, Color("fff4b4"), true, -1.0, true)
