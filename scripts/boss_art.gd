extends Node2D
## 空战单独绘制。己方为金色流光，危险物有深色外缘、珊瑚红光晕和白芯。
const GLOW := preload("res://assets/props/glow.png")
const GOLD := Color("ffe49e")
const MINT := Color("acfff4")
const CRIMSON := Color("ff4c72")
const VIOLET := Color("d878ff")
var frames:Array[Texture2D]=[]
var sparks:Array[Vector4]=[]
var colors:Array[Color]=[]
var marks:Array[Vector3]=[]
var moth:=Sprite2D.new()
var below:=Node2D.new()
var tick:=0.0
var after:=0.0
var face:=1.0
@onready var fight=get_parent()

func _ready() -> void:
	z_index=3
	for i in 12:
		frames.append(load("res://assets/characters/moth_%02d.png"%i))
	add_child(below)
	below.z_as_relative=false
	below.z_index=-2
	below.draw.connect(_sky)
	add_child(moth)
	moth.z_index=-1
	moth.scale=Vector2.ONE*0.158
	moth.texture=frames[0]
	GameInput.dress(moth)

func scatter(p:Vector2,n:int,c:Color) -> void:
	for i in mini(n,230-sparks.size()):
		var angle:=i*2.4+0.21*sparks.size()
		sparks.append(Vector4(p.x,p.y,angle,0.0))
		colors.append(c)

func _process(dt:float) -> void:
	if fight.struck_bat:
		moth.position=fight.hero+Vector2(-3*face,-9.5)
		below.queue_redraw()
		queue_redraw()
		return
	tick+=dt
	for i in range(sparks.size()-1,-1,-1):
		sparks[i].w+=dt
		if sparks[i].w>=0.40:
			sparks.remove_at(i)
			colors.remove_at(i)
	for i in range(marks.size()-1,-1,-1):
		marks[i].z+=dt
		if marks[i].z>0.24:marks.remove_at(i)
	after-=dt
	if after<=0 and fight.mode!=fight.Mode.LOST and fight.mode!=fight.Mode.DAWN:
		marks.append(Vector3(fight.hero.x,fight.hero.y,0))
		after=0.014 if fight.dash>0 else 0.045
	if absf(fight.hero.x-fight.boss.x)>12.0:
		face=1.0 if fight.hero.x<fight.boss.x else -1.0
	moth.flip_h=face>0
	moth.position=fight.hero+Vector2(-3*face,-9.5)
	if fight.mode!=fight.Mode.DAWN:
		moth.rotation=lerp_angle(moth.rotation,clampf(fight.velocity.y*0.00054,-0.25,0.25)*face if fight.mode==fight.Mode.DUEL else 0.0,1-exp(-dt*14))
	moth.texture=frames[int(tick*23)%12]
	moth.modulate.a=0.65+0.35*cos(tick*23) if fight.safe>0 and fight.mode==fight.Mode.DUEL else 1.0
	below.queue_redraw()
	queue_redraw()

func _halo(layer:Node2D,p:Vector2,size:float,col:Color) -> void:
	layer.draw_texture_rect(GLOW,Rect2(p-Vector2.ONE*size*0.5,Vector2.ONE*size),false,col)

func _sky() -> void:
	for i in 68:
		var p:=Vector2(fposmod(i*268.3-tick*(3.0+i%11),990)-15,fposmod(i*147.37+11*sin(i+tick*0.57),540))
		var a:=0.13+0.12*sin(tick*2+i)
		below.draw_circle(p,0.85+0.4*(i%3),Color("ffe3ab",a),true,-1,true)
		if i%3==0:_halo(below,p,27,Color(GOLD,0.7*a))
	var hero:Vector2=fight.hero
	if not fight.struck_bat: _halo(below,hero,86,Color("ffe8a872"))
	if fight.mode==fight.Mode.DAWN:
		var rise:=smoothstep(0,2,fight.age)
		below.draw_rect(Rect2(0,0,960,540),Color("df7b79",0.12*rise))
		_halo(below,Vector2(480,216),740,Color("ffcea4",rise*0.71))
		_halo(below,fight.boss,264,Color("ffdfa4",rise*0.85))
		_halo(below,hero,234,Color("ffe8b4",rise*0.68))
	if fight.mode!=fight.Mode.DUEL:return
	var t:float=fight.move_age
	match fight.attack:
		fight.Pattern.DIVE:
			_flight_path(t)
		fight.Pattern.GATE:
			var second:bool=fight.phase>1 and t>=fight.GATE_FIRST
			var when_due:float=fight.GATE_SECOND if second else fight.GATE_FIRST
			if t<when_due:
				var y:float=fight.gate_return if second else fight.gate_y
				var gap:float=fight.gate_gap
				var alpha:=clampf(1.0-(when_due-t)*0.65,0.3,1.0)
				for part in [Vector2(56,y-gap),Vector2(y+gap,525)]:
					below.draw_line(Vector2(950,part.x),Vector2(950,part.y),Color(VIOLET if second else CRIMSON,alpha),6)
				for d in [-1,1]:
					var h:float=y+d*gap
					below.draw_dashed_line(Vector2(795,h),Vector2(950,h),Color(MINT,0.82),1.2,7)
					_opening_mark(below,Vector2(950,h),-d)
		fight.Pattern.NEEDLES:
			if t<0.64:
				var v:Vector2=fight.boss.direction_to(fight.aim)
				below.draw_dashed_line(fight.boss,fight.boss+v*1160,Color(CRIMSON,0.35+t),2,9)
				below.draw_arc(fight.aim,34-27*t,0,TAU,28,Color("ff9f9f"),1.5,true)

