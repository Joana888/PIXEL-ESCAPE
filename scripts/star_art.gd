extends Node2D
## 星芒的十个折面共用一个中心，着地时让薄纸向两侧散开。
const GLOW:=preload("res://assets/props/glow.png")
const ISLAND:=preload("res://assets/props/island_blue_a.png")
const FONT:=preload("res://assets/fonts/serif.ttf")
const PEARL:=[Color("fffcda"),Color("a8d9ea"),Color("f6fcff"),Color("8bb8d8"),Color("c6efff"),Color("fffbe0"),Color("d2f0ff"),Color("fffde9"),Color("e7ffff"),Color("b5e2f2")]
const HONEY:=[Color("ffe29a"),Color("ffad4f"),Color("fff0bb"),Color("ec7935"),Color("ffc14e"),Color("ffed9b"),Color("feaf49"),Color("ffefae"),Color("fffbcf"),Color("ffc754")]
var g
func _ready() -> void:
	g=get_parent()
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func _bloom(p:Vector2,w:float,h:float,c:Color) -> void:
	draw_texture_rect(GLOW,Rect2(p-Vector2(w,h),Vector2(w,h)*2),false,c)

func _spark(p:Vector2,r:float,c:Color) -> void:
	if r<0.60 or c.a<0.02:return
	var tips:=PackedVector2Array()
	for i in 8:
		tips.append(p+Vector2.from_angle(i*PI/4.0)*r*(1.0 if i%2==0 else 0.25))
	draw_colored_polygon(tips,c)

func _star(s:Dictionary,alpha:float) -> void:
	var t:float=g.clock+s.phase
	var pulse:=0.5+0.5*sin(t*3.2)
	var flash:=maxf(0.0,1.0-(g.clock-s.lit)/0.55)
	var ready:bool=g.mode==g.Mode.READY
	var close:bool=s.row==g.launch_row+1 or s.id==g.side_hint
	var r:float=(s.r-5.0)*(1.0+flash*0.11)
	if not close and not s.gold:r*=0.83 if not g.recovering else 0.94
	if ready and s.id==2:r*=1.14
	var p:=Vector2(s.x,g.sy(s.h)+r*0.47)
	var gold:bool=s.gold
	if s.id==g.side_hint or (g.recovering and s.row<=g.launch_row and s.h<g.height and absf(s.x-g.x)<230.0):
		_bloom(p,r*2.9,r*1.6,Color("7cebd8",0.65*alpha))
	var light:=Color("ffb44e") if gold else Color("acecff")
	var edge:=Color("fff6be") if gold else Color("fff2bb")
	var base:=Color("aa491e") if gold else Color("48558c")
	var colors:Array=HONEY if gold else PEARL
	_bloom(p,r*2.25,r*2.0,Color(base,0.48*alpha))
	_bloom(p,r*(2.5+pulse*0.45),r*2.3,Color(light,(0.69+pulse*0.2)*alpha))
	_bloom(p,r*2.0,r*0.21,Color(edge,0.91*alpha))
	if flash>0.0:draw_arc(p,r*(2.0-flash),0.0,TAU,48,Color(edge,alpha*flash),1.4,true)
	draw_set_transform(p,0.085*sin(t*2.1),Vector2.ONE*r)
	var pts:=PackedVector2Array()
	for j in 10:
		pts.append(Vector2.from_angle(-PI*0.5+j*PI*0.2)*(1.0 if j%2==0 else 0.50))
	var rim:=pts.duplicate()
	rim.append(pts[0])
	draw_polyline(rim,Color(base,0.7*alpha),0.155,true)
	var center:=Vector2(-0.06,-0.09)
	for j in 10:
		var tri:=PackedVector2Array([center,rim[j],rim[j+1]])
		draw_colored_polygon(tri,Color(colors[j],alpha))
	draw_polyline(rim,Color(edge,alpha),0.07,true)
	draw_set_transform(Vector2.ZERO)
	_bloom(p-Vector2(r*0.08,r*0.12),r*0.92,r*0.92,Color("fffbe0",alpha*0.92))
	_spark(p-Vector2(r*0.07,r*0.14),r*(0.24+pulse*0.12),Color("fffef2",alpha))
	for side in [-1.0,1.0]:
		var a:=p+Vector2(side*r*1.11,-r*0.35)
		var b:=p+Vector2(side*r*1.45,2.0)
		if gold:
			for j in 2:
				var wing:=PackedVector2Array([a+Vector2(-side*4,3+j*6),a+Vector2(side*16,-4+j*9),a+Vector2(side*9,4+j*7),a+Vector2(-side*4,6+j*6)])
				draw_colored_polygon(wing,Color("fff2b4",alpha))
			b+=Vector2(side*12,-11)
		_spark(b+Vector2(0,sin(t*2.4+side)*5.0),1.9+1.6*pulse,Color(edge,alpha))
		draw_circle(a+Vector2(side*2,16+3*cos(t+side)),1.15,Color(light,alpha),true,-1,true)

func _trace(a:Vector2,b:Vector2,alpha:float) -> void:
	var bend:=Vector2((b.x-a.x)*0.14,14)
	for i in range(1,19):
		var u:=i/19.0
		var p:=a.lerp(b,u)+bend*sin(PI*u)
		if p.distance_squared_to(a)<1300 or p.distance_squared_to(b)<1300:continue
		var k:=pow(0.5+0.5*cos((u-g.clock*0.87)*TAU),4.0)
		draw_circle(p,0.8+0.68*k,Color("fff2c6",alpha*(0.32+k*0.52)),true,-1,true)

