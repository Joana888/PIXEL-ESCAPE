extends Node2D
## 两关共用的关卡逻辑：横版跟随、回收集光、风柱、存灯石、点亮灯塔与转场。

const WORLD_WIDTH := 2400.0
const WORLD_HEIGHT := 540.0
const START_POS := Vector2(120, 430)

@export var target_count := 12
@export var next_scene := ""
@export var fade_tint := Color(0.10, 0.04, 0.08, 0.0)
@export var ending_line := "灯亮了"
@export var shaft_alpha := 0.11

@onready var camera: Camera2D = $RoomCamera
@onready var player = $Player
@onready var lighthouse = $Lighthouse
@onready var echo_root: Node2D = $Echoes
@onready var checkpoint_root: Node2D = $Checkpoints
@onready var wind_root: Node2D = $Winds
@onready var count_label: Label = $HUD/Count
@onready var oil_bar: ProgressBar = $HUD/OilBar
@onready var ending: Label = $HUD/Ending
@onready var chime: AudioStreamPlayer = $Chime
@onready var fanfare: AudioStreamPlayer = $Fanfare
@onready var soft: AudioStreamPlayer = $Soft
@onready var dragon: Node2D = $Dragon

var collected := 0
var lit := false
var checkpoint := START_POS
var _last_count := -1
var _activated: Array[Node2D] = []
var _wind_rects: Array[Rect2] = []
var _t := 0.0
var _fade: ColorRect
var _shafts: Array[Sprite2D] = []


func _ready() -> void:
	for e in echo_root.get_children():
		if e.has_signal("collected"):
			e.collected.connect(_on_echo_collected)
	player.fell.connect(_on_player_fell)
	lighthouse.activate_requested.connect(_on_lighthouse_requested)
	lighthouse.lit.connect(_on_lighthouse_lit)
	if dragon != null and dragon.has_signal("hit"):
		dragon.hit.connect(_on_player_fell)

	for w in wind_root.get_children():
		if w.has_method("get_area_rect"):
			_wind_rects.append(w.get_area_rect())
	for i in range(4):
		var s := get_node_or_null("Shaft%d" % i) as Sprite2D
		if s != null:
			_shafts.append(s)

	_fade = ColorRect.new()
	_fade.color = Color(fade_tint.r, fade_tint.g, fade_tint.b, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	$HUD.add_child(_fade)
	_fade.z_index = 20

	_update_hud()


func _process(delta: float) -> void:
	_t += delta
	var p: Vector2 = player.global_position
	camera.position.x = clampf(p.x, 480.0, WORLD_WIDTH - 480.0)

	# 背景光柱轻微呼吸，不破坏原图构图
	for i in range(_shafts.size()):
		_shafts[i].modulate.a = shaft_alpha * (0.72 + 0.28 * sin(_t * 0.8 + i * 1.9))

	# 风柱判定
	var in_wind := false
	for r in _wind_rects:
		if r.has_point(p):
			in_wind = true
			break
	player.in_wind = in_wind

	# 存灯石：靠近即点亮，成为回落点
	for cp in checkpoint_root.get_children():
		if cp in _activated:
			continue
		if p.distance_to(cp.global_position) < 100.0:
			_activated.append(cp)
			checkpoint = cp.global_position + Vector2(0, -32)
			cp.light_up()
			player.add_light_boost(0.4)
			if _activated.size() > 1:
				soft.play()
			break

	# 靠近灯火回油
	if p.distance_to(lighthouse.global_position + Vector2(0, -90)) < 190.0:
		player.add_light_boost(0.2)
	for cp in _activated:
		if p.distance_to(cp.global_position) < 130.0:
			player.add_light_boost(0.2)
			break

	if collected != _last_count:
		count_label.text = "%d / %d" % [collected, target_count]
		_last_count = collected
	oil_bar.value = player.lamp_oil

	if Input.is_action_just_pressed("restart"):
		get_tree().reload_current_scene()


func _update_hud() -> void:
	count_label.text = "%d / %d" % [collected, target_count]
	_last_count = collected


func _on_echo_collected(_echo) -> void:
	collected += 1
	chime.play()


func _on_lighthouse_requested() -> void:
	if lit:
		return
	if collected >= target_count:
		lighthouse.light_up()
	else:
		soft.play()


func _on_lighthouse_lit() -> void:
	lit = true
	fanfare.play()
	ending.text = ending_line
	var tw := create_tween()
	tw.tween_property($HUD/DawnWash, "color:a", 0.26, 2.0)
	tw.tween_property(ending, "modulate:a", 1.0, 1.2)
	tw.tween_interval(1.6)
	tw.tween_property(_fade, "color:a", 1.0, 0.8)
	tw.tween_callback(func() -> void:
		if next_scene != "":
			get_tree().change_scene_to_file(next_scene)
		else:
			get_tree().change_scene_to_file("res://scenes/title.tscn")
	)


func _on_player_fell() -> void:
	player.reset_at(checkpoint)
	soft.play()
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", 0.70, 0.18)
	tw.tween_property(_fade, "color:a", 0.0, 0.45)
