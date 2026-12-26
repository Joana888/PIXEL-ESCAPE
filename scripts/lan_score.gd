extends Node2D
## 竞技场边缘的两枚阵营徽章与本机操作提示。只显示房主同步后的数值。
const DUEL:=preload("res://scripts/lan_duel.gd")
const FONT:=preload("res://assets/fonts/serif.ttf")
const GLOW:=preload("res://assets/props/glow.png")
const LIGHT:=Color("fff4dc")
const GOLD:=Color("ffda91")
const ROSE:=Color("ffb6b0")
const SKY:=Color("bddefd")
const MINT:=Color("b4f2de")
const INK:=Color("341b36")
const EDGE:=Color("f4c28acb")
const QUIET:=Color("dbc7d8")
const HOT:=Color("ff9b87")
const CONTINUE:=Rect2(345,269,130,45)
const LEAVE:=Rect2(485,269,130,45)
@onready var game=get_parent()

func _process(_dt:float) -> void:
	if is_visible_in_tree():queue_redraw()

func _text(s:String,x:float,y:float,size:int,col:Color=LIGHT,bounds:=300.0) -> void:
	var w:=FONT.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	while w>bounds and size>12:
		size-=1
		w=FONT.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var pos:=Vector2(roundf(x-w*0.5),roundf(y+(FONT.get_ascent(size)-FONT.get_descent(size))*0.5))
	draw_string(FONT,pos,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,col)

func _star(p:Vector2,r:float,c:Color) -> void:
	var pts:=PackedVector2Array()
	for i in 8:pts.append(p+Vector2.from_angle(i*PI/4.0)*r*(1.0 if i%2==0 else 0.32))
	draw_colored_polygon(pts,c)

func _halo(p:Vector2,r:float,c:Color) -> void:
	draw_texture_rect(GLOW,Rect2(p-Vector2.ONE*r,Vector2.ONE*2*r),false,c)

func _cut(r:Rect2,n:float,fill:Color,edge:Color) -> void:
	var a:=r.position
	var b:=r.end
	var pts:=PackedVector2Array([Vector2(a.x+n,a.y),Vector2(b.x-n,a.y),Vector2(b.x,a.y+n),
		Vector2(b.x,b.y-n),Vector2(b.x-n,b.y),Vector2(a.x+n,b.y),Vector2(a.x,b.y-n),
		Vector2(a.x,a.y+n),Vector2(a.x+n,a.y)])
	draw_colored_polygon(pts,fill)
	draw_polyline(pts,edge,1.0,true)

func _crest(moth:bool,c:Color) -> void:
	# 两块蝠翼或蛾翼围绕同一条中心线展开。
	for side in [-1,1]:
		var wing:=PackedVector2Array()
		if moth:
			wing=PackedVector2Array([Vector2(1,-1),Vector2(5,-6),Vector2(12,-8),Vector2(14,-5),
				Vector2(13,-2),Vector2(7,1),Vector2(11,2),Vector2(10,6),Vector2(6,8),Vector2(2,6)])
			draw_line(Vector2(0,-3),Vector2(4*side,-9),c,1.1,true)
		else:
			wing=PackedVector2Array([Vector2(0,-3),Vector2(4,-7),Vector2(4,-2),Vector2(10,-6),
				Vector2(16,-7),Vector2(12,-1),Vector2(11,4),Vector2(7,3),Vector2(4,5),Vector2(0,9)])
		for i in wing.size():wing[i].x*=side
		draw_colored_polygon(wing,c)
		if moth:draw_circle(Vector2(7*side,-3),1.35,INK,true,-1,true)
	if moth:draw_line(Vector2(0,-4),Vector2(0,6),GOLD,2.6,true)

func _score(moth:bool,score:int,mine:bool) -> void:
	var burning:bool=not moth and game.state.red>0
	var accent:=ROSE if moth else HOT if burning else SKY
	var start:=0 if moth else 960
	var side:=1 if moth else -1
	var label:String=game.name_for(moth)
	var goal:=DUEL.GOAL if moth else DUEL.LIVES
	var body:=Color("511f3bf2") if moth else Color("731932f5") if burning else Color("291e47f2")
	draw_set_transform(Vector2(start,0),0,Vector2(side,1))
	var frame:=PackedVector2Array([Vector2(-2,8),Vector2(287,8),Vector2(304,24),Vector2(316,24),
		Vector2(298,45),Vector2(62,45),Vector2(41,55),Vector2(20,45),Vector2(-2,45)])
	draw_colored_polygon(frame,body)
	draw_polyline(frame,EDGE if mine else Color(accent,0.6),1,true)
	draw_line(Vector2(61,41),Vector2(292,41),Color(accent,0.25),1,true)
	var hub:=Vector2(41,27)
	draw_circle(hub,23,INK,true,-1,true)
	draw_arc(hub,23,0,TAU,64,GOLD if mine else accent,1.2,true)
	if mine:_halo(hub,29,Color(accent,0.65))
	_star(Vector2(41,51),4.2,GOLD)
	draw_set_transform(Vector2(start+side*41,27),0)
	_crest(moth,accent)
	draw_set_transform(Vector2.ZERO)
	_text(label,start+side*132,25,16,GOLD if mine else LIGHT,126)
	if mine:
		draw_circle(Vector2(start+side*209,25),10,accent,true,-1,true)
		_text("你",start+side*209,25,14,INK)
	_text("%d / %d"%[score,goal],start+side*254,25,18,GOLD)
	for i in goal:
		var span:=22.0 if moth else 45.0
		var pos:=Vector2(start+side*(183+(i-(goal-1)*0.5)*span),47)
		var filled:=i<score
		var tint:=GOLD if moth else accent
		var r:=5 if moth else 7
		draw_circle(pos,r+1.8,INK,true,-1,true)
		if filled:_halo(pos,14,Color(tint,0.78))
		_star(pos,r,tint if filled else Color(tint,0.48))
		if not filled:_star(pos,r*0.55,INK)

