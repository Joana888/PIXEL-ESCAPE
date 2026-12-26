extends CharacterBody2D
signal fell
signal jumped
signal glided

# 逻辑像素、秒。保持原有高跳可达的台阶高度，缩短起步和制动。
const RUN := 384.0
const GRAVITY := 3400.0
const FALL := GRAVITY * 1.8
const JUMP := 1110.0
const FLAP := 925.0
const RAPID_BOOST := 85.0
const COYOTE := 0.15
const BUFFER := 0.15
const BREAK_EASE := 0.18
const WIND_GRACE := 0.10
const APEX := 100.0
const FOOT := 15.0
const EDGE := 5.0
var _priority := 0.0
var _press_expiry: Array[float] = []
var _support: PhysicsBody2D
var _break_age := -1.0
var _landing_wait := false
var _wind_grace := 0.0
var resting := false
var _shadow_height := INF
var _shadow_x := 0.0
var _shadow_width := 0.0
var _surface_hit := KinematicCollision2D.new()
var _air_sound:=AudioStreamPlayer.new()
var _touch_sound:=AudioStreamPlayer.new()
var _ripple_pos:=Vector2.ZERO
var _ripple_age:=1.0
var _ripple_force:=0.0
var lamp_oil := 100.0
var gliding := false
var in_wind := false
var chain_jumps_left := 1
var _coyote := 0.0
var _cut := false
var _oil_boost := 0.0
var _land := 0.0
var _phase := 0.0
var _clock := 0.0
var _stride := 0.0
var _facing := -1.0
var _floor := false
var _kick := 0.0
var _reset := false
var _recoil_left := 0.0
var _recoil_side := 0.0
var _elbow_left := 0.0
var _elbow_axis := Vector2.ZERO
@onready var sprite: AnimatedSprite2D = $Sprite2D
@onready var glow: Sprite2D = $Glow
@onready var puff: CPUParticles2D = $Puff

var walk:=preload("res://scripts/soft_walk.gd").new()

func _ready():
	# 用短促的风声和低音量的触地声区分起跳与落地。
	_air_sound.stream=preload("res://assets/audio/rush.wav")
	_touch_sound.stream=preload("res://assets/audio/impact.wav")
	_touch_sound.pitch_scale=1.55
	add_child(_air_sound)
	add_child(_touch_sound)
	add_child(walk)
	GameInput.dress(walk.body,true)
	GameInput.dress(sprite)
	walk.visible=false
	add_to_group("player")
	sprite.pause()
	sprite.frame = 5

func reset_at(pos:Vector2):
	_recoil_left=0.0
	_elbow_left=0.0
	global_position=pos
	velocity=Vector2.ZERO
	_press_expiry.clear()
	_support=null
	_break_age=-1.0
	_landing_wait=false
	_wind_grace=0.0
	_coyote=COYOTE
	_shadow_height=INF
	_ripple_age=1.0
	_cut=false
	_land=0
	_kick=0
	_stride=0
	_oil_boost=0
	chain_jumps_left=1
	lamp_oil=100
	in_wind=false
	gliding=false
	_floor=false
	_reset=true

func add_light_boost(seconds:float):
	_oil_boost=maxf(_oil_boost,seconds)

func repel(side:float) -> void:
	_recoil_side=side
	_recoil_left=0.12

func elbow(axis:Vector2) -> void:
	_recoil_left=0.0
	_elbow_left=0.24
	_elbow_axis=axis
	if absf(axis.x)>0.12: _facing=signf(axis.x)

func _reaction(dt:float,grounded:bool) -> void:
	_elbow_left=maxf(0,_elbow_left-dt)
	if _recoil_left<=0.0: return
	# 额外位移按衰减曲线积分，总计至多 12 像素，不改横移速度、重力和二段跳。
	var before:=_recoil_left/0.12
	_recoil_left=maxf(0,_recoil_left-dt)
	var after:=_recoil_left/0.12
	var step:=Vector2(_recoil_side*12*(before*before-after*after),0)
	if grounded:
		# 胶囊体在台面边缘还能靠圆弧短暂停住。脚下失去平面就停止推力，避免沿角滑落。
		var beyond:=global_transform.translated(step+Vector2(_recoil_side*2,0))
		if not test_move(beyond,Vector2.DOWN*4,_surface_hit) or _surface_hit.get_normal().y> -0.995:
			return
	move_and_collide(step)

