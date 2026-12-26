extends Camera2D
## 五关共用的纵向跟随。只移动视野，绝不改变角色的位置和速度。
## 坐标均以 960 × 540 的逻辑画幅计算。地面仍按原版构图取景。
const HALF := Vector2(480.0, 270.0)
const TOP_FOCUS := 228.0
const LOW_FOCUS := 308.0
const IDLE_FOCUS := 263.0
const FOOT_ROOM := 90.0
const HEAD_ROOM := 128.0
const LOOK_TIME := 0.035
const EXTRA_LOOK_DOWN := 40.0

@onready var scenery: Sprite2D = $"../Backdrop"
@onready var vines: Node2D = $"../Vines"

var _settled_for := 0.0

func _ready() -> void:
	_sync_layers()

func follow(body: CharacterBody2D, dt: float) -> void:
	var p := body.global_position
	var aim_x := clampf(p.x, limit_left + HALF.x, limit_right - HALF.x)
	position.x = lerpf(position.x, aim_x, 1.0 - exp(-22.0 * dt))

	# 镜头上行和下行使用不同的跟随线。普通地面跳、在高处微调和
	# 浮岛自身的起伏都留在缓冲区里，越过顶点时也不会马上反向甩镜。
	var home := limit_bottom - HALF.y
	var lift := home - position.y
	var predicted_y := p.y + clampf(body.velocity.y * LOOK_TIME, -32.0, 42.0)
	# 越过原画幅后，在最高的一段弧线上多露出一点脚下的岛沿。
	# 视线渐变，仍旧跟随玩家向上，不设固定的最高机位。
	var down_bias := EXTRA_LOOK_DOWN * smoothstep(0.0, 160.0, -p.y)
	var target := maxf(0.0, clampf(lift, TOP_FOCUS - down_bias - predicted_y, LOW_FOCUS - down_bias - predicted_y))
	_settled_for = _settled_for + dt if body.is_on_floor() else 0.0
	var speed := 12.0 if target > lift else 10.5
	if _settled_for > 0.14:
		# 落脚后缓缓把落点放回画面中部。停在浮岛时不跟着几像素的浮动摇晃。
		var rest := maxf(0.0, IDLE_FOCUS - p.y)
		if rest > 0.0:
			rest = clampf(lift, rest - 6.0, rest + 6.0)
		target = rest
		speed = 5.5
	lift = lerpf(lift, target, 1.0 - exp(-speed * dt))
	# 极低帧率时同样只约束镜头。向上的空间没有上限，下落仍能看到地面。
	lift = clampf(lift, maxf(0.0, HEAD_ROOM - p.y), maxf(0.0, limit_bottom - FOOT_ROOM - p.y))
	if lift < 0.08: lift = 0.0
	position.y = home - lift
	_sync_layers()

func snap_to_spawn(p: Vector2) -> void:
	_settled_for = 0.0
	position = Vector2(clampf(p.x, limit_left + HALF.x, limit_right - HALF.x), limit_bottom - HALF.y)
	_sync_layers()
	force_update_scroll()

func _sync_layers() -> void:
	# 背景预留上下余量，远景缓慢位移、近景跟随世界坐标。
	# 飘得再高也只有远景的视差会饱和，角色和镜头继续上升。
	var half_art := scenery.texture.get_size() * scenery.scale * 0.5
	var margin := half_art - HALF - Vector2(4.0, 4.0)
	var progress := (position.x - HALF.x - limit_left) / (limit_right - limit_left - 2.0 * HALF.x)
	var travel := minf(127.1, margin.x)
	var pan := lerpf(travel, -travel, progress)
	var lift := limit_bottom - HALF.y - position.y
	var rise := clampf(-8.0 + lift * 0.069, -margin.y, margin.y)
	scenery.position = position + Vector2(pan, rise)
	vines.position.y = position.y - HALF.y - 14.0
