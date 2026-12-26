extends Node2D
## 左上角显示回声、重生次数和灯油。重生后以暖色环标出保护时间。
const TYPE := preload("res://assets/fonts/serif.ttf")
const STAR := preload("res://assets/props/echo.png")
const TIPS := ["收集金色回声，在灯塔旁按 E 点灯", "落到裂纹浮岛上后，记得马上起跳", "在风柱里起跳，到顶时顺着箭头振翅换风", "跟着金色箭头折返，亮线消失前跳离碎岛", "跟金箭换风，踩裂台连跳，按住 Shift 滑降"]
var chapter:=0
var location:Label
var hint:Label
var note:Label
var tally:Label
var message:Tween
var wash:=GradientTexture2D.new()
@onready var game := get_parent().get_parent()

func _label(at:Vector2,px:int) -> Label:
	var label:=Label.new()
	label.position=at
	label.add_theme_font_override("font",TYPE)
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",Color("fff2d6"))
	label.add_theme_color_override("font_outline_color",Color("2d11277a"))
	label.add_theme_constant_override("outline_size",3)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label

func _ready() -> void:
	wash.width=360
	wash.height=152
	wash.gradient=Gradient.new()
	wash.gradient.colors=PackedColorArray([Color("240f2ac4"),Color("260f2859"),Color("220e2800")])
	wash.gradient.offsets=PackedFloat32Array([0,0.52,1])
	wash.fill=GradientTexture2D.FILL_RADIAL
	wash.fill_from=Vector2(0.19,0.23)
	wash.fill_to=Vector2(0.91,0.23)
	game.count_label.position=Vector2(44,18)
	game.count_label.add_theme_font_override("font",TYPE)
	game.count_label.add_theme_font_size_override("font_size",16)
	game.oil_bar.position=Vector2(24,48)
	game.oil_bar.size=Vector2(148,4)
	tally=_label(Vector2(121,19),14)
	note=_label(Vector2(24,59),14)
	chapter=clampi(GameInput.SCENES.find(game.scene_file_path),0,4)
	location=_label(Vector2(720,15),16)
	location.size=Vector2(214,25)
	location.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	location.text="%02d   ·   %s" % [chapter+1,GameInput.NAMES[chapter]]
	hint=_label(Vector2(276,21),15)
	hint.size=Vector2(408,24)
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	hint.text=TIPS[chapter]
	hint.add_theme_color_override("font_outline_color",Color("2d1127af"))
	hint.add_theme_constant_override("outline_size",2)
	hint.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	var panel:=StyleBoxFlat.new()
	panel.bg_color=Color("26142e9c")
	panel.set_corner_radius_all(12)
	panel.content_margin_left=13
	panel.content_margin_right=13
	hint.add_theme_stylebox_override("normal",panel)
	update_total()
	game.ending.add_theme_font_override("font",TYPE)

