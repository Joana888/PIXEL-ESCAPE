extends Node2D
## 踏星逐灯。世界坐标向上为正，镜头只追赶新的最高点。
enum Mode { READY, PLAY, PAUSE, LOST }
const LEDGE:=452.0
const LIGHT_AT:=12
const RISE:=1000.0
const GRAVITY:=2500.0
const SPEED:=540.0
const LEFT:=38.0
const RIGHT:=922.0
const BACK:=Rect2(819,10,122,46)
const PAUSE_BUTTON:=Rect2(881,5,70,62)
const ACTION:=Rect2(362,302,236,44)
const LEAVE:=Rect2(362,356,236,44)
const FLIGHT:=preload("res://assets/characters/flight.tres")
const GLASS:=preload("res://assets/audio/starglass.wav")
const NOTES:=[0,2,4,7]
const WIND:=preload("res://assets/audio/rush.wav")
var sky:=preload("res://scripts/star_sky.gd").new()
var art:=preload("res://scripts/star_art.gd").new()
var hud:=preload("res://scripts/star_hud.gd").new()
var walk:=preload("res://scripts/soft_walk.gd").new()
var moth:=AnimatedSprite2D.new()
var rng:=RandomNumberGenerator.new()
var stars:Array[Dictionary]=[]
var sparks:Array[Dictionary]=[]
var trail:Array[Vector2]=[]
var mode:=Mode.READY:
	set(value):
		mode=value
		if is_inside_tree():
			Input.mouse_mode=Input.MOUSE_MODE_HIDDEN if value==Mode.PLAY else Input.MOUSE_MODE_VISIBLE
var score:=0
var best:=0
var count:=0
var towers:=0
var record:=false
var clock:=0.0
var age:=0.0
var flare:=0.0
var x:=480.0
var height:=0.0
var scroll:=0.0
var vy:=0.0
var vx:=0.0
var target_x:=480.0
var face:=1.0
var pointer:=Vector2(-100,-100)
var cursor:=0
var _row:=0
var _top:=0.0
var _base:=480.0
var _peak:=0.0
var _sweep:=2.0
var _kick:=0.0
var _trail_dt:=0.0
var _voices:Array[AudioStreamPlayer]=[]
var _voice:=0
var _leaving:=false

func _ready() -> void:
	add_child(sky)
	add_child(art)
	add_child(walk)
	GameInput.dress(walk.body,true)
	moth.sprite_frames=FLIGHT
	moth.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	moth.animation=&"fly"
	add_child(moth)
	GameInput.dress(moth)
	add_child(hud)
	for i in 6:
		var s:=AudioStreamPlayer.new()
		add_child(s)
		_voices.append(s)
	_reset()

func _sound(clip:AudioStream,volume:float,pitch:=1.0) -> void:
	var s:=_voices[_voice]
	_voice=(_voice+1)%_voices.size()
	s.stream=clip
	s.volume_db=volume
	s.pitch_scale=pitch
	s.play(0.085 if clip==WIND else 0.0)

func _reset() -> void:
	GameInput.keep_stars(score)
	best=GameInput.best_stars
	score=0
	count=0
	towers=0
	record=false
	mode=Mode.READY
	height=0.0
	scroll=0.0
	_peak=0.0
	_row=0
	_top=0.0
	_base=480.0
	for player in _voices:player.stop()
	clock=0.0
	age=0.0
	_sweep=2.0
	flare=0.0
	_kick=0.0
	_trail_dt=0.0
	face=1.0
	x=480.0
	target_x=x
	vy=0.0
	vx=0.0
	cursor=0
	stars.clear()
	trail.clear()
	sparks.clear()
	_fill()
	moth.stop()
	moth.rotation=0.0
	_view(0.0)

func _launch() -> void:
	mode=Mode.PLAY
	vy=RISE
	_kick=1.0
	# 与背景中六秒一轮的塔光同步，每次只照亮接下来的三颗星。
	_sweep=clock+fposmod(2.0-clock,6.0)
	target_x=x
	moth.play(&"fly")
	_sound(WIND,-20.0,1.0)

func sy(h:float) -> float:
	return LEDGE+scroll-h

