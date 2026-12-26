extends Node2D
## 钟楼界面。战斗时把状态放在同一条顶栏，避开可飞行区域。
const FONT:=preload("res://assets/fonts/serif.ttf")
const INK:=Color("19132c")
const GOLD:=Color("f2cc91")
const IVORY:=Color("fff1d1")
const ICE:=Color("a1efe8")
const PINK:=Color("ff96a2")
const PHASE_NUM:=["一","二","三"]
@onready var g=get_parent()

func _process(_dt:float) -> void:
	queue_redraw()

func _line(s:String, x:float, y:float, px:int, col:Color, center:=true) -> void:
	var w:=FONT.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var p:=Vector2(roundf(x-w*0.5) if center else roundf(x),roundf(y+(FONT.get_ascent(px)-FONT.get_descent(px))*0.5))
	draw_string(FONT,p,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,col)

func _gem(p:Vector2,r:float,c:Color) -> void:
	draw_colored_polygon(PackedVector2Array([p+Vector2(0,-r),p+Vector2(0.58*r,0),p+Vector2(0,r),p-Vector2(0.58*r,0)]),c)

func _rule(y:int,r:int,space:int) -> void:
	for i in [-1,1]:
		draw_line(Vector2(480+r*i,y),Vector2(480+space*i,y),Color(GOLD,0.57),1.0,true)
		_gem(Vector2(480+(space-8)*i,y),4,GOLD)

func _frame(y1:float, y2:float,w:float) -> void:
	var a:=480.0-w/2
	var b:=480.0+w/2
	var pts:=PackedVector2Array([Vector2(a,y1+21),Vector2(a+21,y1),Vector2(b-21,y1),Vector2(b,y1+21),Vector2(b,y2-21),Vector2(b-21,y2),Vector2(a+21,y2),Vector2(a,y2-21),Vector2(a,y1+21)])
	draw_colored_polygon(pts.slice(0,8),Color("18142be9"))
	draw_polyline(pts,Color("edcd9480"),1.2,true)
	for y in [y1,y2]:
		_gem(Vector2(480,y),7,GOLD)
		for i in [-1,1]:
			_gem(Vector2(480+i*12,y),3,GOLD)

func _bar(x:float,y:float,w:float,h:float,f:float,c:Color) -> void:
	draw_rect(Rect2(x,y,w,h),Color("493448"))
	draw_rect(Rect2(x,y,w*clampf(f,0,1),h),c)
	draw_rect(Rect2(x-1,y-1,w+2,h+2),Color(GOLD,0.54),false,0.8)

func _top() -> void:
	draw_rect(Rect2(0,0,960,57),Color("100e24ca"))
	draw_line(Vector2(0,56),Vector2(960,56),Color(GOLD,0.4),1)
	for i in 5:
		var x:=34+i*25
		var p:=Vector2(x,26)
		var c:=GOLD if i<g.hearts else Color("584157")
		_gem(p,12,c)
		_gem(p,6,IVORY if i<g.hearts else Color("866677"))
	_line("空格",169,19,13,IVORY,false)
	_line("冲刺",203,19,13,ICE if g.dash_wait<=0 else Color(ICE,0.4),false)
	_bar(170,35,60,3,1-g.dash_wait/g.DASH_CD,ICE)
	if g.mode==g.Mode.DUEL and g.attack==g.Pattern.DIVE:
		if g.move_age<g.DIVE_TURN:
			_line("直冲",439,18,16,PINK)
			_line("再",480,18,13,IVORY)
			_line("折返",521,18,16,Color("ffba74"))
		else:
			_line("折 返 中",480,18,16,Color("ffba74"))
	else:
		_line("蚀 月 蝠     ·     "+PHASE_NUM[g.phase-1]+"   "+g.NAMES[g.phase-1],480,18,16,IVORY)
	_rule(19,177,113)
	for i in 3:
		var f:float=1.0 if i>=g.phase else (float(g.hp)/g.PHASE_HP[i] if i==g.phase-1 else 0.0)
		_bar(541-i*120,35,115,6,f,PINK if g.phase-1==i else Color("bd6b82"))
	var full:bool=g.charge>=100
	_line("K   回声清弹",733,19,14,ICE if full else IVORY,false)
	_line("就 绪" if full else "%d %%"%int(g.charge),904,19,13,ICE if full else GOLD)
	_bar(734,35,191,5,g.charge/100,ICE if full else GOLD)
	if full:_gem(Vector2(940,37),5+2*sin(g.clock*5.0),ICE)

func _draw() -> void:
	if g.mode==g.Mode.GUIDE:
		draw_rect(Rect2(0,0,960,540),Color("19142d38"))
		_frame(63,477,458)
		_rule(103,170,114)
		_line("终 章     ·     蚀 月 钟 楼",480,103,15,GOLD)
		_line("钟 声 未 息",480,150,34,IVORY)
		_line("金点碰到蝙蝠的身体或翅膀，满血也会落败。",480,191,16,PINK)
		draw_line(Vector2(289,216),Vector2(671,216),Color(GOLD,0.44),1.0)
		for i in 5:
			var y:=242+i*30
			var key:String=["WASD  /  方向键","J  /  鼠标左键","空格","Shift","K"][i]
			var intro:String=["自由飞行","按住，自动瞄准连射","冲刺穿弹，不能穿过蝙蝠","慢速移动，穿过弹隙","命中或擦弹蓄满后清弹反击"][i]
			_line(key,366,y,15,GOLD)
			_line(intro,458,y,16,IVORY,false)
		draw_line(Vector2(289,385),Vector2(671,385),Color(GOLD,0.44),1.0)
		_line("红线直冲，橙线折返。避开弧线，也要给双翼留空。",480,405,14,ICE)
		_line("按 Enter 迎战",480,445,19,Color(GOLD,0.9+0.1*sin(g.clock*3)))
		_rule(445,135,72)
		return
	_top()
	if g.hit_age<0.33:
		draw_rect(Rect2(1,1,958,538),Color(PINK,0.50*(1-g.hit_age/0.33)),false,7.0)
	if g.mode==g.Mode.CHANGE:
		_frame(206,334,380)
		_line("第"+PHASE_NUM[g.phase-1]+"声    ·    "+g.NAMES[g.phase-1],480,250,26,IVORY)
		_line("灯火回暖，恢复一格生命" if g.healed else "灯火正盛，生命已满",480,296,16,ICE)
	elif g.mode==g.Mode.LOST:
		draw_rect(Rect2(0,0,960,540),Color("100e254f"))
		_frame(153,388,446)
		_line("撞 上 了 蚀 月 蝠" if g.struck_bat else "再 借 一 盏 灯",480,211,30,PINK if g.struck_bat else IVORY)
		_line("第"+PHASE_NUM[g.phase-1]+"声    ·    "+g.NAMES[g.phase-1]+"       擦弹  %d 次"%g.grazes,480,262,16,GOLD)
		var tip:="冲刺只能穿弹，别让金点碰到蝙蝠的身体和双翼。" if g.struck_bat else "瞄准弹墙缺口，按空格穿过密集的弹幕。"
		if g.struck_bat and g.attack==g.Pattern.DIVE:
			tip="留意橙色折返弧线，等双翼飞过再回到原位。"
		_line(tip,480,301,15,IVORY)
		_line("Enter  再战      Esc  暂停菜单",480,348,17,ICE)
