extends "res://scripts/stardust.gd"
## 回声跟着各自的岛，岛碎裂后还能从空中拾取。
@export var platform: NodePath
@onready var anchor: Node2D = get_node(platform)
func _process(dt:float) -> void:
	position.x = anchor.position.x
	_base_y = anchor.position.y-35.0
	super._process(dt)
