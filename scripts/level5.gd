extends "res://scripts/level_base.gd"
## 暮雷峰。三段风路由低到高，路线按场景中回声的顺序排列。
## 只提供方向提示，允许逆走、绕路或跳过任何一段再回来拾取。

var _points := PackedVector2Array()
var _anchors: Array[Node2D] = []
var _aim := Vector2.ZERO
var _step := 0

func _ready() -> void:
	target_count = $Echoes.get_child_count()
	next_scene = "res://scenes/boss.tscn"
	fade_tint = Color(0.09, 0.05, 0.23, 0.0)
	ending_line = "云层尽头传来振翅声"
	shaft_alpha = 0.10
	for echo in echo_root.get_children():
		var path = echo.get("platform")
		var anchor: Node2D = echo.get_node(path) if path is NodePath else null
		_anchors.append(anchor)
		_points.append(echo.position)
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

func _route_point(i: int) -> Vector2:
	var mount := _anchors[i]
	if not mount: return _points[i]
	if mount.has_method("drift"):
		return mount.position + Vector2(0, 43 - mount.area_height * 0.5)
	return mount.position - Vector2(0, 35)

func _next_from_floor(p: Vector2, goal: int) -> int:
	# 自存灯石出发时，正向走右侧风柱，反向走左侧石台。
	if p.y > 425.0:
		if p.x < 500.0: return 0
		if p.x < 1200.0: return 10 if goal <= 10 else 11
		if p.x < 1820.0: return 23 if goal <= 23 else 24
		return _points.size() - 1
	var nearest := 0
	var best := INF
	for i in _points.size():
		if _anchors[i] and _anchors[i].has_method("drift"): continue
		var d := p.distance_squared_to(_route_point(i))
		if d < best:
			best = d
			nearest = i
	return nearest + signi(goal - nearest)

func _process(delta: float) -> void:
	super._process(delta)
	if not is_inside_tree(): return
	queue_redraw()
	if lit or impact.active or echo_root.get_child_count() == 0: return
	var next := echo_root.get_child(0) as Node2D
	var goal := int(next.name.trim_prefix("Echo"))
	var p: Vector2 = player.position
	if player.is_on_floor():
		_step = _next_from_floor(p, goal)
	elif player.in_wind:
		for i in _anchors.size():
			var mount := _anchors[i]
			if not mount or not mount.has_method("drift"): continue
			if not mount.get_area_rect().has_point(p): continue
			_step = i
			if p.y < _route_point(i).y + 16.0:
				_step += signi(goal - i)
			break
	elif _step != goal and p.distance_to(_route_point(_step)) < 46.0:
		_step += signi(goal - _step)
	_aim = _route_point(_step)
	# 从地面和石台先指向可以横移进入的风口，入风后再指向柱顶。
	var entry := _anchors[_step]
	if player.is_on_floor() and entry and entry.has_method("drift") and not player.in_wind:
		_aim.y = clampf(p.y - 32.0, _aim.y, entry.position.y + entry.area_height * 0.5 - 30.0)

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
	draw_polyline(plume + PackedVector2Array([tip]), Color("26163be6"), 3.5, true)
	draw_colored_polygon(plume, Color("ffe694"))
	draw_line(tip-dir*8, tip, Color("fff8de"), 2.0, true)
	for i in 3:
		var u := fposmod(_t * 0.96 + i/3.0, 1.0)
		var spark := tip + dir * u * minf(62.0, to_target.length()-65.0)
		draw_circle(spark, sin(PI*u)*2.3, Color("fff4b4"), true, -1.0, true)
