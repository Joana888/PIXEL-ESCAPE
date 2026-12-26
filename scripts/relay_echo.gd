extends "res://scripts/stardust.gd"
## 移动风口与回声的横坐标在每个物理步对齐。
@export var platform: NodePath
@onready var wind: Node2D = get_node(platform)

func _physics_process(_dt:float) -> void:
	global_position.x=wind.global_position.x
