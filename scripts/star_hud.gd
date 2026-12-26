extends Node2D
## 与封面共用的衬线字、金色枝叶和绒灯的星纹。
const FONT:=preload("res://assets/fonts/serif.ttf")
const GLOW:=preload("res://assets/props/glow.png")
const INK:=Color("241e41")
const IVORY:=Color("fff6e2")
const GOLD:=Color("ffdc9b")
const PALE:=Color("d5eafa")
var g
func _ready() -> void:
	g=get_parent()

func _text(s:String,x:float,y:float,px:int,c:Color,shade:=true) -> void:
	var width:=ceilf(FONT.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x)+4
	var v:=Vector2(roundf(x-width/2),roundf(y+(FONT.get_ascent(px)-FONT.get_descent(px))*0.5))
	if shade:
		draw_string_outline(FONT,v+Vector2(0,1),s,HORIZONTAL_ALIGNMENT_CENTER,width,px,4,Color(INK,c.a*0.44))
	draw_string(FONT,v,s,HORIZONTAL_ALIGNMENT_CENTER,width,px,c)

func _glow(x:float,y:float,w:float,h:float,c:Color) -> void:
	draw_texture_rect(GLOW,Rect2(x-w/2,y-h/2,w,h),false,c)

func _star(x:float,y:float,size:float,c:Color) -> void:
	var points:=PackedVector2Array()
	for i in 8:
		points.append(Vector2(x,y)+Vector2.from_angle(PI*i/4.0)*size*(1.0 if i%2==0 else 0.30))
	draw_colored_polygon(points,c)

func _wing(p:Vector2,span:float,c:Color) -> void:
	var line:=PackedVector2Array()
	for i in 20:
		var u:=i/19.0
		line.append(p+Vector2(u*span,sin(u*TAU)*2))
	draw_polyline(line,c,1.0,true)
	_star(p.x+span,p.y,4.5,c)
	for j in 3:
		var v:=p+Vector2(span*(0.16+j*0.175),1)
		var w:=signf(span)
		var h:=1.0 if j==1 else -1.0
		var leaf:=PackedVector2Array([v,v+Vector2(5*w,6*h),v+Vector2(14*w,8*h),v+Vector2(8*w,3*h)])
		draw_colored_polygon(leaf,c)

func _tab(r:Rect2,cut:float,bg:Color,rim:Color) -> void:
	var x:=r.position.x
	var y:=r.position.y
	var rx:=r.end.x
	var ry:=r.end.y
	var v:=PackedVector2Array([Vector2(x+cut,y),Vector2(rx-cut,y),Vector2(rx,y+cut),Vector2(rx,ry-cut),
		Vector2(rx-cut,ry),Vector2(x+cut,ry),Vector2(x,ry-cut),Vector2(x,y+cut)])
	if bg.a>0:draw_colored_polygon(v,bg)
	v.append(v[0])
	draw_polyline(v,rim,1.1,true)

func _button(r:Rect2,s:String,lit:bool) -> void:
	var p:=r.get_center()
	var text:=Color("572e43") if lit else IVORY
	_tab(r,13,Color("ffe5b1") if lit else Color("413453"),GOLD if lit else Color("c69a7a"))
	if lit:_tab(r.grow(-4),10,Color.TRANSPARENT,Color("b67761"))
	for side in [-1,1]:_star(p.x+side*(r.size.x*0.5-27),p.y,5,text)
	_text(s,p.x,p.y,20,text,false)

func _ready_page() -> void:
	_text("最高分  %d"%g.best,83,32,17,GOLD)
	var lit:bool=g.BACK.has_point(g.pointer)
	_text("返回  Esc",881,32,17,GOLD if lit else IVORY)
	_glow(480,58,560,159,Color("273052",0.7))
	for side in [-1,1]:_wing(Vector2(480+side*125,52),side*84,GOLD)
	for i in 4:
		_text("踏星逐灯"[i],480+(i-1.5)*56,50,43,IVORY)
	_text("移动鼠标或按左右键，落在星星上自动弹起",480,95,17,IVORY)
	_glow(480,493,430,92,Color("172243",0.8))
	_button(Rect2(334,472,292,46),"点击或按空格起跳",true)

func _meter() -> void:
	var lit:int=g.count%g.LIGHT_AT
	if g.flare>0.0 and lit==0:lit=g.LIGHT_AT
	_glow(480,23,478,108,Color(INK,0.83))
	draw_line(Vector2(372,27),Vector2(592,27),Color("fbe4c2",0.45),1,true)
	for i in g.LIGHT_AT:
		var at:float=372.0+20.0*i
		if i<lit:
			_glow(at,27,24,24,Color("ffbf6b",0.80))
			_star(at,27,6.5,GOLD)
		else:
			draw_circle(Vector2(at,27),3.0,Color("292e54"))
			draw_circle(Vector2(at,27),3.0,Color("e8e8e7",0.78),false,1.1,true)
	if g.flare>0.0:
		_text("第 %d 座灯塔亮起了"%g.towers,480,51,18,Color(GOLD,minf(g.flare*4,1)))
	else:
		_text("灯塔  %d     ·     踏星  %d / 12"%[g.towers,lit],480,50,15,IVORY)

func _play_page() -> void:
	_glow(67,29,319,142,Color(INK,0.77))
	_text("%d"%g.score,84,24,30,IVORY)
	_text("最高分  %d"%maxi(g.score,g.best),84,49,15,GOLD)
	_meter()
	var c:=GOLD if g.PAUSE_BUTTON.has_point(g.pointer) else IVORY
	draw_circle(Vector2(916,34),18,Color(INK,0.6),true,-1,true)
	draw_arc(Vector2(916,34),18,0,TAU,48,Color(c,0.88),1,true)
	for side in [-1,1]:draw_line(Vector2(916+side*3,28),Vector2(916+side*3,40),c,3.2,true)
	for s in g.stars:
		if s.gold and g.sy(s.h)>55 and g.sy(s.h)<485:
			_text("金星双倍",816,33,17,GOLD)
			break

func _panel() -> void:
	var pause:bool=g.mode==g.Mode.PAUSE
	draw_rect(Rect2(0,0,960,540),Color("100f29",0.56))
	var r:=Rect2(254,96,452,348)
	_tab(r,34,Color("211c39",0.96),Color("e3b887"))
	_tab(r.grow(-7),30,Color.TRANSPARENT,Color("bb9479",0.56))
	_glow(480,140,404,114,Color("967187",0.25))
	for side in [-1,1]:_wing(Vector2(480+side*92,149),side*70,GOLD)
	_text("暂 歇 片 刻" if pause else "踏 星 逐 灯",480,148,30,IVORY,false)
	_text("%d"%g.score,480,202,42,GOLD,false)
	_text("踩中 %d 颗星     ·     点亮 %d 座灯塔"%[g.count,g.towers],480,245,18,IVORY,false)
	var label:="最高分  %d"%maxi(g.score,g.best)
	if g.record:label="新的最高分！" if GameInput.saved else "新纪录未能保存"
	_text(label,480,275,16,GOLD if g.record else PALE,false)
	_button(g.ACTION,"继续追光" if pause else "再来一次",g.cursor==0)
	_button(g.LEAVE,"返回首页",g.cursor==1)
	_text("R  重新准备      ·      Esc  继续" if pause else "Enter  确认      ·      Esc  返回",480,417,14,PALE,false)

func _draw() -> void:
	match g.mode:
		g.Mode.READY:_ready_page()
		g.Mode.PLAY:_play_page()
		_:_panel()
