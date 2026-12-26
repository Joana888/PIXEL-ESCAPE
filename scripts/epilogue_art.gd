extends Node2D
## 对话与落幕。气泡和菜单按 960 × 540 逻辑画幅绘制，跟随角色与窗口缩放。
const FONT:=preload("res://assets/fonts/serif.ttf")
const GLOW:=preload("res://assets/props/glow.png")
const GOLD:=Color("ffdaa0")
const MILK:=Color("fff1d3")
const ROSE:=Color("ca4d62")
const INK:=Color("4f2944")
var shade:=GradientTexture2D.new()
@onready var e=get_parent()

func _ready()->void:
	shade.width=8
	shade.height=256
	shade.fill_to=Vector2(0,1)
	shade.gradient=Gradient.new()
	shade.gradient.colors=PackedColorArray([Color("20173000"),Color("201730ab"),Color("160f24d6")])
	shade.gradient.offsets=PackedFloat32Array([0,0.52,1])

func _word(s:String,p:Vector2,px:int,c:Color)->void:
	var base:=p.y+(FONT.get_ascent(px)-FONT.get_descent(px))*0.5
	var pen:=Vector2(roundf(p.x)-220,roundf(base))
	draw_string(FONT,pen+Vector2(0,1.5),s,HORIZONTAL_ALIGNMENT_CENTER,440,px,Color("24132d",0.69*c.a))
	draw_string(FONT,pen,s,HORIZONTAL_ALIGNMENT_CENTER,440,px,c)

func _light(at:Vector2,r:float,col:Color)->void:
	draw_texture_rect(GLOW,Rect2(at-Vector2.ONE*r,Vector2.ONE*2*r),false,col)

func _star(at:Vector2,r:float,col:Color)->void:
	if r<0.95:
		draw_circle(at,r,col,true,-1,true)
		return
	var pts:=PackedVector2Array()
	for i in 8:
		pts.append(at+Vector2.from_angle(i*PI*0.25)*Vector2(0.82,1.0)*r*(1.0 if i%2==0 else 0.32))
	draw_colored_polygon(pts,col)
	pts.append(pts[0])
	draw_polyline(pts,col,0.65,true)

func _heart(at:Vector2,r:float,col:Color)->void:
	if r<1.0:return
	var pts:=PackedVector2Array()
	for i in 48:
		var a:=TAU*i/48.0
		var y:=13.0*cos(a)-5*cos(2*a)-2*cos(3*a)-cos(4*a)
		pts.append(at+Vector2(16*pow(sin(a),3),-y-2)*r/16.0)
	draw_colored_polygon(pts,col)
	pts.append(pts[0])
	draw_polyline(pts,col,0.85,true)
	if r>12:draw_arc(at+Vector2(-0.48,-0.37)*r,r*0.28,3.41,4.54,12,Color("ffb59e",col.a),1.85,true)

func _shell(width:float,height:float,off:Vector2,tint:Color)->void:
	# 在椭圆底部直接接入指向耳尖的弧线，气泡外沿是一条完整的轮廓。
	var ring:=PackedVector2Array()
	for i in 80:
		var angle:=TAU*i/80
		if i>22 and i<29:continue
		if i==29:
			ring.append(off+Vector2(-width*0.265,height*1.28))
			ring.append(off+Vector2(-width*0.58,height*1.63))
			ring.append(off+Vector2(-width*0.49,height*1.17))
		ring.append(off+Vector2.from_angle(angle)*Vector2(width,height))
	draw_colored_polygon(ring,tint)
	ring.append(ring[0])
	draw_polyline(ring,tint,1.0,true)

func _bubble(kind:int,age:float,strength:=1.0)->void:
	if age<=0.0 or strength<0.008:return
	var pos:Vector2=e.bubble_center()
	var u:=smoothstep(0.0,0.24,age)
	var pop:float=(0.52+0.48*u+0.15*sin(PI*u))*strength
	if kind==0 and e.hover and e.step==e.Step.SILENCE:pop*=1.065
	if kind==1:pop*=1.0+0.036*sin(age*6.3)
	var w:=56.0 if kind==0 else 37.0
	var h:=29.0 if kind==0 else 31.0
	_light(pos,96,Color(GOLD,0.36*u*strength))
	draw_set_transform(pos+Vector2(0,(1.0-pop)*27.0),-0.19*sin(PI*u) if kind==2 else -0.035,Vector2.ONE*pop)
	_shell(w+1,h+1,Vector2(0,3.0),Color("3b203d",0.38*strength))
	_shell(w,h,Vector2.ZERO,Color("f1bf97",strength))
	_shell(w-0.8,h-1.1,Vector2(0,-1.0),Color("fff1d3",strength))
	match kind:
		0:
			# 逐点排出中文省略号“……”，不用依赖字体把点放在基线上还是中线。
			for i in 6:
				var d:=smoothstep(0.08+0.091*i,0.20+0.091*i,age)
				if d>0.001:
					var x:float=(i-2.5)*9.5+(-1.5 if i<3 else 1.5)
					draw_circle(Vector2(x,2-3*d),2.65,Color(INK,d*strength),true,-1,true)
		1:_heart(Vector2(0,-1),17.8,Color(ROSE,strength))
		2:
			var mark:=Color("ac3949",strength)
			draw_line(Vector2(0,-16),Vector2(0,2),mark,6,true)
			draw_circle(Vector2(0,-16),3.8,mark,true,-1,true)
			draw_circle(Vector2(0,2),3,mark,true,-1,true)
			draw_circle(Vector2(0,12),3.8,mark,true,-1,true)
	draw_set_transform(Vector2.ZERO)

