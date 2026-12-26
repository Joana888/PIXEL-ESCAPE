extends Node2D
## 写在两枚纸签上的旅程记录。移动中的提示只在合适的位置短暂出现。
const TYPE := preload("res://assets/fonts/serif.ttf")
const STAR := preload("res://assets/props/echo.png")
const GLOW := preload("res://assets/props/glow.png")
const TIPS := ["收集金色回声，在灯塔旁按 E 点灯", "落到裂纹浮岛上后，记得马上起跳", "在风柱里起跳，到顶时顺着箭头振翅换风", "跟着金色箭头折返，亮线消失前跳离碎岛", "跟金箭换风，踩裂台连跳，按住 Shift 滑降"]
const COLORS := ["ffb4ad","a5deff","a9f0ce","ffd489","d0b7ff"]
const INK := Color("31192f")
const IVORY := Color("fff1d1")
const GOLD := Color("f6c980")
const PAUSE := Vector2(921,36)
var chapter:=0
var hint:Label
var note:Label
var message:Tween
var _hover:=false
var _deaths:="重生  0"
var _previous:=-1
var _shine:=0.0
var _left_alpha:=1.0
var _right_alpha:=1.0
var _color:=GOLD
var _hint_tint:=IVORY
@onready var game := get_parent().get_parent()
@onready var guard = game.guard

func _label(at:Vector2,px:int) -> Label:
	var label:=Label.new()
	label.position=at
	label.add_theme_font_override("font",TYPE)
	label.add_theme_font_size_override("font_size",px)
	label.add_theme_color_override("font_color",IVORY)
	label.add_theme_color_override("font_outline_color",Color("2d1127bf"))
	label.add_theme_constant_override("outline_size",3)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label

func _ready() -> void:
	game.count_label.hide()
	game.oil_bar.hide()
	chapter=clampi(GameInput.SCENES.find(game.scene_file_path),0,4)
	_color=Color(COLORS[chapter])
	note=_label(Vector2(24,82),15)
	hint=_label(Vector2(276,20),15)
	hint.hide()
	hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	hint.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	hint.add_theme_constant_override("outline_size",0)
	update_total()
	game.ending.add_theme_font_override("font",TYPE)
	game.ending.mouse_filter=Control.MOUSE_FILTER_IGNORE

func _input(event:InputEvent) -> void:
	if game.lit or get_tree().paused: return
	if event is InputEventMouseMotion:
		_hover=event.position.distance_to(PAUSE)<22.0
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if event.position.distance_to(PAUSE)<22.0:
			get_viewport().set_input_as_handled()
			GameInput.open_pause()

