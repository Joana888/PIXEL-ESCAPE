extends Area2D
## 回声：藏在支路与高处的暖金微光，碰到即收集，不弹提示、不打断节奏。

signal collected(echo)

var _base_y := 0.0
var _t := 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var halo: Sprite2D = $Halo


func _ready() -> void:
	_base_y = position.y
	_t = randf() * TAU
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_t += delta
	position.y = _base_y + sin(_t * 1.9) * 5.0
	halo.modulate.a = 0.45 + 0.25 * sin(_t * 2.6)
	sprite.rotation = sin(_t * 0.9) * 0.12


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		collected.emit(self)
		queue_free()
