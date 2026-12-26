extends "res://scripts/picturebook.gd"
## 三幕自动推进。Enter 快进一幕，Esc 到操作页，操作页等待玩家。
const ART := [
	preload("res://assets/background/prologue_1.png"),
	preload("res://assets/background/prologue_2.png"),
	preload("res://assets/background/prologue_3.png"),
	preload("res://assets/background/prologue_4.png")
]
const STORY := [
	["云隙之上，曾有十二座灯塔。","灯一盏盏熄灭，渡口之间也断了路。"],
	["最后一盏灯熄灭时，一只白蛾衔走了余火。","它叫绒灯。"],
	["绯樱渡的灯塔还在等它。","再往前，山那头的钟楼已经很久没响过了。"]
]
const LIGHTS := [Vector2(486,311),Vector2(505,299),Vector2(554,293),Vector2(422,306),Vector2(335,285),Vector2(226,286),Vector2(540,287),Vector2(141,257),Vector2(69,206),Vector2(866,239),Vector2(695,232),Vector2(774,169)]
const NAMES := ["云 隙","余 火","绯 樱 渡"]
const KEYS := [
	["A  /  D","左右移动"],
	["空 格","轻点小跳，按住高跳，金翼亮时可再跳"],
	["Shift","下落时按住滑翔，消耗灯油"],
	["E","集齐回声后，在灯塔旁点灯"],
	["R  /  Esc","重试本关   /   暂停旅程"]
]
const LENGTH := [4.8,4.8,5.25]
var page := 0
var carried := Vector2.ZERO

func setup() -> void:
	show_page(0)

func show_page(which:int) -> void:
	page=which
	time=0
	bg.texture=ART[page]
	moth.hide()
	perch.hide()
	fade.modulate.a=1.0
	ui.modulate.a=0.0
	busy=false
	if page==3:
		settle(190,362,1.27)
	move_art()

func move_art() -> void:
	if not busy:
		fade.modulate.a=1.0-smoothstep(0.0,0.39,time)
		ui.modulate.a=smoothstep(0.15,0.63,time)
		if page<3 and time>=LENGTH[page]:
			advance(page+1)
	if page==1:
		var k:=1.0-pow(1.0-clampf((time-0.32)/4.45,0,1),1.9)
		var pt:=Vector2(245,292).bezier_interpolate(Vector2(382,94),Vector2(487,317),Vector2(720,176),k)
		pt.y+=7.0*sin(5.5*time)
		fly(pt,0.22+0.16*k,-0.12+0.13*sin(time*5.5),20)
		moth.modulate.a=smoothstep(0.35,0.72,time)
		carried=moth.position+Vector2(129,82).rotated(moth.rotation)*moth.scale.x
	elif page==2:
		var k:=clampf(time/5.7,0,1)
		var pt:=Vector2(103,300).bezier_interpolate(Vector2(236,124),Vector2(410,372),Vector2(805,201),k)
		pt.y+=8.0*sin(4.5*time)
		fly(pt,0.37-0.245*k,-0.10+0.12*sin(time*4.5),18)
		moth.modulate.a=1.0
		carried=moth.position+Vector2(129,82).rotated(moth.rotation)*moth.scale.x
	elif page==3: settle(190,362,1.27)

func behind() -> void:
	match page:
		0:
			dust(43,15,300)
			for i in LIGHTS.size():
				var extinguish:=0.64+0.288*i
				var amount:=1.0-smoothstep(extinguish,extinguish+0.4,time)
				fire(glow,LIGHTS[i],amount,1.35 if i==11 else (0.37 if i<7 else 0.9))
		1:
			dust(29,120,355)
			fire(glow,Vector2(227,314),1.0-smoothstep(0.4,1.32,time),1.35)
		2:
			dust(19,190,377)
		3:
			dust(10,222,372)
			halo(glow,Vector2(207,326),134,Color(1,0.89,0.55,0.45))

