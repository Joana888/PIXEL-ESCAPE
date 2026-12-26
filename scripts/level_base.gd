extends Node2D
## 五关共用的关卡逻辑，处理回声、风柱、存灯石、点灯和转场。

const START_POS := Vector2(120, 430)

@export var target_count := 12
@export var next_scene := ""
@export var fade_tint := Color(0.10, 0.04, 0.08, 0.0)
@export var ending_line := "灯亮了"
@export var shaft_alpha := 0.11

@onready var camera = $RoomCamera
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
@onready var bat: Node2D = $Bat

var journey := preload("res://scripts/journey_hud.gd").new()
var drops := preload("res://scripts/return_light.gd").new()
var impact := preload("res://scripts/bat_impact.gd").new()
var guard := preload("res://scripts/echo_guard.gd").new()
var _loss := 0
var _bat_was_moving := false
var _bat_grace := 0.0
var _death_tick := -1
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
	# 终点灯火与吊灯中心对齐，灯塔的交互范围保持在地面。
	$Lighthouse/Glow.global_position = $Windows/Win4.global_position
	for e in echo_root.get_children():
		if e.has_signal("collected"):
			e.collected.connect(_on_echo_collected)
	chime.volume_db=-6.0
	fanfare.volume_db=-4.0
	soft.volume_db=-3.0
	player.fell.connect(_on_player_fell)
	lighthouse.activate_requested.connect(_on_lighthouse_requested)
	lighthouse.lit.connect(_on_lighthouse_lit)
	if bat != null and bat.has_signal("hit"):
		bat.hit.connect(_bat_hit)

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

	add_child(preload("res://scripts/atmosphere.gd").new())
	add_child(drops)
	add_child(guard)
	drops.recovered.connect(_recover)
	$HUD.add_child(impact)
	$HUD.add_child(journey)
	$HUD.move_child(journey,0)
	_update_hud()


func _physics_process(delta:float) -> void:
	if impact.active:
		player.modulate.a=impact.advance(delta)
		if not impact.active: _respawn(true)
		return
	_bat_grace=maxf(0,_bat_grace-delta)
	var p:Vector2=player.global_position
	player.in_wind=false
	for r in _wind_rects:
		if r.has_point(p):
			player.in_wind=true
			break

func _process(delta: float) -> void:
	if not lit and Input.is_action_just_pressed("restart"):
		get_tree().reload_current_scene()
		return
	if impact.active: return
	_t += delta
	var p: Vector2 = player.global_position
	camera.follow(player, delta)

	# 背景光柱轻微呼吸，不破坏原图构图
	for i in range(_shafts.size()):
		_shafts[i].modulate.a = shaft_alpha * (0.72 + 0.28 * sin(_t * 0.8 + i * 1.9))

	# 存灯石：靠近即点亮，成为回落点
	for cp in checkpoint_root.get_children():
		if cp in _activated:
			continue
		if absf(p.x - cp.global_position.x) < 48.0 and p.y < 480.0:
			_activated.append(cp)
			checkpoint = cp.global_position + Vector2(0, -15)
			if drops.remaining()>0: drops.scatter(checkpoint,0)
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


func _update_hud() -> void:
	count_label.text = "%d / %d" % [collected, target_count]
	_last_count = collected


func _on_echo_collected(_echo) -> void:
	collected += 1
	guard.check_echoes()
	chime.play()


func _on_lighthouse_requested() -> void:
	if lit or impact.active:
		return
	if collected >= target_count:
		lighthouse.light_up()
	else:
		soft.play()
		if drops.remaining()>0:
			drops.scatter(checkpoint,0)
			journey.announce("存灯石旁还有 %d 缕回声" % drops.remaining())
		else:
			journey.announce("还差 %d 缕回声" % (target_count-collected))


func _on_lighthouse_lit() -> void:
	lit = true
	player.resting=true
	player.set_process_input(false)
	fanfare.play()
	ending.text = ending_line
	var tw := create_tween()
	tw.tween_property($HUD/DawnWash, "color:a", 0.18, 1.8)
	tw.parallel().tween_property(ending, "modulate:a", 1.0, 0.85).set_delay(0.45)
	tw.tween_interval(2.1)
	tw.tween_property(_fade, "color:a", 1.0, 0.8)
	tw.tween_callback(func() -> void:
		if next_scene != "":
			get_tree().change_scene_to_file(next_scene)
		else:
			get_tree().change_scene_to_file("res://scenes/title.tscn")
	)


func _recover(amount:int) -> void:
	collected+=amount
	guard.check_echoes()
	_update_hud()
	chime.play()
	if drops.remaining()==0: journey.announce("散落的回声已拾回")

func _bat_hit() -> void:
	if lit or impact.active or _bat_grace>0.0: return
	guard.check_echoes()
	# 护身只化解普通接触。冲刺命中走原本的碎光、散落回声和存灯石重生。
	var dive:bool=bat.is_diving()
	if guard.unlocked and not dive:
		guard.on_contact()
		return
	if not _claim_death(): return
	guard.reset_contact()
	# 保持撞击的位置与姿势。角色退出物理空间，避免碎光期间捡到移动回声。
	camera.force_update_scroll()
	impact.start(player.get_global_transform_with_canvas()*Vector2(0,-10),dive)
	_bat_was_moving=bat.is_processing()
	bat.set_process(false)
	player.process_mode=Node.PROCESS_MODE_DISABLED
	drops.set_physics_process(false)
	journey.hint.hide()
	journey.note.modulate.a=0.0

func _on_player_fell() -> void:
	if _claim_death(): _respawn(false)

func _claim_death() -> bool:
	if lit or impact.active or _death_tick==Engine.get_physics_frames(): return false
	_death_tick=Engine.get_physics_frames()
	GameInput.deaths+=1
	_loss=mini(collected,randi_range(0,3))
	journey.update_total()
	return true

func _respawn(from_bat:bool) -> void:
	_bat_grace=1.05
	guard.reset_contact()
	collected-=_loss
	drops.scatter(checkpoint,_loss)
	player.reset_at(checkpoint)
	if from_bat:
		player.process_mode=Node.PROCESS_MODE_INHERIT
		player.modulate.a=1.0
		bat.disengage()
		bat.set_process(_bat_was_moving)
		drops.set_physics_process(true)
		journey.hint.show()
	bat.reset_contact()
	camera.offset=Vector2.ZERO
	camera.snap_to_spawn(checkpoint)
	_update_hud()
	var report:="回声散落  -%d" % _loss if _loss>0 else "回声安然无恙"
	var cause:="被俯冲击中" if impact.dive else "撞上蝙蝠"
	journey.announce((cause+"   ·   " if from_bat else "")+report)
	soft.play()
