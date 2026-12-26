extends Node
## 注册按键、记录本轮旅程的重生次数，并在游玩场景中提供统一的暂停页。
const NAMES := ["绯樱渡", "月镜湖", "鸣风谷", "琥珀林", "暮雷峰", "蚀月钟楼"]
const SCENES := [
	"res://scenes/main.tscn", "res://scenes/level2.tscn", "res://scenes/level3.tscn",
	"res://scenes/level4.tscn", "res://scenes/level5.tscn", "res://scenes/boss.tscn"
]
const TITLE_PATH := "res://scenes/title.tscn"
const FONT := preload("res://assets/fonts/serif.ttf")
const GOLD := Color("ffe2ae")
const IVORY := Color("fff1d7")
const OPTIONS := ["继续旅程", "重试本关", "返回标题"]
const WEAR := preload("res://scripts/headwear.gd")
const PROFILE := "user://lantern.cfg"
signal hat_changed(which:int)
var hat := 0
var best_flight := 0
var best_stars := 0
var saved := true
var _profile:=ConfigFile.new()
var deaths := 0
var _menu := CanvasLayer.new()
var _ink := Node2D.new()
var _cursor := 0
var _chapter := 0
var _pause_time := 0.0

func _ready() -> void:
	WEAR.prepare()
	Input.use_accumulated_input = false
	if _profile.load(PROFILE)==OK:
		hat=clampi(int(_profile.get_value("moth","hat",0)),0,WEAR.PIECES.size()-1)
		best_flight=maxi(0,int(_profile.get_value("flight","best",0)))
		best_stars=maxi(0,int(_profile.get_value("stars","best",0)))
	_ensure("move_left", [KEY_A, KEY_LEFT])
	_ensure("move_right", [KEY_D, KEY_RIGHT])
	_ensure("jump", [KEY_W, KEY_UP, KEY_SPACE])
	_ensure("glide", [KEY_SHIFT])
	_ensure("interact", [KEY_E])
	_ensure("restart", [KEY_R])
	_ensure("start", [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE])
	process_mode = Node.PROCESS_MODE_ALWAYS
	_menu.layer = 110
	add_child(_menu)
	_menu.add_child(_ink)
	_ink.draw.connect(_paint_pause)
	_menu.hide()

func _save_profile() -> void:
	_profile.set_value("moth","hat",hat)
	_profile.set_value("flight","best",best_flight)
	_profile.set_value("stars","best",best_stars)
	saved=(_profile.save(PROFILE)==OK)

func choose_hat(idx:int) -> void:
	if idx<0 or idx>=WEAR.PIECES.size():return
	hat=idx
	hat_changed.emit(idx)
	_save_profile()

func keep_score(points:int) -> void:
	if points>best_flight:
		best_flight=points
		_save_profile()

func keep_stars(points:int) -> void:
	if points>best_stars:
		best_stars=points
		_save_profile()

func dress(host:Node2D,on_ground:=false):
	var item:=WEAR.new()
	item.grounded=on_ground
	host.add_child(item)
	item.wear(hat)
	hat_changed.connect(item.wear)
	return item

