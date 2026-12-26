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
var saved := true
var _profile:=ConfigFile.new()
var deaths := 0
var _menu := CanvasLayer.new()
var _ink := Node2D.new()
var _cursor := 0
var _chapter := 0

func _ready() -> void:
	WEAR.prepare()
	Input.use_accumulated_input = false
	if _profile.load(PROFILE)==OK:
		hat=clampi(int(_profile.get_value("moth","hat",0)),0,WEAR.PIECES.size()-1)
		best_flight=maxi(0,int(_profile.get_value("flight","best",0)))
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

func _input(event: InputEvent) -> void:
	if not _menu.visible:
		if not event.is_action_pressed("ui_cancel") or get_tree().paused:
			return
		var scene := get_tree().current_scene
		if not scene: return
		_chapter = SCENES.size()-1 if scene.scene_file_path=="res://scenes/ending.tscn" else SCENES.find(scene.scene_file_path)
		if _chapter < 0: return
		get_viewport().set_input_as_handled()
		_cursor = 0
		get_tree().paused = true
		_menu.show()
		_ink.queue_redraw()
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

func _paint_pause() -> void:
	_ink.draw_rect(Rect2(0,0,960,540), Color("150f27bd"))
	_ink.draw_rect(Rect2(312,84,336,372), Color("301e36ec"))
	_ink.draw_rect(Rect2(320,92,320,356), Color("ecc48980"),  false, 1.0)
	for side in [-1,1]:
		var a := Vector2(480 + side * 125, 189)
		_ink.draw_line(a, a - Vector2(side * 112, 0), Color("ffdfaa80"), 1.0, true)
	_ink.draw_colored_polygon(PackedVector2Array([Vector2(480,181),Vector2(484,189),Vector2(480,197),Vector2(476,189)]), GOLD)
	_text("第 %d 关    ·    %s" % [_chapter + 1, NAMES[_chapter]], 118, 14, GOLD)
	_text("暂 歇 片 刻", 154, 28, IVORY)
	for i in OPTIONS.size():
		var r := _area(i)
		if i == _cursor:
			_ink.draw_rect(r, GOLD)
		_text(OPTIONS[i], int(r.get_center().y), 18, Color("492138") if i == _cursor else IVORY)
	_text("重生 %d 次" % deaths, 385, 15, GOLD)
	_text("Esc  继续     ↑ ↓  选择     Enter  确认", 418, 13, Color("ffe8cecd"))
