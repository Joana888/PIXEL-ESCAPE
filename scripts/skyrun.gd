extends Node2D
## 独立飞行模式。空间以飞蛾为原点连续推进，只维护视口附近的几对塔灯。
enum Mode { READY, PLAY, PAUSE, LOST }
const PX:=230.0
const ROOM:=2400.0
const LAP:=5.0*ROOM
const PERIOD:=300.0
const HALF_WIDTH:=32.0
# 轻点后约 0.18 秒上升 42 像素，回到起点稍快一些。
const WINGBEAT := -470.0
const GRAVITY := 2600.0
const FALL_GRAVITY := 3100.0
const SOFT_TOP := 40.0
const BEAT_TIME := 0.19
const FLIGHT := preload("res://assets/characters/flight.tres")
const PAUSE_BUTTON:=Rect2(882,5,70,62)
const BACK_BUTTON:=Rect2(819,10,122,46)
const ACTION:=Rect2(377,307,206,47)
const LEAVE:=Rect2(377,363,206,47)
const IMPACT:=preload("res://assets/audio/impact.wav")
const FLAP:=preload("res://assets/audio/rush.wav")
const CHIME:=preload("res://assets/audio/chime.wav")
const SECTOR:=preload("res://assets/audio/soft.wav")
var mode:=Mode.READY
var distance:=0.0
var speed:=200.0
var score:=0
var best:=0
var height:=270.0
var vy:=0.0
var gates:Array[Dictionary]=[]
var age:=0.0
var clock:=0.0
var pop:=0.0
var kick:=0.0
var lost_at:=Vector2.ZERO
var was_record:=false
var pointer:=Vector2(-99,-99)
var cursor:=0
var _queued:=false
var _next_x:=450.0
var _prior:=270.0
var _voice:=0
var _rng:=RandomNumberGenerator.new()
var _voices:Array[AudioStreamPlayer]=[]
var panorama:=preload("res://scripts/sky_panorama.gd").new()
var art:=preload("res://scripts/sky_gates.gd").new()
var ui:=preload("res://scripts/sky_hud.gd").new()
var moth := AnimatedSprite2D.new()

func _ready() -> void:
	add_child(panorama)
	add_child(art)
	moth.sprite_frames = FLIGHT
	moth.animation = &"fly"
	moth.flip_h=true
	moth.scale=Vector2.ONE*0.19
	moth.offset=Vector2(-4,-78)
	add_child(moth)
	GameInput.dress(moth)
	add_child(ui)
	for i in 6:
		var s:=AudioStreamPlayer.new()
		add_child(s)
		_voices.append(s)
	_reset()

func _sound(clip:AudioStream,db:float,pitch:float) -> void:
	var s:=_voices[_voice]
	_voice=(_voice+1)%_voices.size()
	s.stream=clip
	s.pitch_scale=pitch
	s.volume_db=db
	s.play(0.085 if clip==FLAP else 0.0)

func _reset() -> void:
	GameInput.keep_score(score)
	best=GameInput.best_flight
	score=0
	was_record=false
	distance=0.0
	speed=200.0
	clock=0.0
	height=270.0
	vy=0.0
	age=0.0
	pop=0.0
	kick=0.0
	_queued=false
	cursor=0
	mode=Mode.READY
	gates.clear()
	_prior=270.0
	_next_x=450.0
	_fill_route()
	moth.speed_scale=1.0
	moth.play(&"fly")
	moth.rotation=0
	moth.modulate=Color.WHITE
	_view(0)

func _fill_route() -> void:
	while _next_x<distance+1000.0:
		var level:=clampf((_next_x-640.0)/18100.0,0.0,1.0)
		var span:=minf(121.0,79.0+level*54.0)
		var center:=270.0
		if _next_x>460.0:
			# 连续两对灯塔限制纵向高差。循环加速时也留足跨越时间。
			var low:=maxf(154.0-level*27.0,_prior-span)
			var high:=minf(386.0+level*27.0,_prior+span)
			center=_rng.randf_range(low,high)
			if absf(center-_prior)<29.0:
				center=_prior+(-51.0 if _prior>270 else 51.0)
		var gap:=lerpf(188.0,136.0,sqrt(level))
		gates.append({"x":_next_x,"center":center,"gap":gap,"passed":false,
			"chapter":floori(_next_x/ROOM)%5})
		_next_x+=PERIOD
		_prior=center

func _exit_tree() -> void:
	if score>GameInput.best_flight:GameInput.keep_score(score)

func _home() -> void:
	GameInput.keep_score(score)
	get_tree().change_scene_to_file(GameInput.TITLE_PATH)

func _pause() -> void:
	mode=Mode.PAUSE if mode==Mode.PLAY else Mode.PLAY
	if mode==Mode.PAUSE: moth.pause()
	else: moth.play()
	cursor=0
	_queued=false
	ui.queue_redraw()

func _tap() -> void:
	if mode==Mode.LOST:
		if age<0.42:return
		_reset()
	if mode==Mode.READY:
		mode=Mode.PLAY
		age=0
	if mode==Mode.PLAY:_queued=true

func _option(idx:int) -> void:
	if mode==Mode.LOST and age<0.42:return
	if idx==1:_home()
	elif mode==Mode.PAUSE:_pause()
	else:_tap()

