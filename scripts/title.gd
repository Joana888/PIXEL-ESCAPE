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
const CHOICES:=["开始旅程","选择关卡","绒灯装扮","无尽飞行","双人联机","踏星逐灯"]
const TITLE_X:=428.0
var focus := 0
var ink_level:=[1.0,0.0,0.0,0.0,0.0,0.0]
var back_hover := false

func setup() -> void:
	ui.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	settle(159,417,1.76)

func move_art() -> void:
	for i in CHOICES.size():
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
	# 封面的翅纹印记与灯路图共用同一副金线花枝。
	_emblem(Vector2(TITLE_X,96),INK,Color("ffeabb"),1.0)
	var word:="云隙灯塔"
	for i in 4:
		var x:=TITLE_X+(i-1.5)*85.0
		text_at(word[i],x+1,165,74,Color("ffd4a7bc"))
		text_at(word[i],x,163,74,INK)
		text_at(word[i],x+1,163,74,Color(INK,0.68))
	for i in CHOICES.size(): _menu_item(i)

func _choice_area(i:int) -> Rect2:
	return Rect2(TITLE_X-105,226+45*i,210,45)

func _cut(coords:Array,color:Color) -> void:
	var points:=PackedVector2Array()
	for i in range(0,coords.size(),2): points.append(Vector2(coords[i],coords[i+1]))
	ui.draw_colored_polygon(points,color)
	points.append(points[0])
	ui.draw_polyline(points,Color(color,color.a*0.8),0.8,true)

func _curve(a:Vector2,b:Vector2,c:Vector2,d:Vector2,col:Color,width:=1.0) -> void:
	var pts:=PackedVector2Array()
	for j in 17: pts.append(a.bezier_interpolate(b,c,d,j/16.0))
	ui.draw_polyline(pts,col,width,true)

func _leaf(p:Vector2,tip:Vector2,span:float,c:Color) -> void:
	var v:=tip-p
	var h:=v.orthogonal().normalized()*span
	ui.draw_colored_polygon(PackedVector2Array([p,p+v*0.32+h,p+v*0.61+h*0.91,tip,p+v*0.56-h*0.91,p+v*0.25-h*0.7]),c)

func _emblem(p:Vector2,c:Color,g:Color,sz:float) -> void:
	halo(ui,p,84*sz,Color(g,0.57))
	ui.draw_circle(p,13*sz,g,true,-1,true)
	for side in [-1,1]:
		ui.draw_set_transform(p,0,Vector2(side*sz,sz))
		_curve(Vector2(5,-2),Vector2(23,-19),Vector2(41,-14),Vector2(24,2),c,1.4)
		_cut([3,0,12,-6,23,-10,31,-10,27,-5,20,0,10,2],c)
		_cut([4,2,14,1,23,3,23,7,18,11,12,11,8,8],c)
		_leaf(Vector2(12,-1),Vector2(25,-8),1.2,g)
		ui.draw_circle(Vector2(15,6),1.9,g,true,-1,true)
		_curve(Vector2(1,-4),Vector2(1,-10),Vector2(5,-15),Vector2(10,-16),c,1.2)
		ui.draw_circle(Vector2(10,-16),1.4,c,true,-1,true)
		_curve(Vector2(29,5),Vector2(55,-12),Vector2(85,14),Vector2(120,0),Color(c,0.83),1.1)
		_leaf(Vector2(47,0),Vector2(59,-7),2.2,c)
		_leaf(Vector2(60,1),Vector2(76,-4),2.1,c)
		_leaf(Vector2(80,5),Vector2(95,11),2.1,c)
		star(ui,Vector2(126,0),4.5,c)
		star(ui,Vector2(138,-2),2.1,c)
		star(ui,Vector2(39,-9),3.6,g)
	ui.draw_set_transform(Vector2.ZERO)
	_leaf(p-Vector2(0,6)*sz,p+Vector2(0,12)*sz,2.6*sz,c)
	ui.draw_circle(p-Vector2(0,6)*sz,2.6*sz,c,true,-1,true)

