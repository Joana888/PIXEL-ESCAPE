extends Area2D
## 灯塔交互点：不覆盖背景里已有的灯塔剪影，只在窗前叠加一层点亮后的暖光。

signal activate_requested
signal lit

var is_lit := false
var player_near := false
var _t := 0.0

@onready var glow: Sprite2D = $Glow


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	glow.visible = false


func _on_body_entered(body: Node) -> void:
	if body.is_in_group("player"):
		player_near = true


func _on_body_exited(body: Node) -> void:
	if body.is_in_group("player"):
		player_near = false


func _unhandled_input(event: InputEvent) -> void:
	if is_lit or not player_near:
		return
	if event.is_action_pressed("interact"):
		activate_requested.emit()


func light_up() -> void:
	is_lit = true
	glow.visible = true
	lit.emit()


func _process(delta: float) -> void:
	_t += delta
	if is_lit:
		glow.rotation = sin(_t * 0.7) * 0.04
		glow.scale = Vector2.ONE * (1.5 + sin(_t * 1.8) * 0.12)
