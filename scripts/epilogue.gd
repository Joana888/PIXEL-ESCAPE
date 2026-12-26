extends Node2D
## 钟楼尾声。使用战斗结束时的实际位置和装扮；等待点击时没有倒计时。
enum Step { SHRINK, SILENCE, CHOOSE, FRIEND, FLEE, FINISH }
const MOTH:=Vector2(362,245)
const LITTLE:=Vector2(594,235)
const BATLING:=preload("res://scripts/batling.gd")
const LETTERS:=preload("res://scripts/epilogue_art.gd")
var step:=Step.SHRINK
var choice:=0
var result_item:=1
var hover:=false
var t:=0.0
var beat:=0.0
var reaction:=0.0
var baby:=BATLING.new()
var ink:=LETTERS.new()
var origin:Vector2
var start:Vector2
var sky_scale:Vector2
var sky_pos:Vector2
var pose_angle:=0.0
var rematch:=false
var fly_back:=false
@onready var g=get_parent()
@onready var backdrop:Sprite2D=g.get_node("Backdrop")
@onready var moth:Sprite2D=g.art.moth

func _ready()->void:
	name="Epilogue"
	origin=g.boss
	start=g.hero
	pose_angle=moth.rotation
	sky_scale=backdrop.scale
	sky_pos=backdrop.position
	baby.z_index=2
	add_child(baby)
	baby.hide()
	ink.z_index=8
	add_child(ink)

func bubble_center()->Vector2:
	# 尾巴指向左耳，气泡和点按区域共用同一坐标。
	var lift:=-112.0+sin(beat*2.6)*2.0
	return baby.position+Vector2(9,lift)

func choice_box(i:int)->Rect2:
	return Rect2(274+216*i,350,196,64)

func again_box()->Rect2:
	return Rect2(301,448,162,52)

func home_box()->Rect2:
	return Rect2(497,448,162,52)

func _hit(p:Vector2)->int:
	if step==Step.SILENCE:
		if ((p-bubble_center())/Vector2(70,53)).length_squared()<=1.0:return 0
		if Rect2(368,355,224,56).has_point(p):return 0
	elif step==Step.CHOOSE:
		for i in 2:
			if choice_box(i).has_point(p):return i
	elif step==Step.FINISH:
		if again_box().has_point(p):return 0
		if home_box().has_point(p):return 1
	return -1

func handle(e:InputEvent)->void:
	if step not in [Step.SILENCE,Step.CHOOSE,Step.FINISH]:return
	if e is InputEventMouse:
		var idx:=_hit(e.position)
		hover=idx>=0
		if idx<0:return
		if step==Step.CHOOSE:choice=idx
		if step==Step.FINISH:result_item=idx
		if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed:
			_confirm()
		return
	if e is InputEventKey and (not e.pressed or e.echo):return
	var left:=e.is_action_pressed("fly_l") or e.is_action_pressed("fly_u")
	var right:=e.is_action_pressed("fly_r") or e.is_action_pressed("fly_d")
	if left or right or e.is_action_pressed("ui_focus_next"):
		if step==Step.CHOOSE:choice=int(right) if left or right else 1-choice
		elif step==Step.FINISH:result_item=int(right) if left or right else 1-result_item
	elif e.is_action_pressed("start") or e.is_action_pressed("ui_accept"):
		_confirm()

func _enter(next:Step)->void:
	step=next
	t=0.0
	hover=false

func _confirm()->void:
	# 连按或双击时给新出现的文字留出一小段时间，不能越过反应动画。
	match step:
		Step.SILENCE:
			if t<0.18 or rematch:return
			choice=0
			_enter(Step.CHOOSE)
			g.sound(g.SOFT,-12,1.36)
		Step.CHOOSE:
			if t<0.20:return
			reaction=0.0
			_enter(Step.FRIEND if choice==0 else Step.FLEE)
			g.sound(g.CHIME if choice==0 else g.TAP,-9.0,1.2 if choice==0 else 1.44)
		Step.FINISH:
			if t<0.20:return
			if result_item==1:
				get_tree().change_scene_to_file(GameInput.TITLE_PATH)
			else:
				fly_back=choice==1
				start=g.hero
				origin=LITTLE+Vector2(67,-32) if fly_back else g.boss
				choice=0
				rematch=true
				reaction=0.0
				baby.show()
				_enter(Step.SILENCE)
				g.sound(g.SOFT,-11,1.0)

func advance(dt:float)->void:
	t+=dt
	beat+=dt
	match step:
		Step.SHRINK:_shrink(dt)
		Step.SILENCE,Step.CHOOSE:_meet(dt)
		Step.FRIEND,Step.FLEE,Step.FINISH:
			reaction+=dt
			if choice==0:_befriend(dt)
			else:_escape(dt)
			if step!=Step.FINISH and reaction>=2.82:
				result_item=1
				_enter(Step.FINISH)
	ink.queue_redraw()

func _bob()->Vector2:
	return Vector2(0,4.5*sin(beat*2.46))

func _flit()->Vector2:
	return Vector2(1.5*sin(beat*1.9),5.5*sin(beat*2.53+0.68))