func _fill() -> void:
	while _top<scroll+800.0:
		_row+=1
		var k:=smoothstep(4.0,60.0,float(_row))
		# 一跳最高 200。最远两颗星即使相向漂到两端也能一跳够到。
		if _row<=3:
			_top=[100.0,210.0,318.0][_row-1]
			_base=[480.0,615.0,446.0][_row-1]
		else:
			_top+=rng.randf_range(102.0+14.0*k,114.0+29.0*k)
			var dx:=rng.randf_range(89.0+23.0*k,165.0+38.0*k)
			if rng.randf()<0.5:dx=-dx
			if _base+dx<200.0 or _base+dx>845.0:dx=-dx
			# 每段星路在最后几跳转回塔边。每步最多横移 203 像素。
			match posmod(-_row,LIGHT_AT):
				0:_base=222.0
				1:_base=404.0 if _base<361.0 else maxf(318.0,_base-197.0)
				2:_base=minf(585.0,_base+dx)
				3:_base=minf(765.0,_base+dx)
				_:_base+=dx
		var drift:=0.0
		if _row>8 and _row%3!=1 and _row%LIGHT_AT!=0:drift=rng.randf_range(10.0,21.0)*smoothstep(6.0,38.0,_row)
		stars.append({"id":_row,"x":_base,"base":_base,"h":_top,"r":32.0-10.0*k,
			"drift":drift,"phase":rng.randf_range(0,TAU),"gold":false,"lit":-10.0})

func _light_path() -> void:
	var n:=0
	for s in stars:
		if s.h<height-200.0:continue
		s.gold=true
		s.lit=clock
		n+=1
		if n==3:break

# 一次踩踏只触发一次短音。普通星按落点挑选大调音，金星添轻轻的高八度。
func _ring(s:Dictionary,beacon:bool) -> void:
	if beacon:
		_sound(GLASS,-14.0)
		_sound(GLASS,-17.0,pow(2.0,4.0/12.0))
		_sound(GLASS,-18.0,pow(2.0,7.0/12.0))
		return
	var semitones:int=NOTES[clampi(int(s.x / 240.0),0,NOTES.size()-1)]
	var rate:=pow(2.0,semitones/12.0)
	_sound(GLASS,-13.0-0.19*semitones,rate)
	if s.gold:_sound(GLASS,-26.0,2.0*rate)

func _bounce(i:int) -> void:
	var s:Dictionary=stars.pop_at(i)
	height=s.h
	vy=RISE
	_kick=1.0
	count+=1
	var gain:=10*count*(2 if s.gold else 1)
	score+=gain
	sparks.append({"x":s.x,"h":s.h,"gold":s.gold,"t":clock,"gain":gain,"beacon":count%LIGHT_AT==0})
	if count%LIGHT_AT==0:
		towers+=1
		flare=1.0
	_ring(s,count%LIGHT_AT==0)

func _finish() -> void:
	mode=Mode.LOST
	cursor=0
	record=score>best
	best=maxi(score,best)
	GameInput.keep_stars(score)
	moth.pause()
	_sound(GLASS,-18.0,0.75)

func _physics_process(dt:float) -> void:
	if mode==Mode.PAUSE or mode==Mode.LOST or _leaving:return
	clock+=dt
	if mode==Mode.READY:return
	age+=dt
	flare=maxf(0.0,flare-dt/1.4)
	_kick=maxf(0.0,_kick-dt/0.20)
	var old_x:=x
	var old_h:=height
	var axis:=Input.get_axis("move_left","move_right")
	if not is_zero_approx(axis):
		vx=move_toward(vx,axis*SPEED,6100.0*dt)
		x=clampf(x+vx*dt,LEFT,RIGHT)
		target_x=x
	else:
		x=move_toward(x,target_x,SPEED*dt)
		vx=(x-old_x)/dt
	if absf(vx)>8.0:face=signf(vx)
	height+=vy*dt-GRAVITY*dt*dt*0.5
	vy-=GRAVITY*dt
	for s in stars:
		s.x=s.base+s.drift*sin(clock*1.65+s.phase)
	if clock>=_sweep:
		_light_path()
		_sweep+=6.0
	# 从底下穿过不会撞头。下落时用两步之间的脚底交点，先碰到的高星优先。
	if vy<0.0:
		for i in range(stars.size()-1,-1,-1):
			var s:=stars[i]
			if old_h<s.h or height>s.h:continue
			var at:=inverse_lerp(old_h,height,float(s.h))
			if absf(lerpf(old_x,x,at)-s.x)<=s.r+13.0:
				_bounce(i)
				break
		if count==0 and height<0.0 and absf(x-480.0)<111.0:
			_reset()
			return
	_peak=maxf(_peak,height)
	scroll=lerpf(scroll,maxf(0.0,_peak-(LEDGE-224.0)),1.0-exp(-15.0*dt))
	while stars.size()>0 and sy(stars[0].h)>595.0:stars.pop_front()
	_fill()
	_trail_dt+=dt
	if _trail_dt>=0.02:
		_trail_dt-=0.02
		trail.append(Vector2(x-face*10,height+17.0))
		if trail.size()>13:trail.pop_front()
	while not sparks.is_empty() and clock-sparks[0].t>0.68:sparks.pop_front()
	if sy(height)>590.0:_finish()