func _input(e:InputEvent) -> void:
	if e is InputEventMouse:
		pointer=e.position
		if mode in [Mode.LOST,Mode.PAUSE]:
			if ACTION.has_point(pointer):cursor=0
			elif LEAVE.has_point(pointer):cursor=1
		if not (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed):return
		if mode==Mode.READY and BACK_BUTTON.has_point(pointer):_home()
		elif mode==Mode.PLAY and PAUSE_BUTTON.has_point(pointer):_pause()
		elif mode in [Mode.PAUSE,Mode.LOST]:
			if LEAVE.has_point(pointer):_option(1)
			elif ACTION.has_point(pointer) or mode==Mode.LOST:_option(0)
		else:_tap()
		return
	if not (e is InputEventKey and e.pressed and not e.echo):return
	var code:int=e.keycode if e.keycode else e.physical_keycode
	if code==KEY_ESCAPE:
		if mode in [Mode.PLAY,Mode.PAUSE]:_pause()
		else:_home()
	elif code==KEY_R:_reset()
	elif mode in [Mode.LOST,Mode.PAUSE] and code in [KEY_TAB,KEY_UP,KEY_DOWN,KEY_W,KEY_S]:
		cursor=1-cursor
	elif code in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_W,KEY_UP]:
		if mode==Mode.PAUSE or (mode==Mode.LOST and code in [KEY_ENTER,KEY_KP_ENTER]):_option(cursor)
		else:_tap()

func _lost() -> void:
	lost_at=Vector2(PX,height)
	mode=Mode.LOST
	moth.pause()
	age=0.0
	cursor=0
	was_record=score>best
	if was_record:
		best=score
		GameInput.keep_score(best)
	_sound(IMPACT,-6,0.87)

func _cross(g:Dictionary) -> bool:
	# 灯塔有收窄的塔身和圆角灯座。以绒灯躯干为椭圆判定，触角、帽子和翅尖均可擦过。
	var dx:float=absf(g.x-distance)
	var outside:float=g.gap*0.5-absf(height-g.center)
	var w:=HALF_WIDTH if outside> -63.0 else 24.0
	if dx>=w+15.0:return false
	var rim:=maxf(0,dx-w)/15.0
	return outside<10.0*sqrt(maxf(0,1.0-rim*rim))

func _advance(dt:float) -> void:
	if _queued:
		# 用剩余高度反推起速。连续轻点只补足上升力，接近顶边时自然收势。
		var headroom := maxf(0.0,height-SOFT_TOP)
		vy=maxf(WINGBEAT,-sqrt(2.0*GRAVITY*headroom))
		kick=BEAT_TIME
		_sound(FLAP,-20.0,1.26)
		_queued=false
	var before := vy
	var accel := GRAVITY if vy<0.0 else FALL_GRAVITY
	# 顶边下方的 18 像素内渐进下坠，避免高频连按在边缘反复弹跳。
	if vy>=0.0 and height<SOFT_TOP+18.0:
		accel *= lerpf(0.5,1.0,smoothstep(SOFT_TOP,SOFT_TOP+18.0,height))
	vy = minf(640.0,vy+accel*dt)
	height += (before+vy)*0.5*dt
	speed=200.0+100.0*(1.0-exp(-distance/12900.0))
	var last:=floori(distance/ROOM)
	distance+=speed*dt
	if floori(distance/ROOM)>last:_sound(SECTOR,-14,1.2)
	if height>534.0:
		_lost()
		return
	for g in gates:
		if g.passed:continue
		if _cross(g):
			_lost()
			return
		if distance>g.x+HALF_WIDTH+15:
			g.passed=true
			score+=1
			pop=0.36
			_sound(CHIME,-11.0,1.0+0.035*(score%5))
		else:break
	if gates[0].x<distance-PX-100:gates.pop_front()
	_fill_route()

func _physics_process(dt:float) -> void:
	if mode==Mode.PAUSE:return
	age+=dt
	match mode:
		Mode.PLAY:
			clock+=dt
			kick=maxf(0.0,kick-dt)
			pop=maxf(0.0,pop-dt)
			_advance(dt)
		Mode.READY:
			clock+=dt
			height=270+sin(age*3.2)*7.0
		Mode.LOST:
			if age<0.36:
				vy=minf(680.0,vy+dt*1850.0)
				height+=vy*dt
				moth.modulate.a=1-smoothstep(0.09,0.39,age)
	_view(dt)

func _view(dt:float) -> void:
	# 沿用原版每秒 24 帧的循环，振翅时加速，连按也不回到第一帧。
	var pace := 1.0+smoothstep(0.0,0.14,kick)
	var response := 36.0 if pace > moth.speed_scale else 21.0
	moth.speed_scale = lerpf(moth.speed_scale,pace,1.0-exp(-dt*response))
	moth.position=Vector2(PX,height)
	# 仰俯只轻微跟随纵向速度，始终保留原画的身形与翼展。
	var angle := clampf(vy/5700.0,-0.09,0.10)
	moth.rotation = lerp_angle(moth.rotation,angle,1.0-exp(-dt*21.0))
	panorama.seek(distance,clock)
	art.queue_redraw()
	ui.queue_redraw()

func _process(_dt:float) -> void:
	if mode==Mode.PAUSE:ui.queue_redraw()
