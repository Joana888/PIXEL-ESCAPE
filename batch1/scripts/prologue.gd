extends Control
## 白蛾绒灯的前情提要：四页静帧，平实叙述，不煽情、不说教。

const STEPS := [
	{
		"kicker": "前 情 · 其 一",
		"body": "云隙之上原有十二座灯塔。\n灯一盏盏熄了，渡口之间便断了路。",
		"hint": "按 Enter 继 续",
		"controls": false,
	},
	{
		"kicker": "前 情 · 其 二",
		"body": "绒灯是最后一盏灯里飞出的白蛾。\n灯灭那夜，它衔走了一点余火。",
		"hint": "按 Enter 继 续",
		"controls": false,
	},
	{
		"kicker": "前 情 · 其 三",
		"body": "余火只够照亮一段路。\n它要在风停之前，把火送到绯樱渡尽头的灯塔。",
		"hint": "按 Enter 继 续",
		"controls": false,
	},
	{
		"kicker": "操 作",
		"body": "",
		"hint": "按 Enter 开 始",
		"controls": true,
	},
]

@onready var bg: TextureRect = $Background
@onready var text_root: Control = $Panel
@onready var kicker: Label = $Kicker
@onready var body: Label = $Panel/Body
@onready var controls: Control = $Controls
@onready var hint: Label = $Hint
@onready var fade: ColorRect = $Fade

var _textures: Array[Texture2D] = []
var _step := 0
var _busy := false
var _hint_tween: Tween


func _ready() -> void:
	_textures = [
		preload("res://assets/background/prologue_1.png"),
		preload("res://assets/background/prologue_2.png"),
		preload("res://assets/background/prologue_3.png"),
		preload("res://assets/background/prologue_4.png"),
	]
	_show_step(0)


func _show_step(index: int) -> void:
	var s: Dictionary = STEPS[index]
	bg.texture = _textures[index]
	kicker.text = s["kicker"]
	body.text = s["body"]
	hint.text = s["hint"]
	var is_ctrl: bool = s["controls"]
	text_root.visible = not is_ctrl
	controls.visible = is_ctrl
	var target: Control = controls if is_ctrl else text_root
	target.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(target, "modulate:a", 1.0, 0.55)
	if _hint_tween != null:
		_hint_tween.kill()
	_hint_tween = create_tween().set_loops()
	_hint_tween.tween_property(hint, "modulate:a", 0.84, 1.3)
	_hint_tween.tween_property(hint, "modulate:a", 1.0, 1.3)


func _unhandled_input(event: InputEvent) -> void:
	if _busy:
		return
	if not (event.is_action_pressed("start") or event.is_action_pressed("ui_accept")):
		return
	_busy = true
	if _step < STEPS.size() - 1:
		_step += 1
		var target: Control = controls if STEPS[_step]["controls"] else text_root
		var tw := create_tween()
		tw.tween_property(target, "modulate:a", 0.0, 0.30)
		tw.tween_callback(func() -> void:
			_show_step(_step)
			_busy = false
		)
	else:
		var tw := create_tween()
		tw.tween_property(fade, "color:a", 1.0, 0.6)
		tw.tween_callback(func() -> void:
			get_tree().change_scene_to_file("res://scenes/main.tscn")
		)