func _process(_dt:float) -> void:
	var t:float=game._t
	if game.lit:
		hint.hide()
	elif game.lighthouse.player_near and game.collected==game.target_count:
		hint.text="按 E 点亮灯塔"
		hint.modulate.a=1.0
	elif t>4.1 and game.collected==game.target_count:
		hint.text="回声已集齐    ·    前往右岸灯塔"
		hint.modulate.a=0.91
	else:
		hint.text=TIPS[chapter]
		hint.modulate.a=smoothstep(0.03,0.28,t)*(1.0-smoothstep(3.3,4.1,t))
	var w:=ceilf(TYPE.get_string_size(hint.text,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x)+34.0
	hint.size=Vector2(w,30.0)
	hint.position=Vector2(roundf(480.0-w*0.5),13.0)
	queue_redraw()

func _draw() -> void:
	draw_texture_rect(wash,Rect2(975,-8,-293,125),false)
	if not game.lit and not game.impact.active and not game.player.is_on_floor():
		_flap_mark()
	if game._bat_grace>0.0 and not game.impact.active and not game.lit:
		var body:Vector2=game.player.get_global_transform_with_canvas()*Vector2(0,-9)
		var left:float=game._bat_grace/1.05
		draw_arc(body,34.0,-PI/2,-PI/2+TAU*left,58,Color("fff8bf",0.88*minf(1,left*6)),1.7,true)
	var center:Vector2=game.camera.get_screen_center_position()
	if chapter>=2 and not game.lit:
		# 把高出画面或落到画面下方的回声标在边缘，避免玩家对着空白盲跳。
		# 同一竖线上可能有多层回声，只标出容易辨认的几处，防止箭头叠在一起。
		var edges:=[PackedFloat32Array(),PackedFloat32Array()]
		for echo in game.echo_root.get_children():
			var here:Vector2=echo.global_position-center+Vector2(480,270)
			if here.x<19 or here.x>941 or (here.y>=2 and here.y<=538):continue
			# 暮雷峰有几层落点上下相叠，先标记近期能够到的回声。
			if chapter==4 and game.echo_root.get_child_count()>3 and absf(here.y-270.0)>630.0:continue
			var side_index:=int(here.y>538)
			if edges[side_index].size()>=3:continue
			var close:=false
			for x in edges[side_index]:
				if absf(here.x-x)<32.0:
					close=true
					break
			if close:continue
			edges[side_index].append(here.x)
			var side:=1.0 if here.y>538 else -1.0
			var y:=517.0 if side>0 else (70.0 if here.x<193 or here.x>778 or hint.modulate.a>0.03 else 23.0)
			var p:=Vector2(here.x,y+sin(game._t*4)*2)
			draw_circle(p,10,Color("2b173871"),true,-1,true)
			draw_texture_rect(STAR,Rect2(p-Vector2.ONE*13,Vector2.ONE*26),false)
			var tip:=p+Vector2(0,side*15)
			var path:=PackedVector2Array([tip+Vector2(-5,-4*side),tip,tip+Vector2(5,-4*side)])
			draw_polyline(path,Color("3c1c3fbf"),3.5,true)
			draw_polyline(path,Color("ffe5a1"),1.7,true)
	draw_texture_rect(wash,Rect2(-15,-8,339,142),false)
	draw_texture_rect(STAR,Rect2(12,10,40,40),false)
	draw_line(Vector2(106,23),Vector2(106,37),Color("ffedc593"),1.0,true)

func update_total() -> void:
	tally.text="重生  %d" % GameInput.deaths

func announce(line:String) -> void:
	if message: message.kill()
	note.text=line
	note.modulate.a=1.0
	note.position.y=64
	message=create_tween()
	message.tween_property(note,"position:y",58.0,0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	message.tween_interval(1.4)
	message.tween_property(note,"modulate:a",0.0,0.45)

# 飞行时在绒灯脚下画一对小翼。亮色表示仍可以再跳，空心表示已经用完。
func _flap_mark() -> void:
	var moth=game.player
	var anchor:Vector2=moth.get_global_transform_with_canvas()*Vector2(0,23)
	var ready_now:bool=moth.chain_jumps_left>0
	var spent:float=0.0 if ready_now else clampf(moth._kick/0.18,0,1)
	var ink:=Color("371930",0.92 if ready_now else 0.60)
	var light:=Color("fff3ac") if ready_now else Color("e1dae6",0.48)
	var k:=1.0+0.26*spent
	draw_set_transform(anchor.round(),0.0,Vector2(k,k))
	for side in [-1,1]:
		var l:=PackedVector2Array([Vector2(side*1,2),Vector2(side*6,-3),Vector2(side*12,-4),Vector2(side*9,1),Vector2(side*5,3),Vector2(side*1,2)])
		draw_polyline(l,ink,3.0,true)
		if ready_now:
			draw_colored_polygon(l.slice(0,5),Color("ffcd70"))
		draw_polyline(l,light,1.15,true)
	if spent>0.0:
		for side in [-1,1]:
			var x:float=side*(13.0+11*(1-spent))
			draw_line(Vector2(x,-1),Vector2(x+4*side,-5),Color("fff4a7",spent),1.8,true)
	draw_set_transform(Vector2.ZERO)
