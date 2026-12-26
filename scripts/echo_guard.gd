extends Node2D
## 五关共用。资格从达标起保持到离开本关。所有倒计时跟随游戏暂停。
const REACH := 108.0
const BUFFER := 0.12
const COUNTER := 0.36
const AWAY := 10.0
const GLOW := preload("res://assets/props/glow.png")

@onready var level = get_parent()
@onready var bat = level.bat
@onready var moth = level.player

var needed := 0
var unlocked := false
var away_left := 0.0
var counter_left := 0.0
var unlock_left := 0.0
var _pending := 0.0
var _safe := 0.0
var _strike := 0.0
var _hit := Vector2.ZERO
var _direction := Vector2.RIGHT
var _sound := AudioStreamPlayer.new()

func _ready() -> void:
	needed=ceili(level.target_count*2.0/3.0)
	z_index=18
	add_child(_sound)
	_sound.stream=preload("res://assets/audio/impact.wav")

func check_echoes() -> void:
	if not unlocked and level.collected>=needed:
		unlocked=true
		unlock_left=3.5
		queue_redraw()

func _center() -> Vector2:
	return moth.global_position-Vector2(0,10)

func _active() -> bool:
	return unlocked and not level.lit and not level.impact.active and away_left<=0.0 and bat.can_be_struck()

func in_reach() -> bool:
	if not _active(): return false
	# 翅尖擦过绒灯也算近身。弹开后的短窗口只对这次接触有效。
	return counter_left>0.0 or _center().distance_squared_to(bat.global_position)<=REACH*REACH

func _unhandled_input(e:InputEvent) -> void:
	if not (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed): return
	if not _active() or get_tree().paused: return
	_pending=BUFFER
	if in_reach(): _strike_bat()
	get_viewport().set_input_as_handled()

func on_contact() -> void:
	if not _active(): return
	# 碰撞使用扫过的翼膜，可能从圆形攻击范围外先撞到。先结算已经按下的左键。
	if _pending>0.0:
		_strike_bat()
		return
	if _safe>0.0: return
	counter_left=COUNTER
	_safe=0.87
	var side:=signf(_center().x-bat.global_position.x)
	if side==0.0: side=-moth._facing
	moth.repel(side)
	bat.deflect(-side,COUNTER)
	_sound.volume_db=-15.0
	_sound.pitch_scale=1.65
	_sound.play()
	queue_redraw()

func _strike_bat() -> void:
	_pending=0.0
	counter_left=0.0
	_safe=0.0
	away_left=AWAY
	_strike=0.44
	var origin:=_center()
	_direction=origin.direction_to(bat.global_position)
	if _direction==Vector2.ZERO: _direction=Vector2(moth._facing,0)
	_hit=origin+_direction*clampf(origin.distance_to(bat.global_position)*0.58,24,71)
	moth.elbow(_direction)
	bat.frighten(_direction)
	_sound.volume_db=-5.0
	_sound.pitch_scale=1.18
	_sound.play()
	queue_redraw()

func reset_contact() -> void:
	_pending=0.0
	counter_left=0.0
	_safe=0.0
	_strike=0.0
	if bat.state==bat.State.RECOIL: bat.disengage()
	queue_redraw()

func _physics_process(dt:float) -> void:
	if level.lit: return
	if not unlocked:
		check_echoes()
		return
	unlock_left=maxf(0,unlock_left-dt)
	if bat.is_diving():
		_pending=0.0
		counter_left=0.0
	_safe=maxf(0,_safe-dt)
	counter_left=maxf(0,counter_left-dt)
	_strike=maxf(0,_strike-dt)
	if away_left>0.0:
		away_left=maxf(0,away_left-dt)
		if away_left<0.00001:
			away_left=0.0
			bat.come_back(_center())
	elif _pending>0.0:
		if in_reach(): _strike_bat()
		else: _pending=maxf(0,_pending-dt)
	queue_redraw()

func _process(_dt:float) -> void:
	# 只在可肘击时消耗预输入，俯冲开始后不能补发。
	if _pending>0.0 and in_reach(): _strike_bat()

func _spark(p:Vector2,r:float,c:Color) -> void:
	if r<0.5 or c.a<0.02: return
	var pts:=PackedVector2Array()
	for i in 8:
		pts.append(p+Vector2(0,r if i%2==0 else r*0.28).rotated(i*PI/4.0))
	draw_colored_polygon(pts,c)

func _foreleg(p:Vector2,elapsed:float) -> void:
	# 前足收向胸前，用弯曲的关节先接触蝙蝠。与绒灯身体的前探同步。
	if elapsed>=0.22: return
	var k:=smoothstep(0,0.055,elapsed)*(1.0-smoothstep(0.075,0.22,elapsed))
	if k<0.04: return
	var dir:=_direction
	var down:=Vector2(-dir.y,dir.x)*(1.0 if dir.x>=0 else -1.0)
	var shoulder:=p+dir*(9+9*k)+down*8
	var elbow:=shoulder+dir*(8+12*k)+down*(7-9*k)
	var tip:=elbow-dir*(6+3*k)-down*(8+2*k)
	var bend:=PackedVector2Array([shoulder,elbow,tip])
	for i in 3:
		var width:=9.0-i*1.9
		var col:=Color(["af7770","e7bfa9","fff0d6"][i],k)
		draw_line(shoulder,elbow,col,width,true)
		draw_line(elbow,tip,col,width,true)
		for point in bend: draw_circle(point,width*0.5,col,true,-1,true)
	draw_line(elbow-down*2,tip-down*2,Color(1,1,0.94,k),1.8,true)

func _draw() -> void:
	if not unlocked or level.lit or level.impact.active: return
	var p:=_center()
	if unlock_left>2.72 or counter_left>0:
		var u:float=1.0-counter_left/COUNTER if counter_left>0 else (3.5-unlock_left)/0.78
		var k:=1.0-u
		var radius:=33.0+24*u
		draw_circle(p,radius,Color(1,0.79,0.35,k*0.15))
		draw_arc(p,radius,0,TAU,72,Color(1,0.92,0.62,k),1.8,true)
		for i in 10:
			var offset:=Vector2.from_angle(i*TAU/10.0+u*0.38)
			_spark(p+offset*(radius+12*u),4.5*k,Color(1,0.92,0.63,k))
	if _strike>0:
		var u:=1.0-_strike/0.44
		var k:=1.0-u
		var c:=_hit
		var a:=_direction.angle()
		draw_texture_rect(GLOW,Rect2(c-Vector2.ONE*78,Vector2.ONE*156),false,Color(1.0,0.74,0.25,0.95*k))
		for i in 2:
			var radius:=28.0+u*38.0+i*8.0
			var angle:=a+0.5*u
			draw_arc(c-_direction*23,radius,angle-1.3+u*0.9,angle+0.98,32,Color(1,0.66,0.24,k*0.9),k*6.0+0.1,true)
			draw_arc(c-_direction*23,radius,angle-1.14+u*0.9,angle+0.94,32,Color(1,0.98,0.78,k),k*2.8+0.1,true)
		for i in 12:
			var axis:=Vector2.from_angle(a+i*2.4)
			var at:=c+axis*((19+(i*19)%45)*sqrt(u)+6)
			draw_line(at,at+axis*11*k,Color(1,0.85,0.49,k),1.7,true)
			_spark(at,(3.8+i%4)*k,Color(1,0.98,0.82,k))
		_spark(c,23*k*k,Color(1,0.99,0.92,k))
		_foreleg(p,0.44-_strike)