func _lives(s:Dictionary)->void:
	var lives:int=DUEL.LIVES-s.hits
	_cut(Rect2(312,15,80,24),9,Color("381932ed"),EDGE)
	for i in DUEL.LIVES:
		var p:=Vector2(331+21*i,27)
		var filled:=i<lives
		var lost:bool=i==lives and s.hit>0
		var scale_heart:float=1.0+0.42*(1.0-s.hit/0.38) if lost else 1.0
		var c:=Color("ff6678") if filled else Color("694155")
		if lost:c=Color("ffe0b9").lerp(c,1.0-s.hit/0.38)
		if filled and lives==1:_halo(p,16,Color("ff3939a6"))
		var heart:=PackedVector2Array([Vector2(0,-4),Vector2(3,-6),Vector2(6,-5),Vector2(7,-2),Vector2(6,1),Vector2(0,7),Vector2(-6,1),Vector2(-7,-2),Vector2(-6,-5),Vector2(-3,-6),Vector2(0,-4)])
		for j in heart.size():heart[j]=p+heart[j]*scale_heart
		draw_colored_polygon(heart,c)
		draw_polyline(heart,Color("ffe0bd") if filled else Color("be7889"),1,true)
		if filled:draw_line(p+Vector2(-4,-2),p+Vector2(-3,-3),LIGHT,1.5,true)

func _clock(s:Dictionary) -> void:
	var sec:=maxi(0,ceili(s.time))
	var c:=HOT if sec<=10 else LIGHT
	var frame:=PackedVector2Array([Vector2(390,-2),Vector2(394,21),Vector2(413,51),Vector2(461,55),
		Vector2(480,62),Vector2(499,55),Vector2(547,51),Vector2(566,21),Vector2(570,-2)])
	draw_colored_polygon(frame,Color("2f1937ef"))
	draw_polyline(frame,EDGE,1.2,true)
	_text(game.maps[game.map_id],480,13,14,GOLD)
	_text("%02d:%02d"%[floori(sec/60.0),sec%60],480,37,24,c)
	for side in [-1,1]:
		_star(Vector2(480+side*55,29),4.5,GOLD)
	_lives(s)
	if s.red>0:
		_cut(Rect2(568,15,80,24),9,Color("731932f5"),HOT)
		_text("赤焰 %.1f"%maxf(0.1,s.red),608,26,14,LIGHT,70)
		draw_rect(Rect2(578,36,60*s.red/DUEL.RED_TIME,2),HOT)
	else:
		draw_line(Vector2(561,26),Vector2(612,26),EDGE,1,true)
		_star(Vector2(617,26),4,GOLD)

func _meter(x:float,w:float,value:float,col:Color) -> void:
	draw_rect(Rect2(x,534,w,2),Color("82637e"))
	if value>0.0:draw_rect(Rect2(x,534,w*clampf(value,0,1),2),col)