func _input(event:InputEvent) -> void:
	# 快速连按的两个独立按下沿分别保留。长按产生的系统重复按键不算下一跳。
	if not resting and event.is_action_pressed("jump",false):
		if _press_expiry.size()==2: _press_expiry.pop_front()
		_press_expiry.push_back(_clock+BUFFER)
	if event.is_action_pressed("move_right"): _priority=1.0
	if event.is_action_pressed("move_left"): _priority=-1.0

func _steer(dir:float, grounded:bool, dt:float) -> void:
	if dir==0:
		velocity.x=move_toward(velocity.x,0,dt*(10800.0 if grounded else 7300.0))
		return
	_facing=signf(dir)
	# 反打的第一步就改变方向，松手后在半个脚掌以内停下。
	if velocity.x*dir<=0:
		velocity.x=dir*(124.0 if grounded else 80.0)
	velocity.x=move_toward(velocity.x,dir*RUN,dt*(8200.0 if grounded else 6050.0))

func _leap(second:bool, wall:bool) -> void:
	if second:
		# 在风柱内或刚从风顶自然升出，先借风起跳，保留离风后的一次空中振翅。
		chain_jumps_left=1 if in_wind or _wind_grace>0.0 else 0
		_kick=0.18
	else:
		chain_jumps_left=1
		_kick=0
	_wind_grace=0.0
	# 两次按键很近时，振翅不能反过来压低刚起跳的上升速度。
	velocity.y=clampf(velocity.y-RAPID_BOOST,-JUMP-RAPID_BOOST,-FLAP) if second else -JUMP
	if wall: velocity.x=get_wall_normal().x*RUN
	_cut=true
	_press_expiry.pop_front()
	_break_age=-1.0
	_coyote=0
	_land=0
	puff.restart()
	_air_sound.pitch_scale=0.86 if second else 1.09
	_air_sound.volume_db=-13.0 if second else -17.0
	_air_sound.play(0.088)
	jumped.emit()

func _round_corner(dt:float,dir:float) -> void:
	# 本关为单向台，重点照顾脚尖将将够到平台的情况。仅在实际下穿台面
	# 的那一步、且玩家主动朝向台面时横移几像素，不吸附离开平台的玩家。
	if dir==0 or is_zero_approx(velocity.y): return
	var step:=velocity*dt
	if velocity.y>0:
		if test_move(global_transform,step,_surface_hit) and _surface_hit.get_normal().y< -0.7: return
		var ahead:=global_transform.translated(Vector2(EDGE*dir,0))
		if test_move(ahead,step,_surface_hit) and _surface_hit.get_normal().y< -0.7:
			position.x+=EDGE*dir
	elif test_move(global_transform,step,_surface_hit) and _surface_hit.get_normal().y>0.7:
		# 也支持日后关卡增加实心天花板。
		var offset:=Vector2(EDGE*dir,0)
		if not test_move(global_transform,offset) and not test_move(global_transform.translated(offset),step):
			position+=offset

func _landing_this_step(dt:float) -> bool:
	# 只有本步确实会撞到脚下台面，才给落地起跳优先权。擦边错过时最多等一步。
	if velocity.y<=0.0 or in_wind: return false
	var step:=Vector2(velocity.x,minf(velocity.y+FALL*dt,1200.0))*dt
	if lamp_oil>0 and Input.is_action_pressed("glide"):
		step.y=minf(step.y,138.0*dt)
	return test_move(global_transform,step,_surface_hit) and _surface_hit.get_normal().y< -0.7

func _track_support(was_grounded:bool) -> void:
	if _floor:
		_break_age=-1.0
		for i in get_slide_collision_count():
			var hit:=get_slide_collision(i)
			if hit.get_normal().y>= -0.7: continue
			var body:=hit.get_collider() as PhysicsBody2D
			if body and (body!=_support or not was_grounded) and body.has_method("on_stood"):
				body.on_stood(self)
			_support=body
			break
		return
	# 只认刚刚失去的脚下平台。主动起跳已经清空 _coyote，身后碎裂不能补跳。
	if was_grounded and _coyote>0.0 and is_instance_valid(_support):
		if _support.has_method("has_crumbled") and _support.has_crumbled():
			_break_age=0.0
	_support=null