func foreground() -> void:
	if page==2: petals(37,0.9)
	if page==3: petals(13,0.9,328)
	if page in [1,2]:
		fire(front,carried,moth.modulate.a,0.98 if page==1 else 0.75)
		for i in 13:
			var k:=fposmod(time*1.23+i/13.0,1.0)
			var p:=carried+Vector2(-122*k,19.0*k+sin(i*8.23)*24*k)
			star(front,p,2.3*(1.0-k),Color(LIGHT,(1.0-k)*moth.modulate.a))
	if page<3:
		front.draw_texture_rect(dim,Rect2(0,233 if page==2 else 339,960,307 if page==2 else 201),false,Color.WHITE)
		if page==2: front.draw_texture_rect(dim,Rect2(0,315,960,225),false,Color(1,1,1,0.65))

func _keycap(at:Vector2,half:float,h:float) -> PackedVector2Array:
	var p:=PackedVector2Array([Vector2(-half+6,-h),Vector2(half-6,-h),Vector2(half,-h+6),
		Vector2(half,h-6),Vector2(half-6,h),Vector2(-half+6,h),Vector2(-half,h-6),
		Vector2(-half,-h+6),Vector2(-half+6,-h)])
	for i in p.size():p[i]+=at
	return p

func _guide() -> void:
	var seal:=Color("90344b")
	text_at("渡 口 手 记",617,66,31,INK)
	divider(617,66,177,99,INK)
	for side in [-1,1]:
		star(ui,Vector2(617+side*184,66),2.5,seal)
		ui.draw_line(Vector2(617+side*10,104),Vector2(617+side*213,104),Color(INK,0.37),1,true)
		star(ui,Vector2(617+side*213,104),3,seal)
	star(ui,Vector2(617,104),5,seal)
	for i in KEYS.size():
		var y:=134+i*40
		var key:=_keycap(Vector2(453,y),45,14)
		ui.draw_colored_polygon(key,Color("ffeecce0"))
		ui.draw_polyline(key,Color(seal,0.6),1,true)
		text_at(KEYS[i][0],453,y,16,seal)
		text_at(KEYS[i][1],520,y,17,INK,false)
	# 左键单独列出，标明解锁条件。
	var mark:=_keycap(Vector2(453,349),45,15)
	ui.draw_colored_polygon(mark,seal)
	text_at("鼠标左键",453,349,16,LIGHT)
	text_at("近身肘击，吓走蝙蝠 10 秒",520,349,18,seal,false)
	ui.draw_line(Vector2(404,320),Vector2(830,320),Color(seal,0.4),1.0,true)
	ui.draw_line(Vector2(404,424),Vector2(830,424),Color(seal,0.4),1.0,true)
	text_at("每关收集三分之二的回声，解锁护身和肘击。",617,380,15,INK)
	text_at("平时碰到蝙蝠会轻轻弹开，俯冲命中仍会熄灯。",617,403,15,INK)
	var tone:=Color(INK,0.92+0.07*sin(3*time))
	var action:=_keycap(Vector2(617,466),109,22)
	ui.draw_colored_polygon(action,tone)
	ui.draw_polyline(_keycap(Vector2(617,466),105,18),Color(GOLD,0.68),0.9,true)
	for side in [-1,1]:
		star(ui,Vector2(617+side*83,466),4,GOLD)
		star(ui,Vector2(617+side*122,466),4.2,seal)
	text_at("按 Enter 出发",617,466,18,LIGHT)

func letters() -> void:
	if page==3:
		_guide()
		return
	divider(480,391,109,56,GOLD)
	text_at(NAMES[page],480,391,15,GOLD)
	for i in 2:
		text_at(STORY[page][i],480,432+33*i,20,Color("fff7e5"))
	for i in 3:
		star(ui,Vector2(461+19*i,509),6.0 if i==page else 3.0,Color(GOLD,1 if i==page else 0.62))
	text_at("Enter  继续     Esc  跳过",839,509,13,Color(LIGHT,0.85))

func advance(which:int) -> void:
	if busy:return
	busy=true
	var tw:=create_tween()
	tw.tween_property(fade,"modulate:a",1.0,0.32)
	if which==4:
		note.play()
		tw.tween_callback(func():get_tree().change_scene_to_file("res://scenes/main.tscn"))
	else:
		tw.tween_callback(show_page.bind(which))

func _unhandled_input(e:InputEvent) -> void:
	if busy:return
	if e.is_action_pressed("ui_cancel") and page<3: advance(3)
	elif accepted(e): advance(page+1)