# 燕尾绸带沿两侧折回，露出深色的背面和一线金边。
func _ribbon(p:Vector2,k:float,size:float) -> void:
	for side in [-1,1]:
		ui.draw_set_transform(p,0,Vector2(side*size*(0.84+0.16*k),size))
		_cut([70,-10,86,-7,113,-12,102,3,114,16,98,19,73,19],Color("a54456",k))
		_cut([71,12,82,11,82,16,73,20],Color("562037",k))
		_cut([0,-20,43,-19,84,-16,80,0,83,16,40,18,0,19],Color("7c2945",k))
		_curve(Vector2(0,-17),Vector2(30,-17),Vector2(52,-16),Vector2(81,-13),Color("f6bb7b",k),1.0)
		_curve(Vector2(0,16),Vector2(30,16),Vector2(63,14),Vector2(80,13),Color("f6bb7b",k),1.0)
		star(ui,Vector2(66,0),5.3,Color("ffe4a6",k))
		_leaf(Vector2(89,6),Vector2(101,-5),2.7,Color("f4b07e",k))
		_leaf(Vector2(89,6),Vector2(102,7),1.65,Color("ef9669",k))
		ui.draw_circle(Vector2(89,0),1.2,Color("ffde9a",k),true,-1,true)
	ui.draw_set_transform(Vector2.ZERO)

func _menu_item(i:int) -> void:
	var p:=_choice_area(i).get_center()
	var k:float=smoothstep(0.0,1.0,ink_level[i])
	if k>0.001:
		_ribbon(p,k,1.0)
		for side in [-1,1]:
			var mark:=p+Vector2(side*(122+2*sin(time*3.2)),1)
			star(ui,mark,4.4*k,Color("fff4c3"))
	var tint:=Color("592236") if k<0.49 else Color("fff6db")
	for j in 4:
		var x:=p.x+(j-1.5)*(26.0+2*k)
		text_at(CHOICES[i][j],x,p.y-1,22,tint)
		text_at(CHOICES[i][j],x,p.y-1,22,Color(tint,0.24+0.22*k))

func _badge(i:int,c:Color) -> void:
	match i:
		0:
			for j in 5:
				var v:=Vector2.from_angle(TAU*j/5-PI/2)
				ui.draw_circle(v*5.25,3.4,c,true,-1,true)
				ui.draw_line(v*1.4,v*4.5,Color("ffe8ae"),0.9,true)
			ui.draw_circle(Vector2.ZERO,1.5,c,true,-1,true)
		1:
			_cut([-2,-10,-4,-6,-4,-2,-1,1,3,2,7,0,4,4,0,5,-5,3,-7,-1,-7,-5,-5,-8],c)
			ui.draw_line(Vector2(-5,8),Vector2(5,8),c,1.2,true)
			star(ui,Vector2(3,-5),3,c)
		2:
			for j in 3:
				var y:float=(j-1)*4
				_curve(Vector2(-8,y+1),Vector2(0,y-4),Vector2(1,y+4),Vector2(8,y-2),c,1.6)
		3:
			_leaf(Vector2(-5,5),Vector2(6,-9),6,c)
			_curve(Vector2(-7,9),Vector2(-4,4),Vector2(-1,1),Vector2(3,-5),c,1.4)
			ui.draw_line(Vector2(-4,4),Vector2(3,-5),Color("ffe8ae"),1,true)
		4: _cut([-1,-9,6,-9,1,-2,7,-2,-5,10,-1,2,-7,2],c)
		5: _cut([-11,-6,-6,-5,-2,-1,-2,-5,0,-3,2,-5,2,-1,6,-5,11,-6,8,2,4,2,0,7,-4,2,-8,2],c)

