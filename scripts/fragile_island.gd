extends "res://scripts/island.gd"
## 裂缝从亮起到碎裂的计时条，与实际碰撞关闭时刻一致。
var pulse := 0.0
func on_stood(player: CharacterBody2D) -> void:
	if kind == Motion.BRITTLE and not _busy:
		pulse = crumble_delay
	super.on_stood(player)

func _process(dt: float) -> void:
	if pulse <= 0.0: return
	pulse = maxf(0.0, pulse - dt)
	queue_redraw()

func _draw() -> void:
	if pulse<=0.0: return
	var k := pulse/crumble_delay
	var span : float = collider.shape.size.x*0.5*k
	draw_line(Vector2(-span,1),Vector2(span,1),Color("fffabb"),3.0,true)
	for i in 9:
		var p := Vector2((i-4)*7.0, 8.0+(1.0-k)*(24+i*11%17))
		draw_circle(p,(i%3+1)*k,Color("ffdc97"))