func _process(dt:float) -> void:
	var t:float=game._t
	if _previous>=0 and game.collected>_previous: _shine=0.48
	_previous=game.collected
	_shine=maxf(0.0,_shine-dt)
	var here:Vector2=game.player.get_global_transform_with_canvas()*Vector2(0,-10)
	_left_alpha=move_toward(_left_alpha,0.25 if here.x<249 and here.y<113 else 1.0,dt*6.5)
	_right_alpha=move_toward(_right_alpha,0.25 if here.x>739 and here.y<102 else 1.0,dt*6.5)
	_hint_tint=IVORY
	if game.lit or game.impact.active:
		hint.hide()
	else:
		hint.show()
		hint.modulate.a=1.0
		if game.bat.is_diving():
			hint.text="蝙蝠俯冲，快躲开！"
			_hint_tint=Color("ff9d91")
		elif game.bat.state==game.bat.State.LOCK:
			hint.text="即将俯冲，护身无法抵挡" if guard.unlocked else "蝙蝠正在瞄准你，准备躲开"
			_hint_tint=Color("ffb09b")
		elif game.lighthouse.player_near and game.collected==game.target_count:
			hint.text="按 E 点亮灯塔"
		elif guard.away_left>8.6:
			hint.text="蝙蝠被吓跑了！"
			_hint_tint=GOLD
		elif guard.away_left>0.0 and guard.away_left<1.6:
			hint.text="蝙蝠就要回来了"
		elif guard.unlock_left>0.0 and guard.away_left<=0.0:
			hint.text="左键可肘击    ·    仍需躲开俯冲"
			_hint_tint=GOLD
			hint.modulate.a=smoothstep(0.0,0.4,guard.unlock_left)
		elif t>4.1 and game.collected==game.target_count:
			hint.text="回声已集齐    ·    前往右岸灯塔"
		else:
			hint.text=TIPS[chapter]
			hint.modulate.a=smoothstep(0.03,0.28,t)*(1.0-smoothstep(3.3,4.1,t))
		var w:=ceilf(TYPE.get_string_size(hint.text,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x)+29.0
		hint.size=Vector2(w,30.0)
		hint.position=Vector2(roundf(480.0-w*0.5),19.0)
		if absf(here.x-480)<w*0.5+44 and here.y<92: hint.modulate.a*=0.18
		hint.add_theme_color_override("font_color",_hint_tint)
	queue_redraw()

func _text(s:String,p:Vector2,px:int,c:Color) -> void:
	var m:=TYPE.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var at:=(p+Vector2(-m*0.5,(TYPE.get_ascent(px)-TYPE.get_descent(px))*0.5)).round()
	draw_string(TYPE,at,s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,c)

func _gem(p:Vector2,w:float,h:float,c:Color) -> void:
	draw_colored_polygon(PackedVector2Array([p+Vector2.UP*h,p+Vector2.RIGHT*w,p+Vector2.DOWN*h,p+Vector2.LEFT*w]),c)

func _tag(p:Vector2,half:Vector2,cut:float,fill:Color,rim:Color) -> void:
	var w:=half.x
	var h:=half.y
	var path:=PackedVector2Array([Vector2(-w,0),Vector2(cut-w,-h),Vector2(w-cut,-h),Vector2(w,0),Vector2(w-cut,h),Vector2(cut-w,h)])
	for i in path.size(): path[i]+=p
	draw_colored_polygon(path,fill)
	path.append(path[0])
	draw_polyline(path,rim,1.0,true)

func _medallion(c:Vector2,a:float) -> void:
	# 外圈从上方积蓄到整圈。达标后星芒展开成护身纹。
	var fill:=clampf(float(game.collected)/maxi(1,guard.needed),0.0,1.0)
	if guard.unlocked: fill=1.0
	var flash:=sin(PI*_shine/0.48)
	var hot:Color=GOLD if guard.unlocked else _color
	draw_circle(c,25.5,Color(INK,0.96*a),true,-1,true)
	draw_arc(c,24.2,0,TAU,64,Color(GOLD,0.68*a),1,true)
	draw_arc(c,20,0,TAU,64,Color(hot,0.2*a),2.7,true)
	if fill>0:
		draw_arc(c,20,-PI/2,-PI/2+TAU*fill,64,Color(hot,a),2.4,true)
		_gem(c+Vector2.UP.rotated(TAU*fill)*20,2.2,3,Color(IVORY,a))
	for i in 4:
		var p:=c+Vector2.from_angle(i*PI/2.0)*24.7
		_gem(p,2.3,3.8,Color(GOLD,a))
	var pulse:=0.55+0.15*sin(game._t*3.5)+flash*0.25
	draw_texture_rect(GLOW,Rect2(c-Vector2.ONE*35,Vector2.ONE*70),false,Color(hot,pulse*a))
	if guard.unlocked:
		var outline:=PackedVector2Array([Vector2(0,-13),Vector2(11,-8),Vector2(10,3),Vector2(7,8),Vector2(0,14),Vector2(-7,8),Vector2(-10,3),Vector2(-11,-8),Vector2(0,-13)])
		for i in outline.size(): outline[i]+=c
		draw_colored_polygon(outline.slice(0,8),Color("a74f4b",a))
		draw_polyline(outline,Color(GOLD,a),1.5,true)
	var radius:float=(17.0 if guard.unlocked else 23.0)+flash*6.5
	draw_texture_rect(STAR,Rect2(c-Vector2.ONE*radius,Vector2.ONE*radius*2),false,Color(1,1,1,a))
	draw_line(c+Vector2(0,27),c+Vector2(0,33),Color(GOLD,0.8*a),1,true)
	_gem(c+Vector2(0,36),2.5,4,Color(GOLD,a))

func _left_tag() -> void:
	var a:=_left_alpha
	var oil:=clampf(float(game.player.lamp_oil)/100.0,0,1)
	# 手绘切角绶带，灯油和回声各有独立刻度。
	_tag(Vector2(123,39),Vector2(92,24),14,Color(INK,0.89*a),Color(GOLD,0.8*a))
	_tag(Vector2(128,65),Vector2(76,12),10,Color("532736",0.96*a),Color(GOLD,0.69*a))
	_medallion(Vector2(43,39),a)
	_text("回声",Vector2(92,30),14,Color(IVORY,a))
	_text(str(game.collected),Vector2(137,29),21,Color(GOLD,a))
	_text("/",Vector2(157,30),15,Color(GOLD,a*0.72))
	_text(str(game.target_count),Vector2(179,30),16,Color(IVORY,a))
	var track:=Vector2(82,46)
	var oilcolor:=Color("ff8379") if oil<0.23 else GOLD
	draw_line(track,track+Vector2(110,0),Color("ffdbaf",0.23*a),4.0,true)
	if oil>0:
		draw_line(track,track+Vector2(110*oil,0),Color(oilcolor,a),3.4,true)
		draw_line(track+Vector2(0,-1),track+Vector2(110*oil,-1),Color(IVORY,a*0.64),1,true)
	for i in range(1,5):
		var q:=track+Vector2(i*22,0)
		draw_line(q+Vector2.UP*2,q+Vector2.DOWN*2,Color(INK,0.73*a),1,true)
	var wick:=track+Vector2(-7,0)
	var flame:=PackedVector2Array([Vector2(0,-6),Vector2(1,-3),Vector2(3,0),Vector2(3,2),Vector2(1,4),Vector2(-1,4),Vector2(-3,2),Vector2(-3,0)])
	for i in flame.size(): flame[i]+=wick
	draw_colored_polygon(flame,Color(oilcolor,a))
	_gem(wick+Vector2(0,1),1.2,2.3,Color(IVORY,a))
	_gem(track+Vector2(114,0),2.0,3.0,Color(oilcolor,a))
	var line:="再集 %d 缕可护身"%(guard.needed-game.collected)
	if guard.unlocked: line="护身   ·   左键肘击"
	if game.bat.is_diving():line="躲开俯冲！"
	if guard.away_left>0.0: line="蝙蝠回归   %.1f 秒"%maxf(0.1,guard.away_left)
	_text(line,Vector2(132,65),13,Color(Color("ff9d91") if game.bat.is_diving() else GOLD if guard.unlocked else IVORY,a))

func _right_tag() -> void:
	var a:=_right_alpha
	_tag(Vector2(837,35),Vector2(81,19),13,Color(INK,0.87*a),Color(GOLD,0.75*a))
	_text("%02d"%(chapter+1),Vector2(789,34),16,Color(_color,a))
	_gem(Vector2(810,35),2.6,4,Color(GOLD,a))
	_text(GameInput.NAMES[chapter],Vector2(854,34),16,Color(IVORY,a))
	var p:=Vector2(837,64)
	var size:=TYPE.get_string_size(_deaths,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x
	_tag(p,Vector2(size*0.5+24,11),9,Color("532736",0.92*a),Color(GOLD,0.65*a))
	_text(_deaths,p,13,Color(IVORY,a))
	for s in [-1,1]:
		_gem(Vector2(837+s*(size/2+9),64),1.7,2.6,Color(GOLD,a))
	var alpha:=1.0 if _hover else a
	draw_circle(PAUSE,21,Color(INK,0.96*alpha),true,-1,true)
	draw_circle(PAUSE,18,Color(GOLD,alpha if _hover else 0.08*alpha),true,-1,true)
	draw_arc(PAUSE,18.5,0,TAU,60,Color(GOLD,alpha),1.0,true)
	for s in [-1,1]:
		var pos:=PAUSE+Vector2(3.5*s,0)
		draw_line(pos+Vector2.UP*6,pos+Vector2.DOWN*6,Color(INK if _hover else IVORY,alpha),3,true)
		_gem(PAUSE+Vector2(0,s*19),2.2,3.5,Color(GOLD,alpha))

func _near_bat() -> void:
	if guard.away_left>9.55:
		var head:Vector2=game.bat.get_global_transform_with_canvas()*Vector2(0,-55)
		head.y=maxf(28.0,head.y)
		var k:=minf(1.0,(guard.away_left-9.55)*8.0)
		draw_circle(head,13,Color(INK,k),true,-1,true)
		draw_arc(head,13,0,TAU,36,Color(GOLD,k),1.4,true)
		_text("!",head,20,Color(IVORY,k))
		return
	if not guard.in_reach(): return
	var p:Vector2=game.player.get_global_transform_with_canvas()*Vector2(0,-9)
	var bat:Vector2=game.bat.get_global_transform_with_canvas().origin
	var pos:=p+Vector2(0,-74) if p.y>=151 else p+Vector2(0,69)
	if pos.distance_to(bat)<65.0:
		if p.y>=151 and p.y<428: pos=p+Vector2(0,72)
		else: pos=p+Vector2(111 if p.x<480 else -111,-12)
	pos.x=clampf(pos.x,68.0,892.0)
	pos.y=clampf(pos.y,36.0,505.0)
	var hot:bool=guard.counter_left>0.0
	_tag(pos,Vector2(58,15),10,Color("88374a" if hot else "361b34",0.95),GOLD)
	_text("左键肘击",pos+Vector2(9,0),14,IVORY)
	var m:=pos+Vector2(-31,0)
	draw_arc(m+Vector2.UP*3,5,PI,TAU,12,IVORY,1.25,true)
	draw_arc(m+Vector2.DOWN*3,5,0,PI,12,IVORY,1.25,true)
	for s in [-5,5]: draw_line(m+Vector2(s,-3),m+Vector2(s,3),IVORY,1.25,true)
	draw_rect(Rect2(m+Vector2(-4,-5),Vector2(4,5)),GOLD)
	draw_line(m+Vector2(0,-8),m,IVORY,1,true)
	draw_line(m+Vector2(-5,0),m+Vector2(5,0),IVORY,1,true)
	if hot:
		var half:float=43*guard.counter_left/guard.COUNTER
		draw_line(pos+Vector2(-half,13),pos+Vector2(half,13),GOLD,2,true)

func _draw() -> void:
	_left_tag()
	_right_tag()
	if hint.visible and hint.modulate.a>0.01:
		var c:=hint.position+hint.size*0.5
		var w:=hint.size.x/2.0+6.0
		var a:=hint.modulate.a
		_tag(c,Vector2(w,16),12,Color(INK,a*0.85),Color(GOLD,a*0.58))
		for side in [-1,1]: _gem(c+Vector2(w*side,0),3.5,4.5,Color(GOLD,a))
	if not game.impact.active and not game.lit: _near_bat()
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
			var y:=517.0 if side>0 else (97.0 if here.x<225 or here.x>751 else (70.0 if hint.modulate.a>0.03 else 23.0))
			var p:=Vector2(here.x,y+sin(game._t*4)*2)
			draw_circle(p,10,Color("2b173871"),true,-1,true)
			draw_texture_rect(STAR,Rect2(p-Vector2.ONE*13,Vector2.ONE*26),false)
			var tip:=p+Vector2(0,side*15)
			var path:=PackedVector2Array([tip+Vector2(-5,-4*side),tip,tip+Vector2(5,-4*side)])
			draw_polyline(path,Color("3c1c3fbf"),3.5,true)
			draw_polyline(path,Color("ffe5a1"),1.7,true)

func update_total() -> void:
	_deaths="重生  %d" % GameInput.deaths

func announce(line:String) -> void:
	if message: message.kill()
	note.text=line
	note.modulate.a=1.0
	note.position.y=90
	message=create_tween()
	message.tween_property(note,"position:y",83.0,0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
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