func _link(p:Vector2,progress:float,alpha:float) -> void:
	var lamp:Vector2=g.sky.lamp_position()
	var curve:=PackedVector2Array()
	for i in 39:
		var u:=i/38.0
		var v:=p.bezier_interpolate(p+Vector2(-72,16),lamp+Vector2(38,6),lamp,u)
		var hit:=clampf(1.0-absf(u-progress)*5.0,0,1)
		curve.append(v)
		if i%4==0 or hit>0.4:
			_spark(v,1.7+hit*2.3,Color("fff0ba",alpha*(0.86+0.14*hit)))
		if hit>0.70:_bloom(v,17,17,Color("ffe6a6",alpha*hit*0.7))
	draw_polyline(curve,Color("ffebb8",0.37*alpha),1.0,true)

func _burst(s:Dictionary) -> void:
	var u:float=(g.clock-s.t)/0.68
	var fade:=1.0-u*u
	var p:=Vector2(s.x,g.sy(s.h)+9)
	if s.beacon:_link(p,clampf(u*1.65,0,1),fade)
	var light:=Color("ffca66") if s.gold else Color("b9f6ff")
	_bloom(p,100,51,Color(light,0.87*fade))
	draw_set_transform(p,0,Vector2(1.0,0.27))
	draw_arc(Vector2.ZERO,24+48*sqrt(u),0,TAU,42,Color(light,fade*0.72),2.7,true)
	draw_set_transform(Vector2.ZERO)
	for i in 13:
		var v:=Vector2.from_angle(i*2.4+0.53)
		var off:=v*(18+sqrt(u)*(25+(i*17)%46))*Vector2(1.0,0.75)
		off.y+=50*u*u-24*u
		_spark(p+off,(2.3+(i%4))*fade,Color(light if i%2 else Color("fff7ce"),fade))
	var txt:="+%d"%s.gain
	var pos:=p+Vector2(-80,-6-48*u)
	draw_string_outline(FONT,pos,txt,HORIZONTAL_ALIGNMENT_CENTER,160,23,4,Color("32234b",fade*0.88))
	draw_string(FONT,pos,txt,HORIZONTAL_ALIGNMENT_CENTER,160,23,Color("ffed99" if s.gold else "ffffff",fade))

func _visibility(s:Dictionary) -> float:
	var entrance:float=1.0 if s.row<=3 else smoothstep(0.0,0.30,g.age)
	if not s.gold and s.id!=g.side_hint:
		if s.row<=g.launch_row:entrance*=1.0 if g.recovering else 0.76
		elif s.row>g.launch_row+1:entrance*=0.88
	var y:float=g.sy(s.h)
	entrance*=1.0-smoothstep(493.0,538.0,y)
	# 星星离开记分区再逐渐显现，不让亮光穿过字形。
	return entrance*smoothstep(54.0,95.0,g.sy(s.h)+10.0)

func _draw() -> void:
	var sy0:float=g.sy(0)
	if sy0<555:
		_bloom(Vector2(480,sy0-11),165,56,Color("b9e9ff",0.62))
		if g.mode==g.Mode.READY:
			draw_texture_rect_region(ISLAND,Rect2(328,sy0-11,304,29),Rect2(0,0,360,44))
		else:
			draw_texture_rect(ISLAND,Rect2(328,sy0-11,304,105),false)
		draw_line(Vector2(372,sy0),Vector2(588,sy0),Color("fff3c4"),1.5,true)
		for side in [-1,1]:
			_spark(Vector2(480+side*108,sy0),5,Color("fff3ce"))
	for i in g.trail.size():
		var v:Vector2=g.trail[i]
		var k:float=(i+1.0)/g.trail.size()
		var p:=Vector2(v.x+sin(v.y*0.08)*7.0,g.sy(v.y))
		_bloom(p,k*22,k*22,Color("ffe08f",0.6*k))
		_spark(p,1.0+2.5*k,Color("fff2bd",0.82*k))
	# 只绘制当前可选的分岔，避免将同一层的星星串成一条横线。
	var a:=Vector2(g.origin.x,g.sy(g.origin.y)+10.0)
	var at_lamp:bool=g.count%g.LIGHT_AT==g.LIGHT_AT-1
	var guide:Dictionary={}
	for s in g.stars:
		var alpha:=_visibility(s)
		if alpha<=0.0:continue
		var p:=Vector2(s.x,g.sy(s.h)+10.0)
		if g.mode==g.Mode.READY:
			if s.row==2 and absf(p.x-480)<200:_trace(Vector2(480,g.sy(100)+9),p,0.70)
		elif s.id==g.side_hint:
			_trace(a,p,alpha)
		elif s.row==g.launch_row+1 and absf(p.x-a.x)<255:
			if not g.recovering and not g.sparks.is_empty():
				_trace(a,p,alpha*0.44)
			if at_lamp and (guide.is_empty() or s.x<guide.x):guide=s
	if not guide.is_empty():
		_link(Vector2(guide.x,g.sy(guide.h)+12),1.0-fposmod(g.clock*1.25,1.0),_visibility(guide)*0.75)
	for s in g.stars:
		var alpha:=_visibility(s)
		if alpha>0.0:_star(s,alpha)
	for s in g.sparks:_burst(s)
	if g.mode==g.Mode.PLAY:
		_bloom(Vector2(g.x,g.sy(g.height)-27),65,55,Color("fff0b5",0.28))
