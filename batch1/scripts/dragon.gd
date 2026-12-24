extends Node2D
## 云隙中的紫金龙：沿场景盘旋、朝向主角、预警后俯冲；碰到主角只送回存灯石。

signal hit

enum State { PATROL, LOCK, STRIKE, RECOVER }

@export var min_x := 720.0
@export var max_x := 2080.0
@export var cruise_y := 150.0
@export var detect_radius := 250.0
@export var lock_duration := 1.15
@export var cooldown_time := 4.6
@export var body_scale := 0.15

var state := State.PATROL
var _t := 0.0
var _state_t := 0.0
var _cooldown := 1.5
var _target := Vector2.ZERO
var _origin := Vector2.ZERO
var _hit_done := false
var _player: Node2D = null

@onready var body: Sprite2D = $Body
@onready var warn: Sprite2D = $Warn
@onready var claw: Sprite2D = $Claw
@onready var aura: Sprite2D = $Aura


func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player")
	_origin = Vector2(min_x + 280, cruise_y)
	global_position = _origin
	body.scale = Vector2(body_scale, body_scale)
	warn.visible = false
	claw.visible = false
	_aura_setup()


func _aura_setup() -> void:
	aura.modulate.a = 0.16


func _process(delta: float) -> void:
	_t += delta
	_state_t += delta
	_cooldown = max(0.0, _cooldown - delta)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")

	var ppos := _player.global_position if _player != null else Vector2(120, 430)
	match state:
		State.PATROL:
			_patrol(delta, ppos)
		State.LOCK:
			_lock(delta, ppos)
		State.STRIKE:
			_strike(delta, ppos)
		State.RECOVER:
			_recover(delta)

	# 紫金龙贴图头朝左：主角在右侧时翻转朝右
	body.flip_h = ppos.x > global_position.x + 6.0
	# 盘旋姿态：轻微倾斜与扇翅呼吸
	var flap := 1.0 + sin(_t * 4.6) * 0.028
	var tilt := sin(_t * 1.5) * 0.075
	if state == State.STRIKE:
		tilt = (0.24 if ppos.x > global_position.x else -0.24)
		flap = 1.06
	body.scale = Vector2(body_scale * flap, body_scale * (2.0 - flap))
	body.rotation = lerp(body.rotation, tilt, clampf(delta * 7.0, 0.0, 1.0))
	aura.modulate.a = 0.14 + 0.05 * sin(_t * 2.0) + (0.16 if state == State.LOCK else 0.0)

	# 触碰判定：仅俯冲阶段有效，避免盘旋时无意撞人
	if state == State.STRIKE and not _hit_done:
		if global_position.distance_to(ppos + Vector2(0, -22)) < 54.0:
			_hit_done = true
			hit.emit()


func _patrol(delta: float, ppos: Vector2) -> void:
	var cx := (min_x + max_x) * 0.5
	var span := (max_x - min_x) * 0.5
	var tx := cx + sin(_t * 0.28) * span
	var ty := cruise_y + sin(_t * 0.72 + 0.8) * 18.0
	global_position = global_position.lerp(Vector2(tx, ty), clampf(delta * 1.8, 0.0, 1.0))
	warn.visible = false
	claw.visible = false
	# 主角靠近且不在起始区时，进入预警锁定
	if _cooldown <= 0.0 and ppos.x > 520.0 and ppos.x < max_x + 180.0:
		if global_position.distance_to(ppos + Vector2(0, -30)) < detect_radius:
			_enter_lock(ppos)


func _enter_lock(ppos: Vector2) -> void:
	state = State.LOCK
	_state_t = 0.0
	_target = ppos + Vector2(0, -26)
	warn.visible = true
	warn.global_position = global_position + Vector2(0, 10)
	warn.modulate.a = 0.32


func _lock(delta: float, ppos: Vector2) -> void:
	# 锁定期间缓慢跟随，给玩家明确躲避时间
	_target = _target.lerp(ppos + Vector2(0, -26), clampf(delta * 2.0, 0.0, 1.0))
	global_position.y = lerp(global_position.y, cruise_y + sin(_t * 0.8) * 12.0, delta * 2.5)
	warn.global_position = global_position + Vector2(0, 8)
	var k := clampf(_state_t / lock_duration, 0.0, 1.0)
	warn.scale = Vector2.ONE * (0.70 + k * 0.50 + sin(_t * 18.0) * 0.04)
	warn.modulate.a = 0.28 + 0.32 * abs(sin(_t * 9.0))
	if _state_t >= lock_duration:
		state = State.STRIKE
		_state_t = 0.0
		_hit_done = false
		warn.visible = false
		claw.visible = true
		claw.global_position = _target
		claw.modulate.a = 0.85
		claw.scale = Vector2.ONE * 0.6


func _strike(delta: float, _ppos: Vector2) -> void:
	var k := clampf(_state_t / 0.52, 0.0, 1.0)
	var ease_k := k * k * (3.0 - 2.0 * k)
	global_position = global_position.lerp(_target, clampf(delta * (5.0 + 7.0 * ease_k), 0.0, 1.0))
	claw.scale = Vector2.ONE * (0.6 + k * 0.7)
	claw.modulate.a = 0.85 * (1.0 - k * 0.55)
	if _state_t >= 0.62:
		state = State.RECOVER
		_state_t = 0.0
		_cooldown = cooldown_time
		claw.visible = false


func _recover(delta: float) -> void:
	var tx := clampf(global_position.x, min_x, max_x)
	var ty := cruise_y + sin(_t * 0.7) * 20.0
	global_position = global_position.lerp(Vector2(tx, ty), clampf(delta * 2.2, 0.0, 1.0))
	if _state_t >= 1.15:
		state = State.PATROL
		_state_t = 0.0
