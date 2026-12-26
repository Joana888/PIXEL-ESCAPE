extends Node2D
## 角色沿用旅程里的落脚、飞行和分节翼膜。这里仅播放已由房主结算的状态。
const DUEL:=preload("res://scripts/lan_duel.gd")
const FLIGHT:=preload("res://assets/characters/flight.tres")
const STAR:=preload("res://assets/props/echo.png")
const HALO:=preload("res://assets/props/glow.png")
const TYPE:=preload("res://assets/fonts/serif.ttf")
const WEAR:=preload("res://scripts/headwear.gd")
const GOLD:=Color("ffda86")
const PAPER:=Color("fff2cc")
const INK:=Color("301834")
const ICE:=Color("aef8ff")
const LILAC:=Color("e3bbff")
const CORAL:=Color("ff857f")
const FLAME:=Color("ff5849")
const LOOT:=[PAPER,ICE,LILAC,GOLD,Color("a4ffce"),Color("dcb5ff"),FLAME]
const AUDIO:=[
	preload("res://assets/audio/chime.wav"),preload("res://assets/audio/soft.wav"),
	preload("res://assets/audio/impact.wav"),preload("res://assets/audio/rush.wav"),
	preload("res://assets/audio/fanfare.wav")]
@onready var game=get_parent()
var _walk:=preload("res://scripts/soft_walk.gd").new()
var _moth:=AnimatedSprite2D.new()
var _bat=preload("res://scenes/bat.tscn").instantiate()
var _ink:=Node2D.new()
var _hat1
var _hat2
var _sounds:Array[AudioStreamPlayer]=[]
var _voice:=0
var _age:=0.0
var _m:=Vector2.ZERO
var _b:=Vector2.ZERO
var _stride:=0.0
var _last:={}
var _tip:=""
var _tip_t:=0.0
var _show_m:=true
var _pose:={}
var _burning:=false
var _burn_hit:=0.0
var _burn_at:=Vector2.ZERO
var _burn_side:=0.0

func _ready()->void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_bat.body_scale=DUEL.BODY_SCALE
	add_child(_bat)
	_bat.set_process(false)
	# 只替换联机实例的材质。身体、远翼和近翼按原画明度染色，保留纸纹和亮边。
	var red:=ShaderMaterial.new()
	red.shader=Shader.new()
	red.shader.code="""shader_type canvas_item;
	varying vec2 paper;
	void vertex(){ paper=VERTEX; }
	void fragment(){
		float grain=fract(sin(dot(floor(paper*2.0),vec2(12.9898,78.233)))*43758.5453)-0.5;
		float light=dot(COLOR.rgb,vec3(0.3,0.59,0.11));
		vec3 crimson=mix(vec3(.38,.016,.09),vec3(.98,.11,.13),smoothstep(.11,.31,light));
		crimson=mix(crimson,vec3(1.,.54,.34),smoothstep(.31,.62,light));
		COLOR.rgb=mix(crimson,vec3(1.,.98,.69),smoothstep(.62,.77,light))+grain*.082;
	}"""
	_bat.get_node("Rig").material=red
	add_child(_walk)
	add_child(_moth)
	_moth.sprite_frames=FLIGHT
	_moth.play("fly")
	_hat1=WEAR.new()
	_hat1.grounded=true
	_walk.body.add_child(_hat1)
	_hat2=WEAR.new()
	_moth.add_child(_hat2)
	add_child(_ink)
	_ink.draw.connect(_front)
	for j in 6:
		var sound:=AudioStreamPlayer.new()
		add_child(sound)
		_sounds.append(sound)

func _play(index:int,pitch:float,db:float)->void:
	var s:=_sounds[_voice]
	_voice=(_voice+1)%_sounds.size()
	s.stream=AUDIO[index]
	s.pitch_scale=pitch
	s.volume_db=db
	s.play(0.05 if index==3 else 0.0)

func begin_round()->void:
	var s:Dictionary=game.state
	_age=0.0
	_pose=s
	_m=s.m
	_b=s.b
	_hat1.wear(s.hat)
	_hat2.wear(s.hat)
	_tip_t=0.0
	_burn_hit=0.0
	_last=s.duplicate()
	_bat.show()
	_bat.modulate=Color.WHITE
	_bat.get_node("Rig").rotation=0.0
	_play(1,1.2,-11)
	_process(0)

func end_round()->void:
	_play(4,1.06 if game.am_moth()==(game.state.winner==0) else 0.86,-12)