# 先给出整条路线。实线对应胸口的行进轨迹，浅色带提醒玩家给翅膀留出余量。
# 所有图形都在弹幕与角色之后绘制，经过的路段会退去。
const AMBER := Color("ff913f")
const PEACH := Color("ffcb82")
const ROUTE_INK := Color("341735")

func _pointer(at:Vector2,v:Vector2,tint:Color,alpha:float,scale:float) -> void:
	var a:=v*scale
	var b:=a.orthogonal()
	var shape:=PackedVector2Array([at-a*0.64-b*0.70,at+a*0.28,at-a*0.64+b*0.70])
	below.draw_polyline(shape,Color(ROUTE_INK,0.90*alpha),5.2,true)
	below.draw_polyline(shape,Color(tint,alpha),2.65,true)

func _ribbon(route:PackedVector2Array,radius:float,opacity:float) -> void:
	# 两头封成半圆，提醒玩家也要避开折返点和终点外侧的翼尖。
	var tint:=Color(AMBER,opacity)
	below.draw_polyline(route,tint,radius*2.0,true)
	for i in [0, -1]:
		var tip:Vector2=route[i]
		var inward:Vector2=route[1 if i==0 else -2]-tip
		var edge:=inward.angle()+PI/2
		var cap:=PackedVector2Array()
		for j in 25:
			cap.append(tip+Vector2.from_angle(edge+PI*j/24.0)*radius)
		below.draw_colored_polygon(cap,tint)

func _flight_path(t:float) -> void:
	var kick:float=fight.DIVE_START
	var turn:float=fight.DIVE_TURN
	var y:float=fight.aim.y
	var tip:Vector2=fight.aim
	# 去程的红色箭头始终朝左，飞过后缩短预警范围。
	if t<turn:
		var right:float=fight.origin.x if t<kick else fight.boss.x
		var weight:=minf(1.0,0.46+t*0.78)
		var extent:=minf(948,right+100)
		below.draw_rect(Rect2(0,y-62,extent,106),Color(CRIMSON,weight*0.21))
		for d in [-1,1]:
			var h:float=y-9.0+53.0*d
			below.draw_dashed_line(Vector2(0,h),Vector2(extent,h),Color("ff8295",weight*0.93),1.3,9)
		below.draw_line(tip,Vector2(right,y),Color(CRIMSON,weight*0.83),2.6,true)
		for i in 10:
			var x:float=tip.x+fposmod(74.0*i-t*205.0,740.0)
			if x<right-15.0:
				_pointer(Vector2(x,y),Vector2.LEFT,Color("ffb5bd"),weight,10)
	# 返程从蓄力第一帧就可见。橙色箭头沿弧线向右移动，接近折返点时加亮。
	var u:float=fight.return_progress()
	var glow:=smoothstep(kick-0.16,turn,t)
	var strength:float=(0.80+0.20*glow)*(1.0-smoothstep(0.97,1.0,u))
	if strength<0.01:return
	var route:=PackedVector2Array()
	for i in 65:
		route.append(fight.return_point(lerpf(u,1.0,i/64.0)))
	_ribbon(route,166.0,(0.045+glow*0.029)*strength)
	_ribbon(route,88.0,(0.038+glow*0.031)*strength)
	_ribbon(route,39.0,0.078*strength)
	below.draw_polyline(route,Color(ROUTE_INK,0.89*strength),5.5,true)
	below.draw_polyline(route,Color(AMBER,strength),2.6,true)
	for i in 10:
		var f:=fposmod(0.10*i+t*0.295,1.0)
		if f<u+0.022 or f>0.971: continue
		var p:Vector2=fight.return_point(f)
		var v:=p.direction_to(fight.return_point(f+0.002))
		_pointer(p,v,PEACH,strength,11)
	if t<turn:
		# 左侧圆圈随冲撞倒数收拢。
		var time_left:=1.0-clampf(t/turn,0,1)
		below.draw_arc(tip,17,0,TAU,40,Color(ROUTE_INK,0.91),5,true)
		below.draw_arc(tip,17,-PI/2,-PI/2+TAU*time_left,40,Color("ff9a7b"),2.4,true)
		below.draw_arc(tip,18+24*time_left,0,TAU,48,Color(PEACH,0.56),1.5,true)
	var end:Vector2=fight.return_finish
	for i in 4:
		var angle:=PI*(i*0.5+0.06)
		below.draw_arc(end,15,angle,angle+1.19,10,Color(PEACH,strength),2,true)
	_halo(below,end,58,Color(AMBER,0.56*strength))

