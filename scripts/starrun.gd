extends Node2D
## 踏星逐灯。世界坐标向上为正，踩空时为下层尚未熄灭的星星留出视野。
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
const RECOVER_SPEED:=355.0
const RECOVER_VIEW:=106.0
const CATCH_LINE:=519.0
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
var _serial:=0
var _bend:=0.0
var launch_row:=0
var side_hint:=-1
var origin:=Vector2.ZERO
var recovering:=false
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
	_serial=0
	_bend=0.0
	launch_row=0
	side_hint=-1
	origin=Vector2(480.0,0.0)
	recovering=false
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

# 三岔和四岔交替，每层错开。跨两层的净高度大于 200，避免在空中横移时被更高处的星星抢先弹走。
func _fill() -> void:
	while _top<scroll+795.0:
		_row+=1
		var k:=smoothstep(4.0,60.0,float(_row))
		var wide:=_row%2==0
		var xs:Array=[173.0,379.0,592.0,798.0] if wide else [270.0,480.0,696.0]
		var row:Array[Dictionary]=[]
		if _row<=3:
			_top=[100.0,218.0,327.0][_row-1]
		else:
			_top+=rng.randf_range(115.0+4.0*k,122.0+8.0*k)
			_bend=clampf(_bend+rng.randf_range(-31,31),-34.0,43.0)
		for lane in xs.size():
			var bx:float=xs[lane]
			var h:=_top
			if _row==1:
				h=[78.0,100.0,86.0][lane]
			elif _row==2:
				h=[218.0,224.0,211.0,226.0][lane]
			elif _row==3:
				h=[309.0,324.0,306.0][lane]
			else:
				bx=clampf(bx+_bend+rng.randf_range(-23,23),160,844)
				h+=rng.randf_range(-14.0,14.0)
			var drift:=0.0
			if _row>8 and rng.randf()<0.56:
				drift=rng.randf_range(9,18)*smoothstep(6.0,40.0,_row)
			_serial+=1
			var note:int=lane if wide else [0,2,3][lane]
			row.append({"id":_serial,"row":_row,"x":bx,"base":bx,"h":h,"r":30.0-8*k,
				"drift":drift,"phase":rng.randf_range(0,TAU),"gold":false,"lit":-10.0,"note":note})
		row.sort_custom(func(a:Dictionary,b:Dictionary)->bool:return a.h<b.h)
		stars.append_array(row)

# 补救时可能回到刚被清空的星星下方，寻找一颗能横跳回去的邻星。
func _routes(row:int,anchor:float) -> Array[Dictionary]:
	var forward:Array[Dictionary]=[]
	var lateral:Array[Dictionary]=[]
	var stretch:Array[Dictionary]=[]
	for s in stars:
		if s.gold:continue
		var dx:=absf(s.base-anchor)
		if s.row==row+1:
			if dx<=246.0:forward.append(s)
			elif dx<=304.0:stretch.append(s)
		elif s.row==row and dx<=310.0 and sy(s.h)<=CATCH_LINE:
			lateral.append(s)
	if not forward.is_empty():return forward
	if not lateral.is_empty():return lateral
	return stretch

func _light_path() -> void:
	var anchor:=origin.x
	var row:=launch_row
	for s in stars:s.gold=false
	for step in 3:
		var choices:=_routes(row,anchor)
		if choices.is_empty():break
		var pick:Dictionary=choices[rng.randi_range(0,choices.size()-1)]
		pick.gold=true
		pick.lit=clock
		anchor=pick.base
		row=pick.row

func _side_step() -> int:
	var nearest:Dictionary={}
	for s in stars:
		var dx:=absf(s.x-x)
		if s.row==launch_row+1 and dx<=246.0:return -1
		if s.row!=launch_row or dx>310.0 or sy(s.h)>CATCH_LINE:continue
		if nearest.is_empty() or absf(s.x-480.0)<absf(nearest.x-480.0):nearest=s
	return -1 if nearest.is_empty() else nearest.id

# 一次踩踏只触发一次短音。普通星按落点挑选大调音，金星添轻轻的高八度。
func _ring(s:Dictionary,beacon:bool) -> void:
	if beacon:
		_sound(GLASS,-14.0)
		_sound(GLASS,-17.0,pow(2.0,4.0/12.0))
		_sound(GLASS,-18.0,pow(2.0,7.0/12.0))
		return
	var semitones:int=NOTES[s.note]
	var rate:=pow(2.0,semitones/12.0)
	_sound(GLASS,-13.0-0.19*semitones,rate)
	if s.gold:_sound(GLASS,-26.0,2.0*rate)

func _bounce(i:int) -> void:
	var s:Dictionary=stars.pop_at(i)
	height=s.h
	launch_row=s.row
	origin=Vector2(s.x,height)
	side_hint=_side_step() if recovering else -1
	recovering=false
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
	# 错过上一层后，绒灯短暂展翅减速，留时间将方向转向侧下方。
	if count>0 and vy<0.0 and height<origin.y+69.0:
		recovering=true
	if recovering:
		vy=move_toward(vy,-RECOVER_SPEED,7200.0*dt)
		height+=vy*dt
	else:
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
			if old_h<s.h or height>s.h or sy(s.h)>CATCH_LINE:continue
			var at:=inverse_lerp(old_h,height,float(s.h))
			var reach:float=s.r+(19.0 if recovering else 13.0)
			if absf(lerpf(old_x,x,at)-s.x)<=reach:
				_bounce(i)
				break
		if count==0 and height<0.0 and absf(x-480.0)<111.0:
			_reset()
			return
	_peak=maxf(_peak,height)
	var high:=maxf(0.0,_peak-(LEDGE-224.0))
	var goal:=clampf(height-(LEDGE-224.0),scroll,high)
	if recovering:
		goal=clampf(height-(LEDGE-354.0),maxf(0.0,high-RECOVER_VIEW),scroll)
	scroll=lerpf(scroll,goal,1.0-exp(-15.0*dt))
	while not stars.is_empty() and LEDGE+high-stars[0].h>565.0+RECOVER_VIEW:stars.pop_front()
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
		moth.speed_scale=1.18 if recovering else 0.65+0.8*_kick+0.45*clampf(vy/RISE,0.0,1.0)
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