func _events(s:Dictionary)->void:
	if s.red>0 and _last.red<=0:
		_play(3,0.78,-7)
		_play(0,0.79,-8)
	if s.countdown>0.0 and ceili(_last.countdown)!=ceili(s.countdown): _play(1,1.1,-12)
	if _last.countdown>0 and s.countdown<=0:_play(0,1.12,-9)
	if s.dash_no!=_last.dash_no:_play(3,0.86,-9)
	if s.jump_no!=_last.jump_no and _show_m:_play(3,1.12 if s.flap else 0.96,-17)
	if s.shot_no!=_last.shot_no:_play(3,1.9,-9)
	if s.echoes!=_last.echoes:_play(0,0.98+s.echoes*0.035,-10)
	if s.hits!=_last.hits:
		_play(2,0.77,-3)
		if s.fx==13 or s.red>0:
			_burn_at=s.fx_at if s.fx==13 else s.m
			_burn_side=1.0 if _burn_at.x>s.b.x else -1.0
			if _burn_at.x<87:_burn_side=1.0
			elif _burn_at.x>873:_burn_side=-1.0
			_burn_hit=0.70
			_play(3,0.88,-9)
	if s.b_pick!=_last.b_pick:
		_play(1,1.25,-8)
		if not game.am_moth():
			_tip="紫晶  ·  飞行与蓄力加速"
			_tip_t=1.7
	if s.pickup_no!=_last.pickup_no:
		_play(0,1.6,-12)
		if game.am_moth():
			_tip=["","冰冻枪  ·  右键瞄准发射","隐身衣  ·  右键隐身 5 秒","护身铃  ·  右键抵挡一次","疾风羽  ·  右键加速 5 秒"][s.item]
			_tip_t=1.95
	if s.fx_no!=_last.fx_no:
		if s.fx in [4,5,6,7]:_tip_t=0
		if s.fx==8:_play(0,1.7,-4)
		if s.fx in [9,10]:_play(2,1.34,-6)
	_last=s.duplicate()

func _process(dt:float)->void:
	if not visible or game.page!="match" or game.state.is_empty():return
	_age+=dt
	_tip_t=maxf(0,_tip_t-dt)
	var s:Dictionary=game.state
	_pose=s
	_burn_hit=maxf(0,_burn_hit-dt)
	_show_m=game.am_moth() or s.invis<=0
	if _burning!=(s.red>0):
		_burning=s.red>0
		for piece in _bat.get_node("Rig").get_children():
			piece.use_parent_material=_burning
	_events(s)
	# 主机每秒 60 次发送状态。客机只在两帧间平滑显示，不改变命中和道具判定。
	var k:=1.0 if game.hosting or dt==0 else 1.0-exp(-dt*105)
	_m=_m.lerp(s.m,k)
	_b=_b.lerp(s.b,k)
	var run:=absf(s.mv.x)/355.0
	_stride+=run*dt*43
	var kick:float=sin(PI*s.elbow/0.26) if s.elbow>0 else 0.0
	var shift:Vector2=s.e_dir*12.0*kick
	var face:float=s.m_dir
	if kick>0 and absf(s.e_dir.x)>0.1:face=signf(s.e_dir.x)
	_walk.visible=_show_m and s.floor>0
	_moth.visible=_show_m and s.floor==0
	if _walk.visible:
		_walk.pose(_stride,minf(run,1),face,0,_age)
		_walk.position+=_m+Vector2(0,4)+shift
		_walk.rotation=face*0.22*kick
	if _moth.visible:
		_moth.position=_m+Vector2(-face*3,-8)+shift
		_moth.scale=Vector2.ONE*0.20
		_moth.flip_h=face>0
		_moth.speed_scale=0.63 if s.glide>0 else 1.24
		_moth.rotation=face*(clampf(s.mv.y/5200,-0.24,0.26)+0.29*kick)
	var tint:=Color(0.76,0.82,1.0,0.36) if s.invis>0 else Color.WHITE
	if s.immune>0 and s.invis<=0: tint.a=0.54+0.46*absf(sin(_age*19))
	_walk.modulate=tint
	_moth.modulate=tint
	_bat.position=_b
	var rig:Node2D=_bat.get_node("Rig")
	var wings=_bat.get_node("Rig/Wings")
	# 两端从同一物理帧还原翼尖位置，避免客机按自己的帧率拍翅。
	_bat.scale=Vector2.ONE*DUEL.BAT_SCALE
	wings.set_pose(s.beat,1.0 if s.dash>0 else 0.0,s.charge)
	rig.transform=Transform2D(s.tilt,Vector2(-s.b_dir,1),0.0,Vector2(0,wings.bob))
	_bat.modulate=Color("a8eeff") if s.freeze>0 and not _burning else Color.WHITE
	queue_redraw()
	_ink.queue_redraw()

