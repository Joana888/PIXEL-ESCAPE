extends Node2D
## 蚀月钟楼。单独的空战场景，跳跃与平台的按键和物理不受影响。
enum Mode { GUIDE, DUEL, CHANGE, LOST, DAWN, CONTACT }
enum Pattern { FAN, ROSETTE, NEEDLES, GATE, DIVE, SPIRAL }
const PHASE_HP := [112, 132, 152]
const NAMES := ["初鸣", "回旋", "月蚀"]
const CYCLES := [
	[Pattern.FAN, Pattern.GATE, Pattern.ROSETTE, Pattern.NEEDLES, Pattern.FAN, Pattern.ROSETTE],
	[Pattern.SPIRAL, Pattern.FAN, Pattern.GATE, Pattern.ROSETTE, Pattern.DIVE, Pattern.NEEDLES],
	[Pattern.DIVE, Pattern.SPIRAL, Pattern.ROSETTE, Pattern.GATE, Pattern.FAN, Pattern.NEEDLES, Pattern.ROSETTE]
]
const MAX_HEARTS := 5
const DASH_CD := 1.25
const HERO_RADIUS := 5.0
const STAGE := Rect2(34, 73, 888, 431)
const DIVE_START := 0.90
const DIVE_TURN := 1.32
const DIVE_END := 2.51
const BAT_HOME := Vector2(755, 271)
const HERO_HOME := Vector2(160, 282)
const CHIME := preload("res://assets/audio/chime.wav")
const WIND := preload("res://assets/audio/rush.wav")
const TAP := preload("res://assets/audio/impact.wav")
const SOFT := preload("res://assets/audio/soft.wav")
const WIN := preload("res://assets/audio/fanfare.wav")
const BOSS := preload("res://scripts/eclipse_bat.gd")
const ART := preload("res://scripts/boss_art.gd")
const UI := preload("res://scripts/boss_hud.gd")
const ENDING := preload("res://scripts/epilogue.gd")
# 仅供编辑器单独运行 ending.tscn 预览结尾，正常关卡默认关闭。
@export var preview_ending := false

class Shot:
	var pos: Vector2
	var vel: Vector2
	var size: float
	var kind: int
	var life := 0.0
	var grazed := false
	# 弹墙缺口边缘的两颗弹，箭头始终朝向可穿过的一侧。
	var opening := 0
	func _init(at: Vector2, v: Vector2, radius: float, style: int):
		pos=at
		vel=v
		size=radius
		kind=style

var mode := Mode.GUIDE
var phase := 1
var hp: int = PHASE_HP[0]
var hearts := MAX_HEARTS
var healed := false
var age := 0.0
var clock := 0.0
var elapsed := 0.0
var hero := HERO_HOME
var boss := BAT_HOME
var direction := Vector2.UP
var dash_vector := Vector2.ZERO
var velocity := Vector2.ZERO
var safe := 0.0
var dash := 0.0
var dash_wait := 0.0
var charge := 0.0
var blast_age := 2.0
var blast_at := Vector2.ZERO
var grazes := 0
var strikes := 0
var fire_wait := 0.0
var flash := 0.0
var hit_age := 2.0
var attack := -1
var cycle := 0
var move_age := 0.0
var move_end := 0.0
var pulse := 0
var origin := Vector2.ZERO
var aim := Vector2.ZERO
var return_control := Vector2.ZERO
var return_finish := Vector2.ZERO
var gate_y := 0.0
var gate_gap := 0.0
var gate_return := 0.0
const GATE_FIRST := 0.80
const GATE_SECOND := 1.72
var enemy: Array[Shot]=[]
var friendly: Array[Shot]=[]
var bat := BOSS.new()
var art := ART.new()
var hud := UI.new()
var ending: ENDING
var impact := preload("res://scripts/bat_impact.gd").new()
var struck_bat := false
var _players: Array[AudioStreamPlayer]=[]
var _voice := 0
var _dash_pressed := false
var _flash_pressed := false