func _ensure(action: StringName, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for key in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		InputMap.action_add_event(action, ev)

func _process(delta:float) -> void:
	if not _menu.visible: return
	_pause_time+=delta
	_ink.queue_redraw()

func open_pause() -> void:
	if _menu.visible or get_tree().paused: return
	var scene := get_tree().current_scene
	if not scene: return
	_chapter = SCENES.size()-1 if scene.scene_file_path=="res://scenes/ending.tscn" else SCENES.find(scene.scene_file_path)
	if _chapter < 0: return
	get_viewport().set_input_as_handled()
	_cursor = 0
	_pause_time = 0.0
	get_tree().paused = true
	_menu.show()
	_ink.queue_redraw()

func _input(event: InputEvent) -> void:
	if not _menu.visible:
		if event.is_action_pressed("ui_cancel"): open_pause()
		return

	get_viewport().set_input_as_handled()
	if event is InputEventMouse:
		var idx := -1
		for i in OPTIONS.size():
			if _area(i).has_point(event.position):
				idx = i
				break
		if idx >= 0:
			_cursor = idx
			_ink.queue_redraw()
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				_choose(idx)
		return
	if event.is_action_pressed("ui_cancel"):
		_choose(0)
	elif event.is_action_pressed("ui_accept") and not event.is_action_pressed("jump"):
		_choose(_cursor)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode:
			KEY_W, KEY_UP, KEY_A, KEY_LEFT: _cursor = posmod(_cursor - 1, OPTIONS.size())
			KEY_S, KEY_DOWN, KEY_D, KEY_RIGHT, KEY_TAB: _cursor = (_cursor + 1) % OPTIONS.size()
		_ink.queue_redraw()

func _choose(idx: int) -> void:
	_menu.hide()
	get_tree().paused = false
	if idx == 1: get_tree().reload_current_scene()
	if idx == 2: get_tree().change_scene_to_file(TITLE_PATH)

func _area(i: int) -> Rect2:
	return Rect2(374, 214 + 49 * i, 212, 39)

func _text(line: String, y: int, px: int, col: Color) -> void:
	var baseline := y + (FONT.get_ascent(px) - FONT.get_descent(px)) * 0.5
	_ink.draw_string(FONT, Vector2(300, roundf(baseline)), line, HORIZONTAL_ALIGNMENT_CENTER, 360, px, col)

const LUSTRE := preload("res://assets/props/glow.png")
const BRASS := Color("e2af79")
const PAPER := Color("341d36")

func _spark(p:Vector2,r:float,ink:Color) -> void:
	var tips:=PackedVector2Array()
	for i in 8:
		tips.append(p+Vector2.from_angle(i*PI/4)*r*(1.0 if i%2==0 else 0.32))
	_ink.draw_colored_polygon(tips,ink)

func _banner(center:Vector2,half_w:float,half_h:float) -> PackedVector2Array:
	var end:=half_w-16.0
	return PackedVector2Array([center+Vector2(-half_w,0),center+Vector2(-end,-half_h),
		center+Vector2(end,-half_h),center+Vector2(half_w,0),center+Vector2(end,half_h),
		center+Vector2(-end,half_h),center+Vector2(-half_w,0)])

func _beacon() -> void:
	# 三层山影在两端相接，隐藏剪纸的裁切边。
	var p:=Vector2(480,91)
	_ink.draw_texture_rect(LUSTRE,Rect2(360,-24,240,240),false,Color("ec916d84"))
	_ink.draw_arc(p,39.0,PI*0.89,PI*2.11,64,Color(BRASS,0.82),1.0,true)
	_ink.draw_circle(p,32,Color("edaa83"),true,-1,true)
	_ink.draw_circle(p-Vector2(0,2),30,Color("ffdea5"),true,-1,true)
	for i in 3:
		var pts:=PackedVector2Array()
		var reach:=51+i*13
		for x in range(-reach,reach+1,2):
			var h:=93+i*7+(absf(x)*0.18)+4*sin(x*0.11+i*1.9)+2*sin(x*0.21+i)
			h=lerpf(h,121.0,smoothstep(0.48,1.0,absf(x)/reach))
			pts.append(Vector2(480+x,h))
		pts.append(Vector2(480+reach,125))
		pts.append(Vector2(480-reach,125))
		_ink.draw_colored_polygon(pts,[Color("b36965"),Color("73405a"),PAPER][i])
	_ink.draw_colored_polygon(PackedVector2Array([Vector2(470,108),Vector2(476,82),Vector2(484,82),Vector2(490,108)]),PAPER)
	_ink.draw_rect(Rect2(474,75,12,10),PAPER)
	_ink.draw_colored_polygon(PackedVector2Array([Vector2(471,76),Vector2(480,65),Vector2(489,76)]),PAPER)
	_ink.draw_line(Vector2(472,85),Vector2(488,85),PAPER,2,true)
	for x in [476,481]: _ink.draw_rect(Rect2(x,77,3,5),IVORY)
	for y in [90,98]: _ink.draw_rect(Rect2(478,y,2,4),GOLD)
	_ink.draw_colored_polygon(PackedVector2Array([Vector2(480,60),Vector2(491,62),Vector2(480,65)]),Color("aa4f55"))
	_ink.draw_texture_rect(LUSTRE,Rect2(460,59,40,40),false,Color(GOLD,0.70+0.22*sin(_pause_time*3.0)))
	_ink.draw_line(Vector2(480,59),Vector2(480,69),PAPER,1.2,true)
	_spark(Vector2(480,59),2.5,PAPER)
	for side in [-1,1]:
		for i in 4:
			_spark(Vector2(480+side*(55+23*i),[90,110,85,102][i]),[3.8,2.25,1.75,4.0][i],Color(GOLD,0.74+0.24*sin(_pause_time*2.4+i*1.8+side)))

func _pause_tip() -> String:
	var level:=get_tree().current_scene
	if _chapter<5 and level and level.get("guard")!=null:
		var guard=level.get("guard")
		if not guard.unlocked:
			return "再收集 %d 缕回声，解锁护身与肘击" % maxi(0,guard.needed-level.get("collected"))
		if guard.away_left>0.0:
			return "蝙蝠已被吓走，%d 秒后回来" % ceili(guard.away_left)
		return "平时可近身按左键肘击，俯冲时请躲开"
	return "重生  %d  次" % deaths

func _paint_pause() -> void:
	_ink.draw_rect(Rect2(0,0,960,540), Color("150e25b5"))
	# 收拢成六角的灯笼纸框，上沿中央留出弧形塔景。
	var shape:=PackedVector2Array([Vector2(290,100),Vector2(309,76)])
	for i in 33:
		var theta:=PI*i/32.0
		shape.append(Vector2(480-95*cos(theta),76-39*sin(theta)))
	shape.append_array(PackedVector2Array([Vector2(651,76),Vector2(670,100),Vector2(670,437),
		Vector2(650,457),Vector2(508,457),Vector2(480,470),Vector2(452,457),Vector2(310,457),Vector2(290,437),Vector2(290,100)]))
	_ink.draw_polyline(shape,Color("1c0d2396"),7,true)
	_ink.draw_colored_polygon(shape,PAPER)
	_ink.draw_polyline(shape,BRASS,1.3,true)
	_beacon()
	for side in [-1,1]:
		for k in 2:
			var x:int=480+side*(158-20*k)
			var h:=159-k*30
			_ink.draw_line(Vector2(x,77),Vector2(x,h),Color("efb577a0"),0.85,true)
			_ink.draw_circle(Vector2(x,h-12),2.25,BRASS,true,-1,true)
			_spark(Vector2(x,h),6-k*2,GOLD)
			_spark(Vector2(x,h+16-k*3),1.9,GOLD)
		_ink.draw_polyline(PackedVector2Array([Vector2(480+side*182,111),Vector2(480+side*182,433),
			Vector2(480+side*166,449),Vector2(480+side*54,449)]),Color("e3a97673"),0.9,true)
		_spark(Vector2(480+side*45,449),3.6,BRASS)
		_ink.draw_line(Vector2(480+side*135,187),Vector2(480+side*102,187),Color(BRASS,0.7),1,true)
		_spark(Vector2(480+side*95,187),3.4,GOLD)
		_ink.draw_line(Vector2(480+side*145,367),Vector2(480+side*9,367),Color(BRASS,0.47),1,true)
	_spark(Vector2(480,367),4.2,BRASS)
	_spark(Vector2(480,454),7,GOLD)
	_text("暂 歇 片 刻",148,30,IVORY)
	_text("第 %d 关    ·    %s" % [_chapter+1,NAMES[_chapter]],186,15,GOLD)
	for i in OPTIONS.size():
		var p:=_area(i).get_center()
		var active:=i==_cursor
		if active:
			_ink.draw_colored_polygon(_banner(p,117,17),GOLD)
			_ink.draw_polyline(_banner(p,122,20),BRASS,0.9,true)
			for side in [-1,1]:
				_spark(p+Vector2(95*side,0),4.4,Color("a65658"))
				_spark(p+Vector2((133+2.75*sin(_pause_time*3.5))*side,0),4.2,GOLD)
		_text(OPTIONS[i],int(p.y),19,Color("4c1535") if active else IVORY)
	_text(_pause_tip(),391,15,GOLD)
	_text("Esc  继续      ↑ ↓  选择      Enter  确认",422,14,Color("ffe8ced9"))