func _label(canvas:Node2D,where:Vector2,word:String,size:int,color:Color,alpha:=1.0)->void:
	var width:=TYPE.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var at:=(where+Vector2(-width/2,(TYPE.get_ascent(size)-TYPE.get_descent(size))*0.5)).round()
	canvas.draw_string_outline(TYPE,at,word,HORIZONTAL_ALIGNMENT_LEFT,-1,size,4,Color(INK,alpha*0.94))
	canvas.draw_string(TYPE,at,word,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color(color,alpha))

func _glow(canvas:Node2D,c:Vector2,r:float,col:Color)->void:
	canvas.draw_texture_rect(HALO,Rect2(c-Vector2.ONE*r,Vector2.ONE*2*r),false,col)

func _star(canvas:Node2D,c:Vector2,r:float,col:Color)->void:
	if r<0.55:return
	var p:=PackedVector2Array()
	for i in 8: p.append(c+Vector2.from_angle(i*PI/4)*(r if i%2==0 else r*0.29))
	canvas.draw_colored_polygon(p,col)

func _snow(canvas:Node2D,at:Vector2,r:float,tint:Color,turn:=0.0)->void:
	for i in 6:
		var d:=Vector2.from_angle(i*PI/3+turn)
		canvas.draw_line(at,at+d*r,tint,1.5,true)
		for sign_ in [-1,1]:
			canvas.draw_line(at+d*r*0.57,at+d*r*0.81+d.orthogonal()*r*0.26*sign_,tint,1.2,true)

func _item(p:Vector2,kind:int)->void:
	var c:Color=LOOT[kind]
	p.y+=sin(_age*3.1+kind)*3.5
	_glow(self,p,45,Color(c,0.56))
	draw_circle(p,17,Color(INK,0.93),true,-1,true)
	draw_arc(p,16.3,0,TAU,48,c,1.3,true)
	for j in 2:
		var ang:=_age*1.48+PI*j
		draw_arc(p,19.3,ang,ang+1.9,18,Color(c,0.85),1.2,true)
		_star(self,p+Vector2.from_angle(ang)*19.3,2.9,PAPER)
	draw_set_transform(p)
	match kind:
		1:_snow(self,Vector2.ZERO,10.5,c,-0.52)
		2:
			draw_circle(Vector2.ZERO,9,c,true,-1,true)
			draw_circle(Vector2(4,-3),8,INK,true,-1,true)
			_star(self,Vector2(5,-3),4,PAPER)
		3:
			draw_colored_polygon(PackedVector2Array([Vector2(-8,-6),Vector2(0,-10),Vector2(8,-6),Vector2(7,3),Vector2(0,10),Vector2(-7,3)]),c)
			_star(self,Vector2.ZERO,5,INK)
		4:
			var f:=PackedVector2Array([Vector2(-7,5),Vector2(-5,-4),Vector2(3,-9),Vector2(11,-10),Vector2(8,-3),Vector2(2,-2),Vector2(5,0),Vector2(-3,4)])
			draw_colored_polygon(f,c)
			draw_line(Vector2(-9,10),Vector2(5,-5),PAPER,1.65,true)
		5:
			var v:=PackedVector2Array([Vector2(0,-12),Vector2(8,-2),Vector2(0,11),Vector2(-8,-2)])
			draw_colored_polygon(v,c)
			draw_colored_polygon(PackedVector2Array([v[0],v[1],v[2],Vector2(2,-1)]),Color("a468e6"))
			draw_line(v[3],Vector2(2,-1),PAPER,1.6,true)
			_star(self,Vector2(-3,-5),3.5,PAPER)
		6:
			# 由三片火舌抱住一颗金色晶核。
			var flame:=PackedVector2Array([Vector2(1,-13),Vector2(6,-5),Vector2(6,-2),Vector2(10,-5),Vector2(9,4),Vector2(5,9),Vector2(0,12),Vector2(-7,8),Vector2(-10,2),Vector2(-8,-6),Vector2(-5,-1)])
			draw_colored_polygon(flame,Color("ff3141"))
			draw_colored_polygon(PackedVector2Array([flame[0],flame[1],flame[6],flame[10]]),Color("ff8f44"))
			draw_colored_polygon(PackedVector2Array([Vector2(0,-5),Vector2(4,3),Vector2(0,10),Vector2(-4,3)]),PAPER)
			_star(self,Vector2(-5,-8),2.6,GOLD)
	draw_set_transform(Vector2.ZERO)
	var word:String=DUEL.ITEM_NAMES[kind]
	var half:=TYPE.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x*0.5
	var pos:=(p+Vector2(0,29)).round()
	var plaque:=PackedVector2Array([Vector2(-half-9,0),Vector2(-half-4,-9),Vector2(half+4,-9),
		Vector2(half+9,0),Vector2(half+4,9),Vector2(-half-4,9)])
	for i in plaque.size():plaque[i]+=pos
	draw_colored_polygon(plaque,Color(INK,0.94))
	plaque.append(plaque[0])
	draw_polyline(plaque,Color(c,0.88),1,true)
	draw_string(TYPE,(pos+Vector2(-half,4)).round(),word,HORIZONTAL_ALIGNMENT_LEFT,-1,13,c.lerp(Color.WHITE,0.32))

