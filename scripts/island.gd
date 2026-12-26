extends AnimatableBody2D
## 背景里的浮岩机关：随场景轻轻浮动，部分踩后会碎散并复原。

enum Motion { FLOAT, BRITTLE }

@export var kind := Motion.FLOAT
@export var bob_amp := 7.0
@export var bob_speed := 0.85
@export var drift_amp := 8.0
@export var drift_speed := 0.48
@export var phase := 0.0
@export var crumble_delay := 0.26
@export var recover_time := 2.3

var _t := 0.0
var _base := Vector2.ZERO
var _busy := false

@onready var sprite: Sprite2D = $Sprite2D
@onready var collider: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	_base = position
	_t = phase


func _physics_process(delta: float) -> void:
	_t += delta
	position = _base + Vector2(
		sin(_t * drift_speed + phase) * drift_amp,
		sin(_t * bob_speed + phase) * bob_amp
	)


func has_crumbled() -> bool:
	# 淡出期间仍有支撑，以实际碰撞关闭为准。
	return kind == Motion.BRITTLE and collider.disabled


func on_stood(_player: CharacterBody2D) -> void:
	if kind == Motion.BRITTLE and not _busy:
		_busy = true
		var tw := create_tween()
		tw.tween_property(sprite, "modulate:a", 0.0, crumble_delay)
		tw.tween_callback(func() -> void: collider.disabled = true)
		tw.tween_interval(recover_time)
		tw.tween_callback(func() -> void:
			collider.disabled = false
			sprite.modulate.a = 1.0
			_busy = false
		)
