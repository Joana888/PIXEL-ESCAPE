extends Node2D
## 衣帽间和封面都以树枝为落脚点。选中时试戴，确认之后再保存。
const WEAR:=preload("res://scripts/headwear.gd")
const FONT:=preload("res://assets/fonts/serif.ttf")
const GLOW:=preload("res://assets/props/glow.png")
const BACKDROP:=preload("res://assets/background/closet.png")
const BARE:=preload("res://assets/characters/soft.png")
const PETAL:=preload("res://assets/props/petal.png")
const FLIGHT:=preload("res://assets/characters/flight.tres")
const INK:=Color("5c2438")
const RUST:=Color("953d4d")
const BACK:=Rect2(806,14,137,45)
const PREVIEW:=Rect2(92,123,329,376)
const GROUND:=365.0
const WIDTHS:=[95,78,79,71,65,69,68,86,68]
var selected:=0
var flying:=false
var hover:=-1
var over_preview:=false
var over_back:=false
var stamp:=0.0
var clock:=0.0
var perch:=Node2D.new()
var walk:=preload("res://scripts/soft_walk.gd").new()
var fly:=AnimatedSprite2D.new()
var cap
var airborne
var host
var _flight_time:=0.0
var _ease:Array[float]=[0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0,0.0]

func _ready() -> void:
	host=get_parent()
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(perch)
	perch.add_child(walk)
	fly.sprite_frames=FLIGHT
	fly.flip_h=true
	fly.animation=&"fly"
	fly.scale=Vector2.ONE*0.765
	add_child(fly)
	cap=GameInput.dress(walk.body,true)
	airborne=GameInput.dress(fly)
	selected=GameInput.hat
	_ease[selected]=1
	show_outfit()
	_process(0.0)
	modulate.a=0
	create_tween().tween_property(self,"modulate:a",1.0,0.19)

func show_outfit() -> void:
	cap.wear(selected)
	airborne.wear(selected)

func equip() -> void:
	GameInput.choose_hat(selected)
	host.note.play()
	stamp=0.62

func _toggle() -> void:
	flying=not flying
	if flying:
		_flight_time=0.0
		fly.play(&"fly")
	else:fly.pause()

func _process(dt:float) -> void:
	clock+=dt
	stamp=maxf(0,stamp-dt)
	for i in 9:
		_ease[i]=move_toward(_ease[i],1.0 if selected==i else 0.0,dt*7.8)
	perch.visible=not flying
	fly.visible=flying
	if flying:
		_flight_time+=dt
		var u:=smoothstep(0,0.34,_flight_time)
		fly.position=Vector2(240+9.0*sin(clock*1.7),GROUND-87-u*(59-8*sin(clock*3)))
		fly.rotation=-0.05+0.044*cos(clock*3.0)
		fly.speed_scale=1.0+0.72*(1-u)
	else:
		perch.scale=Vector2.ONE*3.88
		perch.position=Vector2(242,GROUND-14.7*perch.scale.y)
		walk.pose(0,0,1,0,clock)
	queue_redraw()

func _slot(i:int) -> Vector2:
	return Vector2(516+144*(i%3),148+110*floori(i/3.0))

func _index(at:Vector2) -> int:
	for i in WEAR.LABELS.size():
		if Rect2(_slot(i)-Vector2(61,38),Vector2(122,102)).has_point(at):return i
	return -1