func _physics_process(dt:float):
	var grounded := is_on_floor() and not _reset
	_reset=false
	var dir := Input.get_axis("move_left","move_right")
	if dir==0 and Input.is_action_pressed("move_left") and Input.is_action_pressed("move_right"):
		dir=_priority
	var held := Input.is_action_pressed("jump")
	if resting: dir=0.0
	_clock+=dt
	_ripple_age+=dt
	_land=maxf(0,_land-dt)
	_kick=maxf(0,_kick-dt)
	# 每次按下独立计时。没有跳跃次数时，两次预输入都可保留到落地。
	while not _press_expiry.is_empty() and _press_expiry[0]<_clock-0.00001:
		_press_expiry.pop_front()
	_coyote=COYOTE if grounded else maxf(0,_coyote-dt)
	_wind_grace=maxf(0.0,_wind_grace-dt)
	if grounded:
		_wind_grace=0.0
	elif in_wind and velocity.y>=-330:
		_break_age=-1.0
		_wind_grace=WIND_GRACE
	if grounded or in_wind: chain_jumps_left=1
	_steer(dir,grounded,dt)
	var wall := not grounded and is_on_wall_only() and absf(get_wall_normal().x)>0.95
	if wall and velocity.y>120: velocity.y=120
	var waited:=_landing_wait
	_landing_wait=false
	if not _press_expiry.is_empty() and not resting:
		if _coyote>0 or _break_age>=0.0 or wall:
			_leap(false,wall)
			# 两次有效输入一起等到落地时，第二次最早要到下一物理步才能执行。
			if not _press_expiry.is_empty():
				_press_expiry[0]=maxf(_press_expiry[0],_clock+dt)
		elif chain_jumps_left>0:
			if not waited and _landing_this_step(dt):
				_landing_wait=true
			else:
				_leap(true,false)
	if _cut and not held and velocity.y<0:
		# 二段跳轻点也有足够的抬升，按住的高度和地面小跳保持原手感。
		velocity.y=velocity.y*0.74 if _kick>0.0 else maxf(velocity.y*0.52,-535.0)
		_cut=false
	var old_glide := gliding
	gliding=false
	if in_wind and not grounded and velocity.y> -330:
		velocity.y=move_toward(velocity.y,-265.0,3600*dt)
	else:
		var g:=GRAVITY if velocity.y<0 else FALL
		# 碎台后短暂减缓下坠。即使过了缓降时间，未使用的起跳依旧保留。
		if _break_age>=0.0:
			g*=lerpf(0.15,1.0,minf(_break_age/BREAK_EASE,1.0))
			_break_age+=dt
		if _cut and held and absf(velocity.y)<APEX: g*=0.5
		velocity.y=minf(velocity.y+g*dt,1200.0)
	if not resting and not grounded and not in_wind and velocity.y>0 and lamp_oil>0 and Input.is_action_pressed("glide"):
		velocity.y=minf(velocity.y,138)
		lamp_oil=maxf(0,lamp_oil-32*dt)
		gliding=true
		if not old_glide: glided.emit()
	_oil_boost=maxf(0,_oil_boost-dt)
	if grounded or _oil_boost>0:lamp_oil=minf(100,lamp_oil+60*dt)
	var speed:=velocity.y
	_reaction(dt,grounded)
	if not grounded: _round_corner(dt,dir)
	move_and_slide()
	if position.x<34 or position.x>2366:
		position.x=clampf(position.x,34,2366)
		velocity.x=0
	if position.y>515:
		fell.emit()
		return
	_floor=is_on_floor()
	_track_support(grounded)
	if _floor:
		_cut=false
		chain_jumps_left=1
	if _floor and not grounded:
		_land=0.115*clampf(speed/700,0.2,1)
		if speed>390.0 and _clock>0.14:
			puff.restart()
			_ripple_age=0.0
			_ripple_pos=global_position+Vector2.DOWN*FOOT
			_ripple_force=clampf(speed/1150.0,0.38,1.0)
			_touch_sound.volume_db=-30.0+10.0*_ripple_force
			_touch_sound.play()
	_update_shadow()
	_pose(dt)