func _sparkle()->void:
	var time:float=e.t
	if time<0.78 or time>1.91:return
	var k:=smoothstep(0.78,1.91,time)
	var p:Vector2=e.g.boss
	var f:=sin(PI*k)
	_light(p,148,Color(MILK,0.97*exp(-pow((time-1.12)/0.21,2))))
	for i in 16:
		var q:=p+Vector2.from_angle(i*2.4+k*0.46)*(25.0+64*k+9*(i%3))
		if f>0.035:_star(q,(2+i%4)*f,Color(GOLD,0.92*f))

func _item(label:String,p:Vector2,px:int,active:bool,alpha:float)->void:
	var c:=Color(GOLD if active else MILK,alpha*(1.0 if active else 0.80))
	if active:
		var d:=label.length()*px*0.5+15+1.7*sin(e.beat*2.4)
		for side in [-1,1]:
			var a:=p+Vector2(side*d,0)
			_star(a,4.9,c)
			draw_line(a+Vector2(8*side,0),a+Vector2(23*side,0),Color(GOLD,0.61*alpha),1,true)
	_word(label,p,px,c)

func _ending()->void:
	var f:=smoothstep(0.0,0.62,e.t)
	var title:="灯 火 穿 云" if e.choice==0 else "To be continued..."
	var y:=359.0+(1-f)*12
	_word(title,Vector2(480,y),34,Color(MILK,f))
	var half:=0.5*FONT.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,34).x+24
	for side in [-1,1]:
		var p:=Vector2(480+side*half,y)
		_star(p,5.0,Color(GOLD,f))
		draw_line(p+Vector2(side*10,0),p+Vector2(side*64*f,0),Color(GOLD,0.53*f),1,true)
	var stats:="本次重生  %d      ·      擦弹  %d      ·      交战  %d 秒"%[GameInput.deaths,e.g.grazes,ceili(e.g.elapsed)]
	if not e.g.preview_ending:_word(stats,Vector2(480,408),15,Color(MILK,f*0.81))
	var a:=smoothstep(0.10,0.48,e.t)
	_item("重选一次",e.again_box().get_center(),18,e.result_item==0,a)
	_item("返回标题",e.home_box().get_center(),18,e.result_item==1,a)

func _draw()->void:
	var t:float=e.t
	draw_texture_rect(shade,Rect2(0,270,960,270),false,Color(1,1,1,smoothstep(0.4,1.95,e.g.age)))
	if e.step==e.Step.SHRINK:
		_sparkle()
		return
	if e.step==e.Step.SILENCE:
		_bubble(0,t)
		var alpha:=smoothstep(0.52,1.06,t)
		_word("点击气泡    /    Enter",Vector2(480,383),17,Color(GOLD if e.hover else MILK,alpha))
	elif e.step==e.Step.CHOOSE:
		_bubble(0,1.0)
		var k:=smoothstep(0.0,0.23,t)
		for i in 2:
			_item("交个朋友" if i==0 else "赶跑它",e.choice_box(i).get_center()+Vector2(0,(1-k)*9),23,e.choice==i,k)
		_word("←  →  选择       Enter  确认",Vector2(480,454),14,Color(MILK,0.7*k))
	else:
		var a:float=e.reaction
		if e.choice==0:
			_bubble(1,a-0.53)
			if a>0.55 and a<2.95:
				for i in 5:
					var u:=clampf((a-0.60-i*0.25)/1.3,0,1)
					if u<=0.02 or u>=0.985:continue
					var side:=1 if i%2==0 else -1
					var p:Vector2=e.bubble_center()+Vector2(side*(32+42*u+9*sin(u*PI+i)),9-74*u)
					_heart(p,(4.4+i%3)*sin(PI*u),Color("ff9d9e",sin(PI*u)))
		else:
			_bubble(2,a,1.0-smoothstep(0.81,1.08,a))
			if a>=1.30 and a<2.64:
				for i in 19:
					var u:=clampf((a-1.22-i*0.019)/1.09,0,1)
					var p:=Vector2(608,237).bezier_interpolate(Vector2(720,347),Vector2(810,50),Vector2(1110,102),u*u)
					p.y+=sin(i*15.0)*i*0.72
					_star(p,3.6-i*0.15,Color(GOLD,(1-i*0.05)*smoothstep(1.30,1.82,a)))
		if e.step==e.Step.FINISH:_ending()