func _echo(p:Vector2)->void:
	var q:=p+Vector2(0,3.3*sin(_age*3.25+p.x))
	_glow(self,q,41,Color(1,0.76,0.19,0.79))
	draw_circle(q,12,Color("8c402eb8"),true,-1,true)
	draw_arc(q,13.7,0,TAU,42,GOLD,1,true)
	_star(self,q,10,GOLD)
	draw_texture_rect(STAR,Rect2(q-Vector2.ONE*22,Vector2.ONE*44),false)
	_star(self,q+Vector2(11,-9),3.4+sin(_age*3),PAPER)

func _draw()->void:
	if game.page!="match" or _pose.is_empty():return
	var s:=_pose
	for pt in [s.a,s.c]: _echo(pt)
	if s.kind>0:_item(s.loot,s.kind)
	if s.gem!=Vector2.ZERO:_item(s.gem,5)
	if s.ember!=Vector2.ZERO:_item(s.ember,6)
	if _show_m:
		_glow(self,_m,54,Color(1,0.83,0.33,0.47))
		if s.haste>0:
			for i in 4:
				var q:=_m+Vector2(-s.m_dir*(15+i*9),-9+6*i)
				draw_line(q,q-Vector2(s.m_dir*23,0),Color("bdffe2bd"),2,true)
		if s.shield>0 or s.immune>0:
			draw_circle(_m,35,Color(1,0.87,0.49,0.17),true,-1,true)
			draw_arc(_m,35,0,TAU,70,PAPER,1.6,true)
		if s.item==1 and game.am_moth() and s.elbow<=0:
			# 枪柄放在角色身后，朝任意方向瞄准都不会挡住眼睛。
			var aim:Vector2=s.maim
			var muzzle:=_m+aim*42
			draw_line(_m+aim*13,muzzle,INK,9,true)
			draw_line(_m+aim*13,muzzle,ICE,5,true)
			draw_circle(muzzle,9,INK,true,-1,true)
			draw_arc(muzzle,9,0,TAU,24,ICE,1.25,true)
			_snow(self,muzzle,7,Color.WHITE,_age*1.6)
			for j in 5:
				draw_circle(muzzle+aim*(16+j*11),2,Color(ICE,1.0-j*0.13),true,-1,true)
	if _burning and s.freeze<=0 and s.stun<=0:
		_glow(self,_b,75+5*sin(_age*9),Color(1,0.04,0.04,0.66))
		for i in 10:
			var t:=fposmod(_age*1.52+i*0.39,1.0)
			var at:Vector2=_b+Vector2(36*cos(i*2.4+t*1.2),14-56*t)-s.bv*t*0.04
			_star(self,at,sin(t*PI)*3.7,FLAME.lerp(GOLD,t))
	else:_glow(self,_b,59,Color(0.69,0.29,0.92,0.42))
	if s.charge_on>0:
		var end:=DUEL.dash_end(_b,s.aim,s.charge)
		var length:=end.distance_to(_b)
		draw_line(_b,end,Color("632344a3"),8,true)
		draw_line(_b,end,Color("ffb695"),1.6,true)
		for i in ceili(length/27.0):
			var dist:=fposmod(i*27.0+_age*52,27*ceili(length/27.0))
			if dist>length:continue
			var a:Vector2=_b+s.aim*dist
			var side:Vector2=s.aim.orthogonal()
			draw_polyline(PackedVector2Array([a+side*4,a+s.aim*6,a-side*4]),PAPER,1.8,true)
		draw_arc(end,14,0,TAU,32,CORAL,2.0,true)
		draw_arc(end,10,0,TAU,32,PAPER,1.0,true)
		draw_arc(_b,38,-PI/2,TAU*s.charge-PI/2,64,CORAL,3.5,true)
	if s.dash>0:
		for j in [-1,0,1]:
			var trail:Vector2=_b+s.face.orthogonal()*j*13
			var back:Vector2=s.face*minf(_b.distance_to(s.origin),119-abs(j)*37)
			draw_line(trail,trail-back,Color("962649ab"),6,true)
			draw_line(trail,trail-back,Color("ffdfadcb"),2,true)
	if s.fast>0:
		for j in 7:
			var q:=Vector2.from_angle(j*TAU/7+_age*4)
			_star(self,_b+q*39,2.7,LILAC)