func _lantern(i:int) -> void:
	var p:Vector2=STOPS[i]
	var c:=Color(TINT[i])
	var active:=i==selected
	var lift:=1.8*sin(2.1*time+i*1.9)
	var lantern:=p+Vector2(0,lift)
	halo(ui,lantern,178 if active else 99,Color(c,0.88 if active else 0.50))
	if active:
		for side in [-1,1]:
			ui.draw_set_transform(p,0,Vector2(side,1))
			ui.draw_arc(Vector2.ZERO,39,-1.12,1.12,40,GOLD,1.1,true)
			for j in 4:
				var a:=j*0.28+0.04
				_leaf(Vector2.from_angle(a)*39,Vector2.from_angle(a-0.21)*46,2.1,GOLD)
			star(ui,Vector2(36,-21),5,LIGHT)
		ui.draw_set_transform(Vector2.ZERO)
	var sz:=1.15 if active else 0.94
	ui.draw_set_transform(lantern,0,Vector2.ONE*sz)
	ui.draw_arc(Vector2(0,-19),5,PI,TAU,15,GOLD,1.3,true)
	_cut([-11,-17,11,-17,19,-9,21,0,19,9,11,17,-11,17,-19,9,-21,0,-19,-9],c.darkened(0.26))
	_cut([-8,-17,8,-17,14,-8,14,8,8,17,-8,17,-14,8,-14,-8],c)
	halo(ui,Vector2.ZERO,46,Color("fff5b9e8"))
	for side in [-1,1]:
		_curve(Vector2(8*side,-16),Vector2(16*side,-9),Vector2(16*side,9),Vector2(8*side,16),LIGHT,1)
		ui.draw_line(Vector2(-11,side*17),Vector2(11,side*17),INK,4,true)
		ui.draw_line(Vector2(-11,side*18),Vector2(11,side*18),GOLD,1.4,true)
	ui.draw_line(Vector2(0,19),Vector2(0,27),GOLD,1,true)
	ui.draw_circle(Vector2(0,22),1.45,LIGHT,true,-1,true)
	ui.draw_circle(Vector2(0,-24),1.45,LIGHT,true,-1,true)
	_leaf(Vector2(0,24),Vector2(0,32),2.2,c)
	_badge(i,Color("773446"))
	ui.draw_set_transform(Vector2.ZERO)
	text_at("%02d" % (i+1),p.x,p.y-53,17,GOLD if active else LIGHT)
	if active:_ribbon(p+Vector2(0,61),1.0,0.82)
	text_at(GameInput.NAMES[i],p.x,p.y+60,19,LIGHT)

func _paint_route() -> void:
	ui.draw_rect(Rect2(0,0,960,540),Color("26162ec9"))
	ui.draw_texture_rect(dim,Rect2(0,80,960,460),false)
	for j in 54:
		var point:=Vector2(34+fposmod(j*173.3+28*sin(j*3.5),880),59+fposmod(j*82.6+43*cos(j*2.1),324))
		if Rect2(358,50,244,76).has_point(point): continue
		var alpha:=0.22+0.18*sin(1.62*clock+j*2.17)
		if j%6==0:star(ui,point,3.2,Color(LIGHT,alpha))
		else:ui.draw_circle(point,0.9,Color(LIGHT,alpha),true,-1,true)
	var back:=GOLD if back_hover else LIGHT
	text_at("返回  Esc",90,43,16,back)
	ui.draw_polyline(PackedVector2Array([Vector2(41,37),Vector2(32,43),Vector2(41,49)]),back,1.6,true)
	ui.draw_line(Vector2(32,43),Vector2(48,43),back,1.3,true)
	_emblem(Vector2(480,43),GOLD,INK,0.78)
	text_at("选 择 关 卡",480,94,35,LIGHT)
	for i in STOPS.size()-1:
		var a:Vector2=STOPS[i]
		var b:Vector2=STOPS[i+1]
		_curve(a,a.lerp(b,0.32)+Vector2(0,25),a.lerp(b,0.68)+Vector2(0,25),b,Color("ffd28ba5"),1)
		for j in range(6,15):
			var f:=j/20.0
			var q:=a.lerp(b,f)+Vector2(0,75*f*(1-f))
			if j==10:star(ui,q,4,GOLD)
			elif j%2==0:ui.draw_circle(q,1.5,GOLD,true,-1,true)
	for i in STOPS.size(): _lantern(i)
	divider(480,393,132,21,GOLD)
	star(ui,Vector2(480,393),6,GOLD)
	for side in [-1,1]:
		_leaf(Vector2(480+95*side,393),Vector2(480+111*side,386),2.5,GOLD)
		_leaf(Vector2(480+106*side,393),Vector2(480+119*side,399),2,GOLD)
		star(ui,Vector2(480+139*side,393),3.2,GOLD)
	text_at(GUIDE[selected],480,429,19,LIGHT)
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
			KEY_L:_activate(4);return
			KEY_B:_activate(5);return
			KEY_UP,KEY_LEFT,KEY_W,KEY_A:focus=posmod(focus-1,CHOICES.size());return
			KEY_DOWN,KEY_RIGHT,KEY_S,KEY_D:focus=(focus+1)%CHOICES.size();return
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
	for i in CHOICES.size():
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
		4:_start("res://scenes/lan.tscn")
		5:_start("res://scenes/starrun.tscn")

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