func _ready() -> void:
	var bg: Sprite2D = $Backdrop
	bg.scale=Vector2.ONE*maxf(974.0/bg.texture.get_width(),554.0/bg.texture.get_height())
	bg.modulate=Color(0.80,0.78,0.88)
	for binding in [["fly_l",[KEY_A,KEY_LEFT]],["fly_r",[KEY_D,KEY_RIGHT]],["fly_u",[KEY_W,KEY_UP]],["fly_d",[KEY_S,KEY_DOWN]],["light_shot",[KEY_J]],["burst",[KEY_K]],["flick",[KEY_SPACE]],["focus",[KEY_SHIFT]]]:
		var action: StringName = binding[0]
		if InputMap.has_action(action): continue
		InputMap.add_action(action)
		for code in binding[1]:
			var key := InputEventKey.new()
			key.physical_keycode=code
			InputMap.action_add_event(action,key)
	for i in 10:
		var v:=AudioStreamPlayer.new()
		v.volume_db=-16
		_players.append(v)
		add_child(v)
	add_child(bat)
	bat.position=boss
	bat.z_index=1
	add_child(art)
	add_child(hud)
	hud.z_index=8
	add_child(impact)
	if preview_ending:
		phase=3
		mode=Mode.DUEL
		_damage(hp)
		return
	sound(SOFT,-5.0,0.78)

func sound(clip: AudioStream, db: float, pitch:=1.0) -> void:
	var v:=_players[_voice]
	_voice=(_voice+1)%_players.size()
	v.stream=clip
	v.volume_db=db
	v.pitch_scale=pitch
	v.play()

func _unhandled_input(e:InputEvent) -> void:
	if get_tree().paused: return
	if mode==Mode.DAWN:
		ending.handle(e)
		return
	var confirm:=e.is_action_pressed("ui_accept") or e.is_action_pressed("start")
	var click:bool=e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed
	if e.is_action_pressed("restart"):
		get_tree().reload_current_scene()
		return
	if mode==Mode.GUIDE and age>0.20 and (confirm or click or e.is_action_pressed("light_shot")):
		mode=Mode.DUEL
		age=0
		safe=1.0
		move_end=0.7
		sound(CHIME,-9.0)
	elif mode==Mode.LOST and age>0.45 and (confirm or click):
		get_tree().reload_current_scene()
	elif mode==Mode.DUEL or mode==Mode.CHANGE:
		if e.is_action_pressed("flick"): _dash_pressed=true
		if e.is_action_pressed("burst"): _flash_pressed=true

func _pose_bat(dt:float) -> void:
	clock+=dt
	var warning:=0.0
	var dive:=0.0
	if mode==Mode.DUEL:
		if attack==Pattern.DIVE:
			warning=smoothstep(0,0.85,move_age)*(1.0-smoothstep(0.88,1.04,move_age))
			dive=smoothstep(0.88,1.0,move_age)*(1.0-smoothstep(1.28,1.6,move_age))
		elif attack==Pattern.GATE:
			var beat_time:=move_age-(GATE_SECOND-GATE_FIRST if phase>1 and move_age>0.91 else 0.0)
			warning=smoothstep(0,0.69,beat_time)*(1.0-smoothstep(0.69,0.89,beat_time))
		elif attack==Pattern.NEEDLES:
			warning=smoothstep(0,0.47,move_age)*(1.0-smoothstep(0.47,0.78,move_age))
	if mode==Mode.CHANGE: warning=sin(PI*clampf(age/1.65,0,1))
	bat.position=boss
	bat.pose(dt,phase,warning,dive,flash,0.0)
	$Backdrop.position=Vector2(480,270)+(Vector2(480,270)-hero)*0.011

