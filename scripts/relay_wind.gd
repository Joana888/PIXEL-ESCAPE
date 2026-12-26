extends "res://scripts/updraft.gd"
## 鸣风谷的接力风口。青色翼标会随气流移动，末端的金色纸箭指向落脚岛。
@export var sway := 0.0
@export var frequency := 0.0
@export var initial_angle := 0.0
@export var exit_to: NodePath
@onready var target: Node2D = get_node(exit_to)
var route_echoes: Array[Node2D] = []
var _origin := 0.0
var _clock := 0.0
var _guide := 0.0

func _ready() -> void:
	_origin=position.x
	drift(0.0)

func drift(dt:float) -> void:
	_clock+=dt
	position.x=_origin+sway*sin(frequency*_clock+initial_angle)

func _process(dt:float) -> void:
	super._process(dt)
	var d:Vector2=player.global_position-global_position
	var approach:=absf(d.x)<area_width*0.7 and d.y<38 and d.y> -area_height*0.5-88
	_guide=move_toward(_guide,1.0 if approach else 0.0,dt*5.4)

func _draw() -> void:
	super._draw()
	var base:=Vector2(0,area_height*0.5-14)
	var top:=Vector2(0,-area_height*0.5)
	if sway>0:
		var rail:=Vector2(_origin-position.x,base.y)
		var span:=Vector2(sway,0)
		draw_line(rail-span,rail+span,Color("145149ac"),3,true)
		draw_line(rail-span,rail+span,Color("eefff3d9"),1,true)
		for k in [-1,1]:
			var point:Vector2=rail+k*span
			draw_circle(point,3.4,Color("18565b"),true,-1,true)
			draw_circle(point,2,Color("b9ffff"),true,-1,true)
		draw_arc(base,16,0,TAU,36,Color("194c57a6"),1.5,true)
		draw_arc(base,14.5,0,TAU,36,Color("abfffb"),1.3,true)
	# 在横向换风处用几枚空心箭羽短暂引路。亮起后始终指向下一道风的实际位置。
	if _guide<=0.0 or not is_instance_valid(target):return
	var next_wind:=target.has_method("get_area_rect")
	if not route_echoes.any(is_instance_valid):return
	var diff:=target.global_position-global_position
	if next_wind:diff.y+=target.area_height*0.22
	var delta:=diff-top
	var dir:=signf(delta.x)
	var start:=top+Vector2(dir*(area_width/2+10),-9)
	var end:=diff-Vector2(dir*35,0)
	var control:=(start+end)*0.5+Vector2(0,-40)
	for j in 4:
		var u:=fposmod(j*0.25+t*0.66,1.0)
		var a:=start.lerp(control,u)
		var b:=control.lerp(end,u)
		var center:=a.lerp(b,u)
		var v:=a.direction_to(b)
		var n:=v.orthogonal()
		var strength:=sin(u*PI)*_guide
		var pts:=PackedVector2Array([center-v*4-n*5,center+v*2,center-v*4+n*5])
		draw_polyline(pts,Color("123f50",0.92*strength),4.0,true)
		draw_polyline(pts,Color(Color("c3fffb") if next_wind else GOLD,strength),2.25,true)
