extends Node2D
## 用绘本封面同款字体、页饰和墨色，留出整幅场景。
const FONT:=preload("res://assets/fonts/serif.ttf")
const GLOW:=preload("res://assets/props/glow.png")
const INK:=Color("59253c")
const PAPER:=Color("fff5df")
const GOLD:=Color("ffdc98")
const TONES:=[Color("ffbbb1"),Color("a5e9ff"),Color("aef9c2"),Color("ffcc78"),Color("ecc4ff")]
@onready var g=get_parent()

func _label(s:String,x:float,y:float,size:int,c:=PAPER,shadow:=false) -> void:
	var w:=FONT.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var p:=Vector2(roundf(x-w*0.5),roundf(y+(FONT.get_ascent(size)-FONT.get_descent(size))*0.5))
	if shadow:
		draw_string_outline(FONT,p+Vector2.DOWN,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,2,Color("2f142d76"))
	draw_string(FONT,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,c)

func _star(x:float,y:float,r:float,c:=GOLD) -> void:
	var poly:=PackedVector2Array()
	for i in 8:poly.append(Vector2(x,y)+Vector2.from_angle(i*PI/4)*r*(1 if i%2==0 else 0.34))
	draw_colored_polygon(poly,c)
	draw_polyline(poly+PackedVector2Array([poly[0]]),c,0.55,true)

func _rule(x:float,y:float,rad:float,hole:float,c:=GOLD) -> void:
	for side in [-1,1]:
		draw_line(Vector2(x+side*rad,y),Vector2(x+side*hole,y),Color(c,0.68),1,true)
		_star(x+(hole-8)*side,y,4,c)

func _ready_page() -> void:
	# 待飞页只在字后做一片薄雾，让远处山脊和飞过的花瓣仍然可见。
	draw_texture_rect(GLOW,Rect2(195,24,676,480),false,Color("ffe2bba6"))
	_label("返回   Esc",880,33,16,GOLD if g.BACK_BUTTON.has_point(g.pointer) else PAPER,true)
	_rule(524,146,134,20,INK)
	_star(524,146,6,INK)
	_label("无 尽 飞 行",524,205,53,INK)
	_label("每穿过一对塔灯得一分",524,263,18,INK)
	var breathe:=sin(g.clock*2.8)
	_rule(524,330,179,127+2*breathe,INK)
	_label("按空格或点击画面振翅",524,330,21,INK)
	_label("最佳纪录    %d"%g.best,524,372,16,INK)

func _flight() -> void:
	var area:=floori(g.distance/g.ROOM)%5
	var lap:=floori(g.distance/g.LAP)+1
	var shade:=Color("1b1228cc")
	var clear:=Color("1b122800")
	draw_polygon(PackedVector2Array([Vector2(0,0),Vector2(960,0),Vector2(960,88),Vector2(0,88)]),PackedColorArray([shade,shade,clear,clear]))
	_label("第 %d 圈   ·   %s"%[lap,GameInput.NAMES[area]],94,27,16,PAPER,true)
	for j in 5:
		var a:=Vector2(28+j*27,46)
		draw_line(a,a+Vector2(22,0),Color("f5ddbe69"),2.0,true)
		if j<=area:
			var t:float=1.0 if j<area else fposmod(g.distance,g.ROOM)/g.ROOM
			draw_line(a,a+Vector2(22*t,0),TONES[j],2.0,true)
	var k:=sin(PI*g.pop/0.36)
	_label(str(g.score),480,31,32+roundi(k*4),PAPER.lerp(GOLD,k),true)
	for side in [-1,1]:_star(480+side*43,31,3.6+2*k,GOLD)
	_label("最佳  %d"%maxi(g.best,g.score),832,31,16,PAPER,true)
	draw_line(Vector2(884,22),Vector2(884,41),Color(PAPER,0.6),1,true)
	var tint:Color=GOLD if g.PAUSE_BUTTON.has_point(g.pointer) else PAPER
	for i in [910,919]:draw_line(Vector2(i,24),Vector2(i,39),tint,3,true)

func _finish() -> void:
	var lost:bool=g.mode==g.Mode.LOST
	draw_rect(Rect2(0,0,960,540),Color("21132bcf"))
	_label("无 尽 飞 行",480,113,17,GOLD)
	_rule(480,113,148,76)
	_label(("刷新纪录" if g.was_record else "飞行结束") if lost else "暂歇片刻",480,168,38)
	draw_line(Vector2(480,213),Vector2(480,272),Color(GOLD,0.43),1,true)
	for i in 2:
		var x:=402+i*156
		_label("本次得分" if i==0 else "最佳纪录",x,222,16,GOLD)
		_label(str(g.score if i==0 else maxi(g.best,g.score)),x,259,32)
	for i in 2:
		var r:Rect2=g.ACTION if i==0 else g.LEAVE
		var active:bool=i==g.cursor
		var y:=r.get_center().y
		if active:
			draw_texture_rect(GLOW,Rect2(345,y-32,270,64),false,Color("ffbd5c34"))
			_rule(480,y,112,72,GOLD)
		_label("返回首页" if i==1 else ("再飞一次" if lost else "继续飞行"),480,y,22,GOLD if active else PAPER)
	var hint:="空格  重来      Esc  首页" if lost else "Esc  继续      R  重来"
	if not GameInput.saved:hint="无法保存到本机"
	_label(hint,480,454,14,GOLD)

func _draw() -> void:
	if g.mode==g.Mode.READY:_ready_page()
	elif g.mode==g.Mode.PLAY:_flight()
	elif g.mode==g.Mode.PAUSE:_finish()
	elif g.age<0.42:
		_flight()
		draw_rect(Rect2(0,0,960,540),Color("ff674c",0.20*(1-smoothstep(0.01,0.33,g.age))))
	else:_finish()