func _shrink(dt:float)->void:
	# 先收掉表盘和铠甲，再推近镜头，便于看清小蝙蝠的表情。
	var calm:=smoothstep(0.06,1.10,t)
	var shrink:=smoothstep(0.40,1.22,t)
	var zoom:=smoothstep(1.24,2.36,t)
	var drift:=smoothstep(0.04,1.48,t)
	var b:=origin.lerp(Vector2(536,235),drift)
	var h:=start.lerp(Vector2(421,245),drift)
	# 击杀发生在俯冲中时，拉开两条弧线，让双方安全换位。
	var bend:=sin(PI*drift)*(68.0 if start.x>origin.x else 22.0)
	b.y-=bend
	h.y+=bend*0.65
	g.hero=h.lerp(MOTH,zoom)+_bob()*drift
	g.boss=b.lerp(LITTLE,zoom)+_flit()*drift
	moth.scale=Vector2.ONE*lerpf(0.158,0.40,zoom)
	moth.rotation=lerpf(pose_angle,0,calm)
	backdrop.scale=sky_scale*(1.0+0.083*zoom)
	backdrop.position=sky_pos.lerp(Vector2(480,273),zoom)
	backdrop.modulate=Color(0.80,0.78,0.88).lerp(Color(1.09,0.98,1.04),calm)
	if t<1.24:
		g.bat.position=g.boss
		g.bat.scale=Vector2.ONE*(1.0+0.08*sin(calm*PI)-shrink*0.74)
		g.bat.modulate.a=1.0-smoothstep(0.99,1.21,t)
		g.bat.pose(dt,3,0,0,g.flash,calm)
	elif g.bat.visible:
		g.bat.hide()
	if t>=1.04:
		if not baby.visible:
			g.sound(g.SOFT,-7.0,1.45)
			g.art.scatter(g.boss,26,Color("fff3be"))
			baby.show()
		baby.modulate.a=smoothstep(1.04,1.23,t)
		baby.position=g.boss+Vector2(0,12*sin(PI*smoothstep(1.15,1.65,t)))
		baby.scale=Vector2.ONE*(0.39+0.61*zoom)
		baby.rotation=-0.15*sin(zoom*PI)
		baby.flutter(dt,1.14,0,0,0)
	if t>=2.39:
		_enter(Step.SILENCE)
		g.sound(g.SOFT,-13,1.12)

func _meet(dt:float)->void:
	var shy:=sin(beat*2.53+0.3)
	g.hero=MOTH+_bob()
	moth.rotation=0.036*sin(beat*2.25)
	g.boss=LITTLE+_flit()
	baby.position=g.boss
	baby.scale=Vector2.ONE
	baby.rotation=-0.083+shy*0.052
	baby.flutter(dt,1.03,0.0,0.0,0.0)
	if rematch:
		var u:=smoothstep(0.0,0.36,t)
		g.hero=start.lerp(g.hero,u)
		g.boss=origin.lerp(g.boss,u)
		baby.position=g.boss
		baby.modulate.a=u if fly_back else 1.0
		if t>=0.36:rematch=false

func _befriend(dt:float)->void:
	var a:=reaction
	var blush:=smoothstep(0.13,0.58,a)
	var hello:=smoothstep(0.10,1.39,a)
	var nuzzle:=smoothstep(0.77,1.94,a)
	var dip:=sin(PI*smoothstep(0,0.83,a))
	var joy:=sin(PI*smoothstep(0.83,1.94,a))
	g.hero=MOTH+_bob()+Vector2(68*hello,-9*sin(hello*PI))
	moth.rotation=0.036*sin(beat*2.25)+0.13*sin(hello*PI)-0.055*nuzzle
	g.boss=LITTLE+_flit()+Vector2(8*dip-61*nuzzle,12*dip-20*joy)
	baby.position=g.boss
	baby.rotation=-0.06-0.19*dip+0.13*joy+0.036*sin(beat*2.53)
	baby.flutter(dt,1.03+0.56*joy,blush,0,0.13*dip)
	if a>=0.53 and a-dt<0.53:g.sound(g.CHIME,-14,1.57)

func _escape(dt:float)->void:
	var a:=reaction
	var alarm:=smoothstep(0.0,0.12,a)*(1.0-smoothstep(0.82,1.16,a))
	var recoil:=sin(PI*smoothstep(0.02,0.63,a))
	var turn:=smoothstep(0.81,1.13,a)
	var run:=clampf((a-1.22)/1.09,0,1)
	var follow:=smoothstep(1.25,2.76,a)
	g.hero=MOTH+_bob()+Vector2(24*recoil+121*follow,-5*recoil-9*follow)
	moth.rotation=0.036*sin(beat*2.25)-0.14*recoil-0.10*follow
	var launch:=LITTLE+Vector2(14,2)
	var path:=launch.bezier_interpolate(Vector2(720,347),Vector2(810,50),Vector2(1110,102),run*run)
	g.boss=path+_flit()*(1-run)+Vector2(25*recoil+4*sin(49*a)*alarm,-29*recoil)-Vector2(14,2)*(1-turn)
	baby.position=g.boss
	# 先受惊、收翼、侧身，再朝右振翅逃走。穿过侧身时仍保留很窄的轮廓。
	var side:=-1.0 if turn>0.5 else 1.0
	baby.scale=Vector2(side*maxf(0.085,absf(1-2*turn)),1.0)*(1-0.41*run)
	baby.rotation=0.19*recoil+0.11*sin(turn*PI)-0.37*sin(run*PI)
	baby.flutter(dt,1.04+0.81*alarm+1.09*turn,0,alarm,0.53*sin(turn*PI))
	if a>=1.21 and a-dt<1.21:g.sound(g.WIND,-6,1.06)
	if run>=1:baby.hide()