func _physics_process(dt:float) -> void:
	age+=dt
	if mode==Mode.CONTACT:
		art.moth.modulate.a=impact.advance(dt)
		if not impact.active:
			mode=Mode.LOST
			age=0
		return
	flash=maxf(0.0,flash-dt*11.0)
	hit_age+=dt
	blast_age+=dt
	if mode==Mode.GUIDE:
		hero=HERO_HOME+Vector2(12,9*sin(age*2.0))
		boss=BAT_HOME+Vector2(25,12*sin(age*1.6))
		_pose_bat(dt)
		return
	if mode==Mode.LOST: return
	if mode==Mode.DAWN:
		ending.advance(dt)
		return
	var before:=hero-boss
	_fly(dt)
	if mode==Mode.CHANGE:
		_flash_pressed=false
		boss=boss.lerp(BAT_HOME,1-exp(-dt*4.0))
		# 转阶段收招期间逐渐分开，避免重开判定时双方已经重叠。
		var gap:=155.0*smoothstep(0.6,1.52,age)
		var offset:=hero-boss
		if offset.length_squared()<gap*gap:
			var away:=offset.normalized() if offset.length_squared()>0.01 else Vector2.LEFT
			hero=(boss+away*gap).clamp(STAGE.position,STAGE.end)
		_pose_bat(dt)
		if age>=1.65:
			age=0
			mode=Mode.DUEL
			attack=-1
			cycle=0
			move_age=0.0
			move_end=0.35
		return
	elapsed+=dt
	_attack(dt)
	# 同一物理步依次更新动作、接触和射击。冲刺、清弹和受击保护只挡敌弹。
	_pose_bat(dt)
	if bat.touches_moth(before,hero-boss):
		_contact_loss()
		return
	_burst()
	if mode!=Mode.DUEL:return
	_fire(dt)
	if mode!=Mode.DUEL:return
	_collisions(dt)

func _fly(dt:float) -> void:
	dash_wait=maxf(0.0,dash_wait-dt)
	dash=maxf(0.0,dash-dt)
	safe=maxf(0.0,safe-dt)
	var input:=Input.get_vector("fly_l","fly_r","fly_u","fly_d")
	if input.length_squared()>0.0: direction=input.normalized()
	if _dash_pressed and dash_wait<=0.0:
		dash=0.145
		dash_wait=DASH_CD
		dash_vector=direction
		safe=maxf(safe,0.265)
		sound(WIND,-11,1.48)
		art.scatter(hero,9,Color("86efff"))
	_dash_pressed=false
	if dash>0.0:
		velocity=dash_vector*815.0
	else:
		var speed:=138.0 if Input.is_action_pressed("focus") else 320.0
		velocity=velocity.move_toward(input*speed,dt*10500.0)
	hero=(hero+velocity*dt).clamp(STAGE.position,STAGE.end)

func _burst() -> void:
	if _flash_pressed and charge>=100.0 and mode==Mode.DUEL:
		blast_at=hero
		blast_age=0.0
		safe=maxf(safe,1.0)
		charge=0
		_clear_field()
		sound(WIN,-8.0,1.33)
		_damage(13)
	_flash_pressed=false

func _energy(n:float) -> void:
	if charge>=100.0:return
	charge=minf(100.0,charge+n)
	if charge>=100.0:sound(CHIME,-9,1.47)

func _fire(dt:float) -> void:
	fire_wait-=dt
	var firing:=Input.is_action_pressed("light_shot") or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if firing and fire_wait<=0.0:
		fire_wait=0.104
		var ray:=hero.direction_to(boss)
		friendly.append(Shot.new(hero+ray*18,ray*835,4,0))
		sound(WIND,-26.5,2.2)
	for i in range(friendly.size()-1,-1,-1):
		var q:=friendly[i]
		q.life+=dt
		q.vel=q.vel.lerp(q.pos.direction_to(boss)*835,1-exp(-dt*4.2)).normalized()*835.0
		q.pos+=q.vel*dt
		if ((q.pos-boss)/Vector2(60,38)).length_squared()<1.0:
			friendly.remove_at(i)
			art.scatter(q.pos,4,Color("ffe9a0"))
			if strikes%4==0:sound(TAP,-22,1.78)
			strikes+=1
			_energy(1.52)
			_damage(1)
			if mode!=Mode.DUEL:return
		elif q.life>1.38 or not Rect2(-30,-30,1020,600).has_point(q.pos):
			friendly.remove_at(i)

func _clear_field() -> void:
	for q in enemy:
		art.scatter(q.pos,2,Color("ffd899"))
	enemy.clear()

