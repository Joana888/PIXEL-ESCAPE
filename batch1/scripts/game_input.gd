extends Node
## 启动时把按键注册进 InputMap，场景里直接用动作名。


func _ready() -> void:
	_ensure("move_left", [KEY_A, KEY_LEFT])
	_ensure("move_right", [KEY_D, KEY_RIGHT])
	_ensure("jump", [KEY_W, KEY_UP, KEY_SPACE])
	_ensure("glide", [KEY_SHIFT])
	_ensure("interact", [KEY_E])
	_ensure("restart", [KEY_R])
	_ensure("start", [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE])


func _ensure(action: StringName, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for key in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = key
		InputMap.action_add_event(action, ev)
