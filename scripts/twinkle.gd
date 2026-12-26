extends Sprite2D
## 窗火 / 远处灯火的缓慢明灭。

@export var base_alpha := 0.42
@export var amp := 0.22
@export var speed := 1.3
@export var phase := 0.0

var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	modulate.a = base_alpha + sin(_t * speed + phase) * amp
