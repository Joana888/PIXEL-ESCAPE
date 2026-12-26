extends Node2D
## 蝙蝠的落点提示。花瓣收拢到判定半径，俯冲时向外散开。
const BERRY := Color("#922f51")
const GOLD := Color("#ffca68")
const LIGHT := Color("#fff0bc")
var phase := 0.0
var burst := false

func set_phase(k: float, striking: bool) -> void:
	phase = k
	burst = striking
	queue_redraw()

func _draw() -> void:
	var r := 54.0 + (24.0 * phase if burst else 19.0 * (1.0 - phase))
	for i in 8:
		var a := TAU * i / 8.0 + (phase - 1.0) * 0.52
		if not burst:
			draw_arc(Vector2.ZERO, r, a + 0.09, a + PI/4 - 0.09, 14, BERRY, 3.2, true)
			draw_arc(Vector2.ZERO, r - 1.1, a + 0.09, a + PI/4 - 0.09, 14, LIGHT, 1.4, true)
		var p := Vector2.from_angle(a) * r
		var length := (1.0 if i % 2 == 0 else 0.64) * (1.0 + phase * 0.35)
		draw_set_transform(p, a + (phase * 1.7 if burst else 0.0), Vector2.ONE * length)
		draw_colored_polygon(PackedVector2Array([Vector2(-10,0),Vector2(2,-4),Vector2(8,-3),Vector2(10,0),Vector2(8,3),Vector2(2,4)]), BERRY)
		draw_colored_polygon(PackedVector2Array([Vector2(-7,0),Vector2(4,-2.6),Vector2(8,0),Vector2(4,2.6)]), GOLD)
		draw_circle(Vector2(14,0), 1.6, LIGHT)
		draw_set_transform(Vector2.ZERO)
