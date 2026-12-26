extends Node2D
## 云隙中的蝙蝠：沿场景盘旋、朝向主角、预警后俯冲；命中后由关卡处理重生与回声。

signal hit

enum State { PATROL, LOCK, STRIKE, RECOVER, RECOIL, FLEE, AWAY }
var _retreat := Vector2.ZERO
var _flinch := 0.0
var _returning := 0.0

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
var _contact:=preload("res://scripts/bat_contact.gd").new()
var _last_relative:=Vector2.ZERO
var _has_prior:=false
var _player: Node2D = null

@onready var body: Sprite2D = $Rig/Body
@onready var warn: Node2D = $Warn
@onready var claw: Node2D = $Claw
@onready var aura: Sprite2D = $Aura


func _ready() -> void:
	_player = get_tree().get_first_node_in_group("player")
	_origin = Vector2(min_x + 280, cruise_y)
	global_position = _origin
	body.scale = Vector2(body_scale, body_scale)
	$Rush.volume_db=-3.0
	$Impact.volume_db=-5.0
	warn.visible = false
	claw.visible = false
	_aura_setup()


func _aura_setup() -> void:
	aura.modulate.a = 0.16


func _process(delta: float) -> void:
	if state==State.AWAY: return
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
		State.RECOIL:
			var u:=clampf(_state_t/_flinch,0,1)
			global_position=contact+_retreat*(1.0-pow(1.0-u,4))+Vector2(0,-5*sin(PI*u))
			if u>=1.0: disengage()
		State.FLEE:
			_escape(delta)
			return

	var fold := 0.0
	var spread := 0.0
	var tilt := -0.07*cos($Rig/Wings.beat)
	if state == State.LOCK:
		spread = smoothstep(lock_duration-0.26,lock_duration,_state_t)
		tilt = -0.17
	elif state == State.STRIKE:
		spread = 1.0-smoothstep(0,0.08,_state_t)
		fold = smoothstep(0,0.08,_state_t)*(1.0-smoothstep(DIVE,DIVE+0.105,_state_t))
		tilt = -minf(1.24,atan2(_target.y-launch.y,absf(_target.x-launch.x))) * fold
	elif state == State.RECOVER:
		tilt = 0.45*(1.0-smoothstep(0.0,0.45,_state_t))
	if state == State.PATROL or state == State.LOCK:
		var dx := (_target.x if state == State.LOCK else ppos.x)-global_position.x
		if absf(dx)>16: facing = -signf(dx)
	$Rig.scale.x = facing
	$Rig.rotation = lerp_angle($Rig.rotation,tilt*facing,1.0-exp(-delta*19))
	$Rig/Wings.animate(delta,state==State.LOCK,fold,spread)
	$Rig.position.y = $Rig/Wings.bob
	aura.modulate.a = 0.13 + 0.15*spread
	if _returning>0:
		_returning=maxf(0.0,_returning-delta)
		modulate.a=1.0-_returning/0.36
	queue_redraw()
	_test_contact()
	# 最后一帧仍有位移。先扫完这段轨迹，再切回收翅，避免末端命中被当作擦碰。
	if is_diving() and _state_t>=DIVE+IMPACT_TIME and is_processing():
		disengage()

func reset_contact()->void:
	_has_prior=false
	_contact.reset()

func is_diving() -> bool:
	return state==State.STRIKE

func _present() -> bool:
	return state!=State.FLEE and state!=State.AWAY and is_visible_in_tree()

func can_be_struck() -> bool:
	return _present() and not is_diving()

func _interrupt_dive() -> void:
	warn.hide()
	claw.hide()
	$Rush.stop()
	$Impact.stop()
	reset_contact()
	var cam:=get_viewport().get_camera_2d()
	if cam: cam.offset=Vector2.ZERO
	contact=global_position
	_state_t=0.0
	_returning=0.0
	modulate.a=1.0

func deflect(side:float, window:float) -> void:
	_interrupt_dive()
	state=State.RECOIL
	_flinch=window
	_retreat=Vector2(11*side,-6)
	queue_redraw()

func frighten(axis:Vector2) -> void:
	_interrupt_dive()
	state=State.FLEE
	var side:=signf(axis.x) if absf(axis.x)>0.1 else facing
	_retreat=Vector2(side,-1)
	$Rush.pitch_scale=1.55
	$Rush.play(0.05)
	queue_redraw()

func _escape(dt:float) -> void:
	# 先怔住一下，随后掉头，急促振翅飞出画面。逃离时翼膜没有伤害。
	var u:=smoothstep(0.14,0.79,_state_t)
	var bump:=smoothstep(0.0,0.115,_state_t)
	var side:=_retreat.x
	if _state_t>0.14: facing=-side
	global_position=contact+Vector2(side*(15*bump+310*u),-17*bump-411*u*u-32*u)
	$Rig.scale.x=facing
	$Rig.rotation=side*(0.24*sin(31*_state_t)*(1.0-u)-0.55*u)
	$Rig/Wings.animate(dt*2.2,false,0.0,1.0-bump)
	$Rig.position.y=$Rig/Wings.bob
	scale=Vector2.ONE*(1.0+sin(bump*PI)*0.09-0.65*u)
	modulate.a=1.0-smoothstep(0.5,0.97,u)
	queue_redraw()
	if _state_t>=0.79:
		state=State.AWAY
		hide()

