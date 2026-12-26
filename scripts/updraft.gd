extends "res://scripts/wind.gd"
## 旋转的四叶纸风车和逆向飞过的细线，指明风向与起点。
var t := 0.0
var active := 0.0
@onready var player: Node2D = $"../../Player"
const GOLD := Color("ffe79b")

func _process(dt: float) -> void:
	super._process(dt)
	t += dt
	active = move_toward(active, 1.0 if get_area_rect().has_point(player.global_position) else 0.0, dt*5.0)
	queue_redraw()

func _draw() -> void:
	var half := area_height * 0.5
	var reach := area_width * 0.5
	for side in [-1.0, 1.0]:
		var points := PackedVector2Array()
		var shades := PackedColorArray()
		for k in 26:
			var y := lerpf(-half, half - 4.0, k / 25.0)
			points.append(Vector2(side * (reach - 4.0 + sin(k*0.39 + t*2.7)*3.0), y))
			shades.append(Color(0.07,0.27,0.33,0.15 * smoothstep(0,5,k) + active*0.045))
		var strip := points.duplicate()
		var colors := shades.duplicate()
		for k in range(points.size()-1,-1,-1):
			strip.append(Vector2(0,points[k].y))
			colors.append(Color(0.20,0.69,0.75,0.035 + active*0.09))
		draw_polygon(strip,colors)
		draw_polyline(points, Color(0.055,0.21,0.24,0.19), 2.1, true)
		draw_polyline(points, Color(0.92,1.0,0.92,0.76+active*0.22), 1.1+active, true)
	for i in 14:
		var progress := fposmod(t*0.49 + i*0.214, 1.0)
		var x := sin(i*16.7 + t*1.5) * (reach - 9.0)
		var p := Vector2(x, half - progress * area_height)
		draw_line(p, p + Vector2(0, 10+i%6), Color(1.0,0.98,0.79,0.67*sin(PI*progress)), 1.35, true)
	for i in 4:
		var u := fposmod(i*0.25+t*0.27,1.0)
		var p := Vector2(0.0,half-26-u*(area_height-38))
		var tip := p-Vector2(0,8)
		draw_polyline(PackedVector2Array([p+Vector2(-12,0),tip,p+Vector2(12,0)]),Color(0.08,0.21,0.28,0.5*sin(PI*u)),4.0,true)
		draw_polyline(PackedVector2Array([p+Vector2(-12,0),tip,p+Vector2(12,0)]),Color(1.0,1.0,0.86,0.96*sin(PI*u)),2.1,true)
	var pivot := Vector2(0,half-14)
	draw_line(pivot,pivot+Vector2(0,14),GOLD,2.0,true)
	for i in 4:
		draw_set_transform(pivot,t*3.9 + i*PI/2)
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO,Vector2(-4,-13),Vector2(8,-12),Vector2(6,-5)]),GOLD if i%2==0 else Color("fffade"))
		draw_colored_polygon(PackedVector2Array([Vector2.ZERO,Vector2(-4,-13),Vector2(1,-6)]),Color("cf7838"))
	draw_set_transform(Vector2.ZERO)
	draw_circle(pivot,2.3,Color("ffeec8"))