func _damage(n:int) -> void:
	hp=maxi(0,hp-n)
	flash=1.0 if n>1 else 0.66
	if hp>0:return
	_clear_field()
	friendly.clear()
	art.scatter(boss,38,Color("ffdd93"))
	age=0.0
	attack=-1
	if phase==3:
		mode=Mode.DAWN
		dash=0.0
		dash_wait=0.0
		safe=0.0
		velocity=Vector2.ZERO
		art.marks.clear()
		hud.hide()
		ending=ENDING.new()
		add_child(ending)
		sound(WIN,-3.0)
		return
	phase+=1
	hp=PHASE_HP[phase-1]
	healed=hearts<MAX_HEARTS
	hearts=mini(MAX_HEARTS,hearts+1)
	mode=Mode.CHANGE
	safe=2.3
	dash_wait=0.0
	sound(SOFT,-3,1.12)

func _hurt() -> void:
	if safe>0 or mode!=Mode.DUEL:return
	hearts-=1
	safe=1.32
	hit_age=0.0
	art.scatter(hero,16,Color("ff8197"))
	sound(TAP,-6,0.84)
	if hearts<=0:
		mode=Mode.LOST
		age=0.0
		GameInput.deaths+=1
		sound(SOFT,-5,0.69)

func _contact_loss() -> void:
	struck_bat=true
	mode=Mode.CONTACT
	age=0.0
	hearts=0
	safe=0.0
	dash=0.0
	_dash_pressed=false
	_flash_pressed=false
	GameInput.deaths+=1
	art.moth.modulate.a=1.0
	art.marks.clear()
	impact.start(hero)

func _collisions(dt:float) -> void:
	for i in range(enemy.size()-1,-1,-1):
		var q:=enemy[i]
		q.life+=dt
		q.pos+=q.vel*dt
		if not Rect2(-44,-44,1048,628).has_point(q.pos) or q.life>8.0:
			enemy.remove_at(i)
			continue
		var d:=q.pos.distance_squared_to(hero)
		var r:=q.size+HERO_RADIUS
		if d<r*r:
			enemy.remove_at(i)
			_hurt()
			if mode==Mode.LOST:return
		elif not q.grazed and d<(r+16)*(r+16) and safe<=0.0:
			q.grazed=true
			grazes+=1
			_energy(2.6)
			art.scatter(q.pos,3,Color("adf4ff"))

func _start_pattern() -> void:
	attack=CYCLES[phase-1][cycle%CYCLES[phase-1].size()]
	cycle+=1
	pulse=0
	move_age=0.0
	origin=boss
	aim=hero
	match attack:
		Pattern.FAN: move_end=1.92-0.12*phase
		Pattern.ROSETTE: move_end=2.35-0.14*phase
		Pattern.NEEDLES:
			move_end=2.08
			sound(WIND,-12,0.78)
		Pattern.GATE:
			gate_y=clampf(hero.y+(111 if hero.y<275 else -111),127,452)
			gate_gap=73.0-8*phase
			# 两个缺口提前锁定，第二面固定向场地中部错开，穿过第一面后不再追人。
			gate_return=gate_y+(1.0 if gate_y<288.0 else -1.0)*(94 if phase==2 else 112)
			move_end=2.55 if phase==1 else 2.94
			sound(SOFT,-8,0.85)
		Pattern.DIVE:
			aim=Vector2(61,clampf(hero.y,95,468))
			origin=Vector2(765,aim.y)
			# 蓄力时一次锁定去程、转弯和终点。终点和恢复巡航时的位置无缝衔接。
			return_control=Vector2(355,32 if aim.y>270 else 522)
			return_finish=_orbit(age+DIVE_END)
			move_end=DIVE_END+0.01
			sound(WIND,-5,0.64)
		Pattern.SPIRAL: move_end=2.78

func _spread(center:float,step:float,count:int,speed:float,r:float,style:int) -> void:
	for i in count:
		var a:=center+(i-float(count-1)*0.5)*step
		var v:=Vector2.from_angle(a)
		enemy.append(Shot.new(boss+v*18,v*speed,r,style))