func _status(s:Dictionary,moth:bool) -> void:
	draw_rect(Rect2(0,505,960,35),Color("29172bf9"))
	draw_line(Vector2(0,505),Vector2(960,505),EDGE,1,true)
	var burning:bool=s.red>0
	var danger:bool=burning and s.freeze<=0 and s.stun<=0
	if burning:
		draw_rect(Rect2(78,506,286,32),Color("701d39") if danger else Color("363051"))
		var tip:="蝙蝠变红，碰到掉一颗心" if moth else "赤焰生效，触碰绒灯扣一颗心"
		if not danger:tip="蝙蝠受控，触碰伤害暂停"
		elif s.immune>0:tip="绒灯受击保护  %.1f 秒"%maxf(0.1,s.immune)
		elif s.shield>0:tip="护身铃可抵挡一次赤焰触碰"
		_text(tip,221,521,15,LIGHT,278)
	_text("绒灯" if moth else "蝙蝠",37,522,16,ROSE if moth else SKY)
	for x in [74,368,517,698,870]:_star(Vector2(x,522),3.2,EDGE)
	if moth:
		if not burning:_text("A / D 移动    空格二段跳    Shift 滑翔",221,522,15)
		_meter(251,97,s.energy,GOLD)
		var cd:float=s.elbow_cd
		var limited:=cd>0.0
		var hit:bool=s.arm>0 or s.m.distance_to(s.b)<=DUEL.ELBOW
		var label:="肘击 %.1f 秒"%maxf(0.1,cd) if limited else "左键  肘击！" if hit else "左键  肘击"
		_text(label,443,521,15,QUIET if limited else MINT if hit else LIGHT)
		_meter(391,104,1.0-cd/DUEL.ELBOW_CD,MINT if hit else GOLD)
		var item:=clampi(s.item,0,DUEL.ITEM_NAMES.size()-1)
		_text("右键 / E   "+DUEL.ITEM_NAMES[item] if item else "未持有道具",608,522,15,GOLD if item else QUIET)
		var buffs:=PackedStringArray()
		for key in ["shield","invis","haste"]:
			if s[key]>0:
				buffs.append({"shield":"护盾","invis":"隐身","haste":"加速"}[key]+str(ceili(s[key]))+"秒")
		var info:=(" " if buffs.size()>2 else "  ").join(buffs)
		if info=="":info="受击保护" if s.immune>0 else "二段跳可用" if s.flap else "二段跳已用"
		_text(info,784,522,15,MINT if not buffs.is_empty() else QUIET,161)
	else:
		if not burning:_text("WASD 飞行    左键蓄力，松开冲撞",221,522,15)
		var cd:float=s.dash_cd
		var active:bool=s.charge_on>0
		var action:="冲撞就绪"
		if active:action="蓄力  %d%%"%roundi(s.charge*100)
		elif s.dash>0:action="冲撞中"
		elif cd>0:action="冷却  %.1f 秒"%maxf(0.1,cd)
		_text(action,443,521,15,GOLD if active or cd<=0 else QUIET)
		_meter(391,104,s.charge if active else 1.0-cd/(1.23 if s.fast>0 else DUEL.DASH_CD),SKY)
		var hint:="赤焰晶使触碰扣血" if s.ember!=Vector2.ZERO else "拾取紫晶加速蓄力"
		_text("紫晶加速  %.1f 秒"%s.fast if s.fast>0 else hint,608,522,15,MINT if s.fast>0 else QUIET)
		var label:="鼠标瞄准"
		if s.freeze>0:label="冰冻  %.1f 秒"%s.freeze
		elif s.stun>0:label="眩晕  %.1f 秒"%s.stun
		_text(label,784,522,15,HOT if s.freeze>0 or s.stun>0 else LIGHT)
	_text("Esc 离开",914,522,15,QUIET)

func _prompt(s:Dictionary,moth:bool) -> void:
	if game.confirm_leave:
		draw_rect(Rect2(0,0,960,540),Color("180e276e"))
		_cut(Rect2(291,157,378,194),22,Color("341d36f7"),GOLD)
		_text("离 开 对 局 ？",480,201,25)
		_text("对局仍在继续，离开将断开连接",480,237,16,GOLD)
		for rect in [CONTINUE,LEAVE]:
			var hot:bool=rect.has_point(get_local_mouse_position())
			_cut(rect,11,GOLD if hot else Color("532440"),GOLD)
			_text("Esc  继续" if rect==CONTINUE else "Enter  离开",rect.get_center().x,291,16,INK if hot else LIGHT)
	elif s.countdown>0:
		var p:=Vector2(480,193)
		var arc_color:=ROSE if moth else SKY
		draw_circle(p,34,INK,true,-1,true)
		draw_arc(p,34,0,TAU,72,EDGE,1.2,true)
		var part:float=s.countdown-ceili(s.countdown)+1.0
		draw_arc(p,38,-PI/2,TAU*part-PI/2,72,arc_color,2.7,true)
		_text(str(ceili(s.countdown)),480,192,36)
		_cut(Rect2(285,239,390,75),17,Color("331630ed"),GOLD)
		for side in [-1,1]:
			_star(Vector2(480+side*68,261),4.3,arc_color)
			draw_line(Vector2(480+side*77,261),Vector2(480+side*114,261),Color(arc_color,0.6),1,true)
		_text("你是绒灯" if moth else "你是蝙蝠",480,260,20,arc_color)
		_text("收集 10 缕回声，小心变红的蝙蝠" if moth else "拾取赤焰晶，5 秒内触碰也能扣血",480,291,17)


func _draw() -> void:
	if game.page!="match" or game.state.is_empty():return
	var s:Dictionary=game.state
	var moth:bool=game.am_moth()
	_score(true,s.echoes,moth)
	_score(false,s.hits,not moth)
	_clock(s)
	_status(s,moth)
	_prompt(s,moth)
