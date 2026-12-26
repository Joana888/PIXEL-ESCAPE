extends Node2D
## 垂藤 / 吊铃的轻摆：从顶边悬垂，随气流缓慢摇动。

@export var amplitude := 0.075
@export var speed := 1.1
@export var phase := 0.0

var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	rotation = sin(_t * speed + phase) * amplitude
