extends "res://scripts/picturebook.gd"
## 封面与灯路图。按数字或点灯可以直接进入任意一关。
const STOPS := [
	Vector2(122,285), Vector2(262,238), Vector2(401,262),
	Vector2(543,212), Vector2(682,236), Vector2(828,184)
]
const GUIDE := ["拾起金色回声，点亮渡口的第一盏灯。", "越过湖心浮岛，留意脚下的裂纹。",
	"追上横移的风口，飞越三座高台。", "沿碎岛折返攀升，翻过两处树冠。",
	"借风攀上三座高峰，沿碎岛滑翔而下。", "迎战蝙蝠，守住钟楼的最后一线光。"]
const TINT := ["ffab9f", "a5deff", "a9f0ce", "ffd489", "d0b7ff", "ff8c9f"]
const BACK_AREA := Rect2(24, 20, 120, 46)
var takeoff := 0.0
var chart := false
var selected := 0
const WARDROBE := preload("res://scripts/wardrobe.gd")
var room
const CHOICES:=["开始旅程","选择关卡","绒灯装扮","无尽飞行"]
const TITLE_X:=428.0
var focus := 0
var ink_level:=[1.0,0.0,0.0,0.0]
var back_hover := false

func setup() -> void:
	ui.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	settle(159,417,1.76)

func move_art() -> void:
	for i in 4:
		ink_level[i]=move_toward(ink_level[i],1.0 if focus==i else 0.0,get_process_delta_time()*6.0)
	ui.modulate.a = smoothstep(0.0,0.48,time)*(1.0-smoothstep(0.0,0.65,takeoff))
	if is_instance_valid(room):
		perch.hide()
	elif busy:
		perch.hide()
		var u:=takeoff
		fly(Vector2(161,373).bezier_interpolate(Vector2(218,253),Vector2(377,363),Vector2(593,202),u),0.39-0.20*u,-0.28+0.17*sin(u*PI),23)
	else:
		settle(159,417,1.76)

func behind() -> void:
	dust(26,326,532)
	halo(glow,Vector2(759,195),115,Color(1,0.77,0.39,0.56+0.24*sin(clock*2.3)))
	halo(glow,Vector2(165,382),179,Color(1,0.84,0.53,0.33))
	if busy:fire(glow,moth.position+Vector2(35,5),0.85)

func foreground() -> void:
	petals(31,0.72)

func letters() -> void:
	if is_instance_valid(room):return
	if chart:
		_paint_route()
		return
	var x:=TITLE_X
	divider(x,104,104,19,INK)
	star(ui,Vector2(x,104),6.3,INK)
	text_at("云 隙 灯 塔",x,164,69,INK)
	for i in CHOICES.size():
		_menu_item(i)

func _choice_area(i:int) -> Rect2:
	return Rect2(TITLE_X-105,226+45*i,210,45)

func _menu_item(i:int) -> void:
	var p:=_choice_area(i).get_center()
	var k:float=smoothstep(0.0,1.0,ink_level[i])
	var tint:=Color("71364b").lerp(Color("4e1936"),k)
	if k>0.001:
		ui.draw_texture_rect(GLOW,Rect2(p-Vector2(125,30),Vector2(250,60)),false,Color(1.0,0.93,0.77,k*0.74))
		for side in [-1,1]:
			var anchor:=p+Vector2(side*(71+8*(1-k)+1.6*sin(clock*2.4)),0)
			var c:=Color(INK,0.91*k)
			star(ui,anchor,4.9,c)
			ui.draw_line(anchor+Vector2(9*side,0),anchor+Vector2(33*side,0),Color(INK,0.57*k),0.9,true)
			star(ui,anchor+Vector2(38*side,0),2.1,c)
	# 同一排文字只在选中时轻轻舒展。
	var word:String=CHOICES[i]
	for j in 4:
		text_at(word[j],p.x+(j-1.5)*(25.5+2.0*k),p.y,22,tint)