func _mark_height(at:Vector2)->float:
	return at.y+(-52+sin(_age*4)*1.7 if at.y>127 else 51.0)

func _player_mark(at:Vector2,who:Color,tag:String,moth:=false)->void:
	var p:=Vector2(at.x,_mark_height(at))
	# 贴身时优先让出蝙蝠状态和扣血数字的位置，肘击就绪仍能从下栏看到。
	if moth and _burning and absf(_m.x-_b.x)<88 and absf(p.y-_mark_height(_b))<28:
		if at.y>127 and at.y<438:p.y=at.y+51
		else:tag=""
	p.x=clampf(p.x,46,914)
	var top:=p.y<at.y
	var y:=1.0 if top else -1.0
	var arrow:=p+Vector2(0,y*13)
	var tri:=PackedVector2Array([arrow+Vector2(-5,0),arrow+Vector2(5,0),arrow+Vector2(0,y*6)])
	_ink.draw_colored_polygon(tri,who)
	if tag!="":
		var width:=TYPE.get_string_size(tag,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x*0.5+11
		p.x=clampf(p.x,width+5,955-width)
		var panel:=PackedVector2Array([Vector2(-width,0),Vector2(-width+7,-11),Vector2(width-7,-11),Vector2(width,0),Vector2(width-7,11),Vector2(-width+7,11)])
		for j in panel.size():panel[j]+=p
		_ink.draw_colored_polygon(panel,Color(INK,0.93))
		panel.append(panel[0])
		_ink.draw_polyline(panel,who,1,true)
		_ink.draw_string(TYPE,(p+Vector2(11-width,4)).round(),tag,HORIZONTAL_ALIGNMENT_LEFT,-1,13,PAPER)

func _burn_impact()->void:
	var t:=1.0-_burn_hit/0.70
	var spread:=1.0-pow(1.0-t,3.0)
	var flash:=1.0-smoothstep(0.0,0.30,t)
	_glow(_ink,_burn_at,81,Color(1.0,0.06,0.03,flash))
	_star(_ink,_burn_at,flash*29,PAPER)
	_ink.draw_arc(_burn_at,11+spread*41,0,TAU,72,Color(CORAL,1.0-spread),2.2,true)
	for i in 16:
		var d:=Vector2.from_angle(i*2.4)
		var p:=_burn_at+d*spread*(34+i*13%41)+Vector2(0,54*t*t-37*spread)
		var tint:=Color([PAPER,GOLD,FLAME][i%3],1.0-t*t)
		_star(_ink,p,(1-t)*5.2,tint)
	var y:=1.0 if _burn_at.y<148 else -1.0
	var offset:=Vector2(_burn_side*(44+27*spread),y*(20+43*spread))
	var at:=(_burn_at+offset).clamp(Vector2(20,79),Vector2(940,486))
	_label(_ink,at,"-1",26,CORAL,1.0-smoothstep(0.64,1,t))

func _front()->void:
	if game.page!="match" or _pose.is_empty():return
	var s:=_pose
	var mine:bool=game.am_moth()
	if s.ice_left>0:
		var axis:Vector2=s.ice_v.normalized()
		for j in 6:
			var q:Vector2=s.ice-axis*6*j
			_ink.draw_circle(q,7-j,Color(ICE,0.8-j*0.125),true,-1,true)
		_glow(_ink,s.ice,37,Color(ICE,0.88))
		_snow(_ink,s.ice,13,Color.WHITE,_age*6)
	if s.freeze>0:
		var shape:=PackedVector2Array()
		for j in 8:
			shape.append(_b+Vector2.from_angle(PI*j/4.0+0.1)*Vector2(42,38))
		_ink.draw_colored_polygon(shape,Color("70deff22") if _burning else Color("70deff75"))
		for j in 8:
			_ink.draw_line(shape[j],shape[(j+1)%8],ICE,1.75,true)
			_ink.draw_line(shape[j],_b+Vector2(-7,5),Color(0.87,1,1,0.43),1,true)
		_snow(_ink,_b+Vector2(14,8),13,PAPER)
	elif s.stun>0:
		for j in 4:
			var q:=Vector2.from_angle(j*PI*0.5+_age*6)
			_star(_ink,_b+Vector2(0,-26)+q*Vector2(25,6),4.5,GOLD)
	if _show_m:
		if s.floor==0:
			var p:=_m+Vector2(0,27)
			for side in [-1,1]:
				var v:=PackedVector2Array([p+Vector2(side,0),p+Vector2(side*12,-5),p+Vector2(side*8,1),p+Vector2(side,2)])
				if s.flap>0:_ink.draw_colored_polygon(v,GOLD)
				_ink.draw_polyline(v,Color(PAPER,0.94 if s.flap>0 else 0.54),1.4,true)
		if s.elbow>0:
			var t:float=1.0-s.elbow/0.26
			var k:=sin(t*PI)
			var d:Vector2=s.e_dir
			var normal:=Vector2(-d.y,d.x)
			if d.x<0:normal=-normal
			var shoulder:=_m+d*(11+9*k)+normal*8
			var elbow:=shoulder+d*(7+12*k)+normal*(7-10*k)
			var end:=elbow-d*10-normal*9
			for j in 2:
				var c:=Color("ad716b") if j==0 else Color("ffe9cc")
				_ink.draw_line(shoulder,elbow,c,9-3*j,true)
				_ink.draw_line(elbow,end,c,9-3*j,true)
				_ink.draw_circle(elbow,4.5-1.5*j,c,true,-1,true)
			_ink.draw_arc(_m,39+k*9,d.angle()-1.3+t,d.angle()+1.15,30,Color(GOLD,k),4,true)
	if s.fx_age<0.41 and s.fx!=13 and (_show_m or s.fx in [2,8,12]):
		var t:=clampf(s.fx_age/0.41,0,1)
		var tint:=GOLD
		if s.fx in [4,8]:tint=ICE
		if s.fx in [2,5]:tint=LILAC
		if s.fx==11:tint=CORAL
		if s.fx==12:tint=FLAME
		for j in 10:
			var q:=Vector2.from_angle(j*2.4)*((24+(j*23)%32)*sqrt(t)+5)
			_star(_ink,s.fx_at+q,(1-t)*(3+(j%3)),Color(tint,1-t))
		_ink.draw_arc(s.fx_at,10+38*t,0,TAU,56,Color(tint,1-t),2.0,true)
	if s.countdown>0.0:return
	var bat_caption:=""
	if s.freeze>0:bat_caption="冰冻 %.1f"%s.freeze
	elif s.stun>0:bat_caption="眩晕 %.1f"%s.stun
	elif _burning:bat_caption="赤焰 %.1f 秒"%maxf(0.1,s.red)
	elif s.charge_on>0:bat_caption="蓄力 %d%%"%roundi(s.charge*100.0)
	elif not mine and _age<5.4:bat_caption="你"
	if not mine or bat_caption!="":_player_mark(_b,ICE if s.freeze>0 else GOLD if s.stun>0 else FLAME if _burning else LILAC,bat_caption)
	if mine:
		var caption:=""
		if s.elbow_cd<=0.0 and (_m.distance_to(_b)<=DUEL.ELBOW or s.arm>0):caption="左键肘击"
		elif s.invis>0:caption="隐身 %.1f"%s.invis
		elif _age<5.4:caption="你"
		if _burn_hit<=0:_player_mark(_m,GOLD,caption,true)
	if _burn_hit>0.0 and _show_m:_burn_impact()
	if _tip_t>0.0:
		_label(_ink,Vector2(480,81),_tip,15,GOLD if mine else LILAC,minf(1,_tip_t*3))