func _process(dt:float) -> void:
	if mode==Mode.READY or mode==Mode.PLAY:_view(dt)
	hud.queue_redraw()

func _view(dt:float) -> void:
	sky.update_sky(scroll,clock,flare)
	walk.visible=mode==Mode.READY
	moth.visible=not walk.visible
	if walk.visible:
		walk.pose(0,0,1,0,clock)
		walk.position+=Vector2(x,LEDGE-14.7)
	else:
		moth.position=Vector2(x-2.0*face,sy(height)-28.0)
		moth.flip_h=face>0
		moth.rotation=lerp_angle(moth.rotation,face*clampf(-vy*0.00033,-0.28,0.39),1.0-exp(-14*dt))
		moth.scale=Vector2(0.19-0.007*_kick,0.19+0.010*_kick)
		moth.speed_scale=0.65+0.8*_kick+0.45*clampf(vy/RISE,0.0,1.0)
	art.queue_redraw()
	hud.queue_redraw()

func _pause() -> void:
	if mode==Mode.PLAY:
		mode=Mode.PAUSE
		for player in _voices:player.stream_paused=true
		cursor=0
		moth.pause()
	elif mode==Mode.PAUSE:
		mode=Mode.PLAY
		for player in _voices:player.stream_paused=false
		moth.play()

func _home() -> void:
	_leaving=true
	GameInput.keep_stars(score)
	get_tree().change_scene_to_file(GameInput.TITLE_PATH)

func _exit_tree() -> void:
	for player in _voices:player.stop()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	if is_instance_valid(GameInput):GameInput.keep_stars(score)

func _notification(what:int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT and mode==Mode.PLAY:_pause()

func _choose(which:int) -> void:
	if which==1:_home()
	elif mode==Mode.PAUSE:_pause()
	else:
		_reset()
		_launch()

func _input(e:InputEvent) -> void:
	if _leaving:return
	if e is InputEventMouseMotion:
		pointer=e.position
		if mode==Mode.PLAY and not PAUSE_BUTTON.has_point(pointer) and e.relative.length_squared()>0.0:
			target_x=clampf(pointer.x,LEFT,RIGHT)
		elif mode==Mode.LOST or mode==Mode.PAUSE:
			if ACTION.has_point(pointer):cursor=0
			elif LEAVE.has_point(pointer):cursor=1
	elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed:
		pointer=e.position
		match mode:
			Mode.READY:
				if BACK.has_point(pointer):_home()
				else:_launch()
			Mode.PLAY:
				if PAUSE_BUTTON.has_point(pointer):
					target_x=x
					_pause()
			_:
				if ACTION.has_point(pointer):_choose(0)
				elif LEAVE.has_point(pointer):_choose(1)
	elif e is InputEventKey and e.pressed and not e.echo:
		var k:int=e.keycode if e.keycode else e.physical_keycode
		match k:
			KEY_R:_reset()
			KEY_ESCAPE:
				if mode==Mode.PLAY or mode==Mode.PAUSE:_pause()
				else:_home()
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:
				if mode==Mode.READY:_launch()
				elif mode==Mode.LOST or mode==Mode.PAUSE:_choose(cursor)
			KEY_UP,KEY_DOWN,KEY_W,KEY_S,KEY_TAB:
				if mode==Mode.LOST or mode==Mode.PAUSE:cursor=1-cursor
				elif mode==Mode.READY and k in [KEY_UP,KEY_W]:_launch()