func _paint_route() -> void:
	ui.draw_rect(Rect2(0,0,960,540),Color("22152ccf"))
	text_at("返回  Esc",78,43,15,GOLD if back_hover else LIGHT)
	divider(480,85,172,111,GOLD)
	text_at("选 择 关 卡",480,85,31,LIGHT)
	# 相邻灯笼间穿一条微弯的金线。
	for i in STOPS.size()-1:
		var a:Vector2=STOPS[i]
		var b:Vector2=STOPS[i+1]
		for j in 18:
			var f:float=j/18.0
			var p:=a.lerp(b,f)+Vector2(0,13*sin(PI*f))
			if minf(p.distance_to(a),p.distance_to(b))>33:
				ui.draw_circle(p,1.2,Color("ffdbabbf"),true,-1,true)
	for i in STOPS.size():
		var p:Vector2=STOPS[i]
		var c:=Color(TINT[i])
		var active:=i==selected
		var y:=p.y + (sin(time*2.8)*2 if active else 0.0)
		var lantern:=Vector2(p.x,y)
		var size:=1.18 if active else 0.88
		halo(ui,lantern,136.0 if active else 82.0,Color(c,0.84 if active else 0.34))
		if active:
			ui.draw_arc(p,36,0,TAU,72,Color(GOLD,0.82),1.1,true)
			star(ui,p-Vector2(0,36),5.5,LIGHT)
		ui.draw_set_transform(lantern,0,Vector2.ONE*size)
		# 剪纸灯笼、顶盖和流苏。
		var body:=PackedVector2Array([Vector2(-8,-13),Vector2(8,-13),Vector2(14,-3),Vector2(11,10),Vector2(7,14),Vector2(-7,14),Vector2(-11,10),Vector2(-14,-3)])
		ui.draw_colored_polygon(body, c)
		ui.draw_line(Vector2(-8,-15),Vector2(8,-15),GOLD,2,true)
		ui.draw_line(Vector2(-7,16),Vector2(7,16),GOLD,2,true)
		ui.draw_line(Vector2(0,16),Vector2(0,25),c,1.5,true)
		ui.draw_arc(Vector2(0,-15),5,PI,TAU,16,GOLD,1.0,true)
		star(ui,Vector2.ZERO,8.0,Color("fff7d6"))
		ui.draw_set_transform(Vector2.ZERO)
		text_at("%02d" % (i+1), p.x, p.y-54, 15, GOLD if active else Color("ffe2aed9"))
		text_at(GameInput.NAMES[i], p.x, p.y+57, 22 if active else 18, LIGHT)
	divider(480,399,159,26,GOLD)
	star(ui,Vector2(480,399),5.5,GOLD)
	text_at(GUIDE[selected],480,429,18,LIGHT)
	text_at("←  →  选择      Enter  出发      数字 1 - 6  直达",480,486,15,GOLD)

func _input(e:InputEvent) -> void:
	if busy:return
	if is_instance_valid(room):
		room.handle(e)
		return
	if e is InputEventMouseMotion:
		if chart:
			back_hover=BACK_AREA.has_point(e.position)
			var idx:=_find_stop(e.position)
			if idx>=0:selected=idx
		else:
			var i:=_home_idx(e.position)
			if i>=0:focus=i
		return
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT:
		if chart:
			var idx:=_find_stop(e.position)
			if idx>=0: _start(GameInput.SCENES[idx])
			elif BACK_AREA.has_point(e.position): _toggle_map()
		else:
			var idx:=_home_idx(e.position)
			if idx>=0:_activate(idx)
		return
	if not chart and e is InputEventKey and e.pressed and not e.echo:
		match e.keycode if e.keycode else e.physical_keycode:
			KEY_H:_activate(2);return
			KEY_F:_activate(3);return
			KEY_UP,KEY_LEFT,KEY_W,KEY_A:focus=posmod(focus-1,4);return
			KEY_DOWN,KEY_RIGHT,KEY_S,KEY_D:focus=(focus+1)%4;return
	if chart and e.is_action_pressed("ui_cancel"):
		_toggle_map()
	elif e.is_action_pressed("ui_focus_next"):
		_toggle_map()
	elif e.is_action_pressed("move_left") or e.is_action_pressed("ui_up"):
		if chart: selected=posmod(selected-1,STOPS.size())
		else: _toggle_map()
	elif e.is_action_pressed("move_right") or e.is_action_pressed("ui_down"):
		if chart: selected=(selected+1)%STOPS.size()
		else: _toggle_map()
	elif accepted(e):
		if chart:_start(GameInput.SCENES[selected])
		else:_activate(focus)
	elif e is InputEventKey and e.pressed and not e.echo:
		var code: int = e.keycode if e.keycode != KEY_NONE else e.physical_keycode
		if code>=KEY_1 and code<=KEY_6:
			_start(GameInput.SCENES[code-KEY_1])
		elif code>=KEY_KP_1 and code<=KEY_KP_6:
			_start(GameInput.SCENES[code-KEY_KP_1])

func _home_idx(p:Vector2) -> int:
	for i in 4:
		if _choice_area(i).has_point(p):return i
	if Rect2(80,320,156,110).has_point(p):return 2
	return -1

func _activate(idx:int) -> void:
	focus=idx
	match idx:
		0:_start("res://scenes/prologue.tscn")
		1:_toggle_map()
		2:
			room=WARDROBE.new()
			add_child(room)
			perch.hide()
			note.play()
		3:_start("res://scenes/skyrun.tscn")

func close_wardrobe() -> void:
	room.queue_free()
	room=null
	focus=0
	note.play()

func _find_stop(point:Vector2) -> int:
	for i in STOPS.size():
		if Rect2(STOPS[i]-Vector2(58,65),Vector2(116,144)).has_point(point):
			return i
	return -1

func _toggle_map() -> void:
	chart=not chart
	focus=0
	back_hover=false
	note.play()

func _start(path:String) -> void:
	GameInput.deaths=0
	busy=true
	note.play()
	var tw:=create_tween().set_parallel()
	tw.tween_property(self,"takeoff",1.0,0.66)
	tw.tween_property(fade,"modulate:a",1.0,0.33).set_delay(0.30)
	tw.chain().tween_callback(func():get_tree().change_scene_to_file(path))
