extends CharacterBody2D
## 绒灯：精准平台跳跃 —— 可变高度跳跃、土狼时间、跳跃缓冲、空中连蹦、蹬墙跳、借风上升、滑翔。
## 无战斗、无生命值；坠出画面由关卡送回最近的存灯石。

signal fell
signal jumped
signal glided

@export var move_speed := 290.0
@export var accel := 2500.0
@export var air_accel := 1750.0
@export var friction := 2300.0
@export var gravity := 1380.0
@export var jump_velocity := -710.0
@export var chain_jump_velocity := -710.0
@export var max_fall_speed := 640.0
@export var glide_fall_speed := 92.0
@export var coyote_time := 0.13
@export var jump_buffer_time := 0.14
@export var wall_slide_speed := 120.0
@export var wall_jump_x := 330.0
@export var wall_jump_y := -545.0
@export var wind_lift := 900.0

var lamp_oil := 100.0
var max_lamp_oil := 100.0
var gliding := false
var in_wind := false
var wall_dir := 0.0

var _coyote := 0.0
var _buffer := 0.0
var _jump_cut := true
var _wall_lock := 0.0
var _was_on_floor := false
var _oil_boost := 0.0
var _wing_phase := 0.0
var chain_jumps_left := 1
var _chain_flash := 0.0

@onready var sprite: AnimatedSprite2D = $Sprite2D
@onready var glow: Sprite2D = $Glow
@onready var puff: CPUParticles2D = $Puff


func _ready() -> void:
	add_to_group("player")
	# 原始飞蛾插画朝左：默认不翻转朝左，向右移动时翻转朝右
	sprite.flip_h = false
	sprite.play("fly")


func reset_at(pos: Vector2) -> void:
	global_position = pos
	velocity = Vector2.ZERO
	_buffer = 0.0
	_coyote = 0.0
	_wall_lock = 0.0
	_jump_cut = true
	chain_jumps_left = 1
	_chain_flash = 0.0
	lamp_oil = max_lamp_oil


func add_light_boost(seconds: float) -> void:
	_oil_boost = max(_oil_boost, seconds)


func _physics_process(delta: float) -> void:
	var dir: float = Input.get_axis("move_left", "move_right")
	var on_floor := is_on_floor()
	_wall_lock = max(0.0, _wall_lock - delta)

	# 水平移动：蹬墙跳后短暂锁定，避免立刻贴回墙面
	if _wall_lock <= 0.0:
		if dir != 0.0:
			var a := accel if on_floor else air_accel
			velocity.x = move_toward(velocity.x, dir * move_speed, a * delta)
			sprite.flip_h = dir > 0.0
		else:
			velocity.x = move_toward(velocity.x, 0.0, friction * delta)
	else:
		sprite.flip_h = velocity.x > 0.0

	# 土狼时间；落地 / 风柱中恢复连蹦次数
	if on_floor:
		_coyote = coyote_time
		chain_jumps_left = 1
	else:
		_coyote = max(0.0, _coyote - delta)
	if in_wind:
		chain_jumps_left = 1

	# 跳跃缓冲
	if Input.is_action_just_pressed("jump"):
		_buffer = jump_buffer_time
	else:
		_buffer = max(0.0, _buffer - delta)

	# 墙面方向与贴墙缓降
	wall_dir = 0.0
	if not on_floor and is_on_wall_only():
		wall_dir = -1.0 if get_wall_normal().x > 0.5 else 1.0
		if velocity.y > wall_slide_speed:
			velocity.y = move_toward(velocity.y, wall_slide_speed, gravity * 1.8 * delta)

	# 起跳：地面 / 土狼 / 蹬墙 / 空中连蹦
	if _buffer > 0.0:
		if _coyote > 0.0:
			velocity.y = jump_velocity
			_buffer = 0.0
			_coyote = 0.0
			_jump_cut = false
			chain_jumps_left = 1
			puff.restart()
			jumped.emit()
		elif wall_dir != 0.0:
			velocity.x = -wall_dir * wall_jump_x
			velocity.y = wall_jump_y
			_buffer = 0.0
			_wall_lock = 0.16
			_jump_cut = false
			chain_jumps_left = 1
			sprite.flip_h = velocity.x > 0.0
			puff.restart()
			jumped.emit()
		elif chain_jumps_left > 0:
			# 空中连跳：纯竖直向上再抬一次（与地面跳等高，总高度约两倍），
			# 不额外给前进推力，并收掉部分水平惯性，避免「往前冲」而错过平台
			velocity.y = chain_jump_velocity
			velocity.x *= 0.42
			_buffer = 0.0
			_jump_cut = false
			chain_jumps_left -= 1
			_chain_flash = 0.30
			puff.restart()
			jumped.emit()

	# 固定完整跳跃高度：短按也保证跳得够高，第一格与高处跳台都能稳定到达

	# 风柱上升气流
	if in_wind:
		velocity.y = move_toward(velocity.y, -215.0, wind_lift * delta)
		velocity.x = move_toward(velocity.x, dir * move_speed * 0.9, air_accel * delta)
		gliding = false
	else:
		velocity.y = min(velocity.y + gravity * delta, max_fall_speed)

	# 滑翔：空中按住 Shift，缓慢下落，消耗灯油
	gliding = false
	if not on_floor and not in_wind and Input.is_action_pressed("glide") \
			and velocity.y > 0.0 and lamp_oil > 0.0:
		velocity.y = min(velocity.y, glide_fall_speed)
		lamp_oil = max(0.0, lamp_oil - 20.0 * delta)
		gliding = true

	# 灯油恢复：落地或靠近灯火
	_oil_boost = max(0.0, _oil_boost - delta)
	if on_floor or _oil_boost > 0.0:
		lamp_oil = min(max_lamp_oil, lamp_oil + 46.0 * delta)

	move_and_slide()

	# 落地瞬间通知碎瓦
	var on_floor_now := is_on_floor()
	if on_floor_now and not _was_on_floor:
		var ground := _get_ground_platform()
		if ground != null and ground.has_method("on_stood"):
			ground.on_stood(self)
	_was_on_floor = on_floor_now

	# 扇翅循环帧（滑翔时放慢，连蹦瞬间加快）+ 姿态倾斜
	_wing_phase += delta * 5.0
	sprite.speed_scale = 0.58 if gliding else (1.35 if _chain_flash > 0.0 else 1.0)
	var target_rot := 0.0
	if gliding:
		target_rot = 0.22 if not sprite.flip_h else -0.22
	elif wall_dir != 0.0:
		target_rot = -0.18 if wall_dir > 0.0 else 0.18
	sprite.rotation = lerp(sprite.rotation, target_rot, clampf(delta * 9.0, 0.0, 1.0))
	_chain_flash = max(0.0, _chain_flash - delta)
	var flash := _chain_flash / 0.30
	sprite.scale = Vector2(0.29 * (1.0 - flash * 0.10), 0.29 * (1.0 + flash * 0.14))
	glow.modulate.a = 0.55 + 0.18 * sin(_wing_phase * 0.45) + flash * 0.35

	if global_position.y > 565.0:
		fell.emit()


func _get_ground_platform() -> Node:
	for i in get_slide_collision_count():
		var col := get_slide_collision(i)
		if col.get_normal().y < -0.5:
			return col.get_collider()
	return null