func handle(e:InputEvent) -> void:
	if e is InputEventMouseMotion:
		hover=_index(e.position)
		over_preview=PREVIEW.has_point(e.position)
		over_back=BACK.has_point(e.position)
		if hover>=0 and hover!=selected:
			selected=hover
			show_outfit()
	elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed:
		var i:=_index(e.position)
		if BACK.has_point(e.position):host.close_wardrobe()
		elif PREVIEW.has_point(e.position): _toggle()
		elif i>=0:
			selected=i
			equip()
	elif e is InputEventKey and e.pressed and not e.echo:
		var code:int=e.keycode if e.keycode!=KEY_NONE else e.physical_keycode
		match code:
			KEY_ESCAPE,KEY_H:host.close_wardrobe()
			KEY_SPACE:_toggle()
			KEY_ENTER,KEY_KP_ENTER:equip()
			KEY_LEFT,KEY_A:selected=posmod(selected-1,9)
			KEY_RIGHT,KEY_D,KEY_TAB:selected=(selected+1)%9
			KEY_UP,KEY_W:selected=posmod(selected-3,9)
			KEY_DOWN,KEY_S:selected=(selected+3)%9
			_:return
		if code not in [KEY_ESCAPE,KEY_H,KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:show_outfit()

func _text(s:String,center:Vector2,px:int,tint:Color) -> void:
	var w:=FONT.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	draw_string(FONT,(center+Vector2(-w*0.5,(FONT.get_ascent(px)-FONT.get_descent(px))*0.5)).round(),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)

func _star(p:Vector2,r:float,tint:Color) -> void:
	if r<0.5:return
	var points:=PackedVector2Array()
	for i in 8:points.append(p+Vector2.from_angle(PI*i/4.0)*r*(1 if i%2==0 else 0.33))
	draw_colored_polygon(points,tint)

func _ornament(at:Vector2,half:float,length:float,c:Color) -> void:
	for side in [-1,1]:
		_star(at+Vector2(half*side,0),3.8,c)
		draw_line(at+Vector2((half+7)*side,0),at+Vector2((half+length)*side,0),Color(c,0.57),1.0,true)

func _choice(i:int) -> void:
	var k:=smoothstep(0.0,1.0,_ease[i])
	var p:=_slot(i)
	var worn:bool=i==GameInput.hat
	if k>0.01:
		draw_texture_rect(GLOW,Rect2(p-Vector2(78,54),Vector2(156,111)),false,Color(1,0.99,0.9,0.96*k))
	var tex:Texture2D=BARE if i==0 else WEAR.PIECES[i]
	var w:float=WIDTHS[i]*(1+0.085*k)
	var size:=Vector2(w,w*tex.get_height()/tex.get_width())
	var pos:=p-Vector2(0,3.5*k)
	draw_texture_rect(tex,Rect2(pos-size*0.5,size),false)
	if k>0.01:
		# 两片墨色花瓣呼应封面选中状态，不遮住头饰边缘。
		for side in [-1,1]:
			var at:=pos+Vector2((51-2.0*k+1.5*sin(clock*3))*side,0)
			_star(at,4.5,Color(RUST,k))
			_star(at+Vector2(5*side,-5),2.0,Color(RUST,k))
	var name_at:=p+Vector2(0,42)
	var label:String=WEAR.LABELS[i]
	_text(label,name_at,17,RUST if worn else INK)
	if worn:
		var half:=label.length()*9.0+8
		draw_line(name_at+Vector2(-half,16),name_at+Vector2(half,16),Color(RUST,0.78),1.0,true)
		_star(name_at+Vector2(0,16),3.5,RUST)

func _draw() -> void:
	draw_texture_rect(BACKDROP,Rect2(0,0,960,540),false)
	for i in 11:
		var s:=float(i%4)
		var p:=Vector2(fposmod(263*i+13*clock+8*sin(clock+i),404.0)-12,fposmod(115*i+(s+12)*clock,403.0)-14)
		draw_set_transform(p,clock*0.67+i,Vector2.ONE*(0.28+s*0.04))
		draw_texture_rect(PETAL,Rect2(-10,-6,20,12),false,Color(1.0,0.93,0.93,0.70))
	draw_set_transform(Vector2.ZERO)
	if not flying:
		draw_set_transform(Vector2(233,GROUND+0.5),0,Vector2(1,0.035))
		draw_circle(Vector2.ZERO,95,Color("3915274f"),true,-1,true)
		draw_set_transform(Vector2.ZERO)
	if stamp>0.0:
		var u:=1.0-stamp/0.62
		for j in 9:
			var b:=Vector2.from_angle(j*TAU/9.0)
			var at:=Vector2(237,255 if flying else 300)+Vector2(b.x*125,b.y*65)*(1+0.36*u)-Vector2(0,25*u)
			_star(at,5*sin(PI*u),Color("fff8d4"))
	_text("返回   Esc",Vector2(880,36),15,RUST if over_back else INK)
	_text("绒 灯 的 衣 帽 间",Vector2(660,67),30,INK)
	_ornament(Vector2(660,68),145,51,RUST)
	for i in 9:_choice(i)
	var cue:="空格   落回树枝" if flying else "空格   试试飞行"
	_text(cue,Vector2(242,477),16,RUST if over_preview else INK)
	_ornament(Vector2(242,477),74,35,RUST)
	draw_line(Vector2(484,450),Vector2(836,450),Color(RUST,0.40),1,true)
	_text("方向键试戴     点击或按 Enter 确认" if GameInput.saved else "装扮未能保存到本机",Vector2(660,477),15,INK)