func _gate_row(center:float, second:bool) -> void:
	var speed:=224.0 if phase==1 else (263.0 if phase==2 else 281.0)
	for j in 24:
		var y:=56.0+j*21
		var gap:=absf(y-center)
		if gap<gate_gap:continue
		var bead:=Shot.new(Vector2(975,y),Vector2(-speed,0),7.0,4 if second else 3)
		if gap<gate_gap+21:
			bead.opening=1 if y<center else -1
		enemy.append(bead)
	sound(TAP,-10,0.92 if second else 0.71)

func _orbit(at:float) -> Vector2:
	return BAT_HOME+Vector2(51*cos(at*1.04),111*sin(at*(0.91+0.13*phase)))

# 同一个二次贝塞尔函数同时供预警、实际位移和碰撞使用。
func return_point(u:float) -> Vector2:
	return aim.lerp(return_control,u).lerp(return_control.lerp(return_finish,u),u)

func return_progress() -> float:
	return smoothstep(DIVE_TURN,DIVE_END,move_age)

func _attack(dt:float) -> void:
	move_age+=dt
	if move_age>=move_end:_start_pattern()
	var t:=move_age
	var speed:=151.0+phase*20.0
	var target:=_orbit(age)
	if attack==Pattern.DIVE:
		if t<DIVE_START:boss=boss.lerp(origin,1-exp(-dt*12.0))
		elif t<DIVE_TURN:
			if pulse==0:
				sound(WIND,-4,1.25)
				pulse=1
			boss=origin.lerp(aim,smoothstep(DIVE_START,DIVE_TURN,t))
		else:
			boss=return_point(return_progress())
			if pulse==1:
				_spread(0,0.28,7,155,5.4,0)
				sound(WIND,-10,0.91)
				pulse=2
		return
	if attack!=Pattern.NEEDLES or t>1.0:
		boss=boss.lerp(target,1-exp(-dt*4.2))
	match attack:
		Pattern.FAN:
			# 初鸣先学两扇追踪。后两阶段加一扇紫色交错弹，锁定上一发的目标且正中留空。
			if pulse<(2 if phase==1 else 3) and t>=0.19+(0.66 if phase==1 else 0.56)*pulse:
				var pitch:=0.220-0.015*phase
				if pulse<2:
					aim=hero
					_spread((aim-boss).angle(),pitch,5+phase*2,speed+15,6.3,0)
				else:
					_spread((aim-boss).angle(),pitch,2+phase*2,speed+21,5.5,1)
				pulse+=1
				sound(WIND,-14,0.94 if pulse<3 else 1.15)
		Pattern.ROSETTE:
			if pulse<2 and t>=0.28+pulse*0.38:
				var n:=14+phase*4
				_spread(PI+PI*pulse/n,TAU/n,n,speed-14*pulse,5.5,1)
				pulse+=1
				sound(SOFT,-12,1.42)
		Pattern.NEEDLES:
			if t<0.33:aim=hero
			if pulse<3 and t>0.60+0.23*pulse:
				_spread((aim-boss).angle(),0.111,3+2*int(phase==3),speed+116+pulse*12,5.5,2)
				pulse+=1
				sound(WIND,-13,1.68)
		Pattern.GATE:
			if pulse==0 and t>=GATE_FIRST:
				_gate_row(gate_y,false)
				pulse=1
			elif phase>1 and pulse==1 and t>=GATE_SECOND:
				_gate_row(gate_return,true)
				pulse=2
		Pattern.SPIRAL:
			# 无额外追踪。加快内圈几束，和慢速花瓣产生先后到达的两层弹隙。
			if pulse<14+phase*2 and t>=0.15+pulse*0.110:
				var n:=phase+1
				_spread(PI+0.264*pulse,TAU/n,n,speed-24.0,5.4,1)
				if pulse%6==3:
					_spread((aim-boss).angle(),0.177,3,speed+26,5.0,0)
				if pulse%4==0:sound(WIND,-17,1.15)
				pulse+=1