func come_back(ppos:Vector2) -> void:
	# 从巡逻弧上远离玩家的一侧重新进场，避免旧帧的翼膜轨迹横扫全屏。
	reset_contact()
	var left:=ppos.x>(min_x+max_x)*0.5
	global_position=Vector2(min_x if left else max_x,cruise_y-55)
	facing=-1.0 if left else 1.0
	state=State.PATROL
	_state_t=0.0
	_cooldown=1.5
	_returning=0.36
	scale=Vector2.ONE
	$Rig.rotation=0.0
	modulate.a=0.0
	$Rush.pitch_scale=1.0
	show()
	queue_redraw()

func disengage() -> void:
	# 撞击已经结束，再次锁定前先收翅飞回高处，不把旧的俯冲带到复活点。
	contact=global_position
	state=State.RECOVER
	_state_t=0.0
	_cooldown=cooldown_time
	warn.hide()
	claw.hide()
	$Rush.stop()

func _test_contact()->void:
	if not is_instance_valid(_player) or not _present() or state==State.RECOIL or _returning>0.0:
		reset_contact()
		return
	var shape:=_player.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape==null or shape.disabled or not shape.shape is CapsuleShape2D:
		reset_contact()
		return
	var capsule:=shape.shape as CapsuleShape2D
	var relative:=shape.global_position-global_position
	var before:=_last_relative if _has_prior else relative
	_last_relative=relative
	_has_prior=true
	_contact.pose(global_position,body,$Rig/Wings)
	if _contact.touches(before,relative,capsule.radius,maxf(0,capsule.height*0.5-capsule.radius)):
		hit.emit()

const DIVE := 0.20
const IMPACT_TIME := 0.18
var facing := 1.0
var launch := Vector2.ZERO
var contact := Vector2.ZERO
var direction := Vector2.DOWN
var landed := false

func _draw() -> void:
	if state == State.LOCK:
		var angle := (_target-global_position).angle()
		for i in 2:
			var u := fposmod(_state_t*2.65+0.5*i,1.0)
			var r := 34+u*minf(92,global_position.distance_to(_target)*0.56)
			draw_arc(Vector2.ZERO,r,angle-0.42,angle+0.42,24,Color(1,0.92,0.66,1-u),2.1,true)
	if state == State.STRIKE:
		var k := clampf(_state_t/DIVE,0.0,1.0)
		var fade := 1.0-smoothstep(DIVE,DIVE+0.10,_state_t)
		for i in range(-1,2):
			var a := direction.orthogonal()*i*11.0
			var end := a-direction*minf(global_position.distance_to(launch),k*fade*(102-absf(i)*29))
			draw_line(a,end,Color(0.35,0.18,0.31,0.36*fade),4.0,true)
			draw_line(a,end,Color(1,0.83,0.58,0.68*fade),1.3,true)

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
	contact = global_position
	_state_t = 0.0
	_target = ppos + Vector2(0, -26)
	warn.visible = true
	warn.global_position = _target
	warn.set_phase(0.0, false)
	warn.modulate.a = 0.32


func _lock(delta: float, ppos: Vector2) -> void:
	# 锁定期间缓慢跟随，给玩家明确躲避时间
	_target = _target.lerp(ppos + Vector2(0, -26), clampf(delta * 2.0, 0.0, 1.0))
	global_position = contact + Vector2(facing*19,-46)*smoothstep(lock_duration-0.26,lock_duration,_state_t)
	warn.global_position = _target
	var k := clampf(_state_t / lock_duration, 0.0, 1.0)
	warn.set_phase(k, false)
	warn.modulate.a = 0.74 + 0.26 * k
	if _state_t >= lock_duration:
		state = State.STRIKE
		_state_t = 0.0
		warn.visible = false
		launch = global_position
		direction = launch.direction_to(_target)
		landed = false
		$Rush.play()

func _strike(_delta: float, _ppos: Vector2) -> void:
	var k := clampf(_state_t/DIVE,0,1)
	global_position = launch.lerp(_target,k*(0.2+0.8*k))
	if _state_t < DIVE: return
	if not landed:
		landed = true
		$Impact.play()
		claw.visible = true
	var t := _state_t-DIVE
	var u := clampf(t/IMPACT_TIME,0.0,1.0)
	global_position += direction*17*sin(u*PI) + Vector2(-facing*22,-35)*u*u
	claw.global_position = _target
	claw.set_phase(sqrt(u),true)
	claw.modulate.a = 1.0-u
	var cam := get_viewport().get_camera_2d()
	if cam:
		cam.offset = direction*sin(t*112)*4.0*(1.0-u)

func _recover(_delta: float) -> void:
	var u := clampf(_state_t/0.68,0.0,1.0)
	var end := Vector2(clampf(contact.x-facing*54,min_x,max_x),cruise_y)
	global_position = contact.lerp(end,1.0-pow(1.0-u,3.0)) + Vector2(0,-16*sin(u*PI))
	if u>=1.0:
		state = State.PATROL
		_state_t = 0.0