func _update_shadow() -> void:
	_shadow_height=INF
	if _floor or velocity.y<0: return
	if not test_move(global_transform,Vector2.DOWN*106.0,_surface_hit): return
	if _surface_hit.get_normal().y> -0.65: return
	var platform:=_surface_hit.get_collider() as PhysicsBody2D
	if not platform: return
	var cs:=platform.get_node_or_null("CollisionShape2D") as CollisionShape2D
	if not cs or not cs.shape is RectangleShape2D: return
	_shadow_height=_surface_hit.get_travel().y
	var half:float=cs.shape.size.x*0.5
	var center:=cs.global_position.x-global_position.x
	var left:=maxf(-19.0,center-half)
	var right:=minf(19.0,center+half)
	_shadow_width=maxf(0.0,(right-left)*0.5)
	_shadow_x=(right+left)*0.5


func _pose(dt:float):
	var squash:=_land/0.115
	_stride=absf(velocity.x)/RUN if _floor else 0.0
	_phase+=absf(velocity.x)*dt*TAU/51.0
	var bob:=0.95*absf(sin(_phase))*_stride if _floor else 0.0
	if _floor:
		sprite.pause()
		sprite.frame=5 if _stride>0.1 or sin(_clock*3)<0.94 else 4
	elif _kick>0 or gliding or in_wind:
		sprite.play("fly")
		sprite.speed_scale=2.0 if _kick>0 else 0.64
	else:
		sprite.pause()
		sprite.frame=4 if velocity.y<0 else 2
	sprite.flip_h=_facing>0
	var tilt:=0.012*_stride if _floor else clampf(velocity.y/5700,-0.15,0.14)
	sprite.rotation=lerpf(sprite.rotation,_facing*tilt,1-exp(-dt*26))
	sprite.scale=Vector2(0.22*(1+squash*0.12),0.22*(1-squash*0.18))
	sprite.position=Vector2(-_facing*3,-21.0+4*squash-bob+sin(_clock*4)*0.7)
	glow.position=sprite.position
	glow.modulate.a=0.38+_kick*2
	sprite.visible=not _floor
	walk.visible=_floor
	if _floor:walk.pose(_phase,_stride,_facing,squash,_clock)
	walk.rotation=0.0
	if _elbow_left>0 or _recoil_left>0:
		var rig:Node2D=walk if _floor else sprite
		rig.rotation=0.0 if _floor else _facing*tilt
		if _elbow_left>0:
			var t:=1.0-_elbow_left/0.24
			var lunge:=smoothstep(0,0.24,t)*(1.0-smoothstep(0.24,1,t))
			rig.position+=_elbow_axis*12*lunge-Vector2(0,3*lunge)
			rig.rotation+=0.28*_facing*lunge
			rig.scale*=Vector2(1.0+0.13*lunge,1.0-0.12*lunge)
		else:
			var t:=sin(_recoil_left/0.12*PI)
			rig.rotation+=_recoil_side*0.14*t
			rig.position.y-=4*t
		glow.position=rig.position if not _floor else rig.position-Vector2(0,34)
	queue_redraw()

func _draw():
	if _ripple_age<0.24:
		var u:=_ripple_age/0.24
		var p:=_ripple_pos-global_position
		for i in 9:
			var a:float=PI*(i+0.14)/8.3
			var offset:=Vector2(cos(a)*(12+u*25),-sin(a)*(11+6*(i%3))*u*(2-u))
			draw_circle(p+offset*_ripple_force,1.5*(1.0-u),Color(1.0,0.96,0.75,1-u),true,-1,true)
		draw_set_transform(p,0,Vector2(1,0.1))
		var radius:float=(9+25*(2-u)*u)*_ripple_force
		draw_circle(Vector2.ZERO,radius,Color(1.0,0.92,0.69,0.44*(1-u)),true,-1,true)
	if _floor:
		draw_set_transform(Vector2(-3*_facing,15),0,Vector2(1,0.082))
		draw_circle(Vector2.ZERO,22,Color("37172e44"))
	elif _shadow_height<106.0 and _shadow_width>0.5:
		var proximity:=1.0-_shadow_height/106.0
		draw_set_transform(Vector2(_shadow_x,FOOT+_shadow_height),0,Vector2(1,0.09))
		draw_circle(Vector2.ZERO,_shadow_width,Color(0.22,0.07,0.16,0.24*proximity))