func _opening_mark(layer:Node2D,p:Vector2,d:int) -> void:
	var end:=p+Vector2(0,19*d)
	var arrow:=PackedVector2Array([end+Vector2(-5,-4*d),end,end+Vector2(5,-4*d)])
	layer.draw_polyline(arrow,Color("322246"),4,true)
	layer.draw_polyline(arrow,MINT,1.9,true)

func _draw() -> void:
	var hero:Vector2=fight.hero
	for q in marks:
		var f:=1-q.z/0.24
		var p:=Vector2(q.x,q.y)
		if fight.dash>0 or fight.dash_wait>1.0:
			draw_texture_rect(moth.texture,Rect2(p+Vector2(36*face,-49),Vector2(-81*face,81)),false,Color(MINT,0.39*f))
		else:
			draw_circle(p-Vector2(20*face,0),2.5*f,Color(GOLD,0.60*f),true,-1,true)
	for i in sparks.size():
		var q:=sparks[i]
		var u:=q.w/0.40
		var v:=Vector2.from_angle(q.z)
		var p:=Vector2(q.x,q.y)+v*(13+18*absf(sin(11*q.z)))*u*(2-u)+Vector2(0,12*u*u)
		draw_line(p,p+v*(1.0-u)*6,Color(colors[i],1-u),1.75,true)
	if fight.blast_age<0.62:
		var t:float=fight.blast_age/0.62
		for i in 3:
			draw_arc(fight.blast_at,24+925*t*(2.0-t)*(1-i*0.135),0,TAU,120,Color(MINT if i==1 else GOLD,(1-t)*0.85),2.0+2*i,true)
	for q in fight.friendly:
		var v:Vector2=q.vel.normalized()
		_halo(self,q.pos,29,Color("ffcb54ae"))
		draw_line(q.pos-v*23,q.pos,Color("ffc46993"),3.1,true)
		draw_line(q.pos-v*10,q.pos,Color("fff8d3"),2.3,true)
		draw_circle(q.pos,3.5,GOLD,true,-1,true)
		draw_circle(q.pos,2.0,Color.WHITE,true,-1,true)
	for q in fight.enemy:
		var p:Vector2=q.pos
		var c:=VIOLET if q.kind==1 or q.kind==4 else CRIMSON
		var r:float=q.size
		_halo(self,p,r*5.0,Color(c,0.59))
		if q.kind==2:
			var v:Vector2=q.vel.normalized()
			draw_line(p-v*22,p,c,3.0,true)
			draw_line(p-v*13,p,Color.WHITE,1.0,true)
		draw_circle(p,r+1.45,Color("46143d"),true,-1,true)
		draw_circle(p,r,c,true,-1,true)
		draw_circle(p,r-1.7,Color("962253") if q.kind!=1 and q.kind!=4 else Color("74379e"),true,-1,true)
		draw_circle(p,r*0.45,Color("fff3ec"),true,-1,true)
		if q.opening!=0:_opening_mark(self,p,q.opening)
	if fight.mode==fight.Mode.CONTACT and fight.impact.age<fight.impact.HOLD:
		_draw_core(hero)
		return
	if fight.mode!=fight.Mode.DUEL and fight.mode!=fight.Mode.CHANGE:return
	if fight.safe>0:
		draw_arc(hero,26.0,0,TAU,42,Color(MINT,clampf(fight.safe*3,0,0.85)),1.8,true)
		_halo(self,hero,64,Color(MINT,0.30))
	if Input.is_action_pressed("focus"):
		draw_arc(hero,11,0,TAU,40,MINT,1.0,true)
	_draw_core(hero)

func _draw_core(hero:Vector2) -> void:
	draw_circle(hero,6.5,Color("3a1636"),true,-1,true)
	draw_circle(hero,5,Color("ffc346"),true,-1,true)
	draw_circle(hero,2.9,Color("fffdfa"),true,-1,true)
