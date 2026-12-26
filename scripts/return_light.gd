extends Node2D
## 坠落时散在存灯石旁的回声。与关卡原有回声共用同一总数。
signal recovered(amount:int)
const STAR := preload("res://assets/props/echo.png")
const GLOW := preload("res://assets/props/glow.png")
var pieces: Array[int] = []
var slots: Array[Vector2] = []
var elapsed := 2.0
var origin := Vector2.ZERO
var sparkles: Array[Vector3] = []
@onready var game := get_parent()

func remaining() -> int:
	var total:=0
	for n in pieces: total+=n
	return total

func scatter(at:Vector2, added:int) -> void:
	var total:=remaining()+added
	pieces.clear()
	slots.clear()
	sparkles.clear()
	elapsed=0.0
	origin=at-Vector2(0,18)
	# 根据实际地面的宽度选择宽敞的一侧，避开尖刺和复活点本身。
	var side:=1.0
	var room:=144.0
	for ground in game.get_node("Terrain").get_children():
		var cs:CollisionShape2D=ground.get_node("CollisionShape2D")
		var half:Vector2=cs.shape.size*0.5
		var d:Vector2=at-cs.global_position
		if absf(d.x)>half.x or absf(d.y+half.y)>40.0: continue
		side=1.0 if d.x<=0 else -1.0
		room=half.x+absf(d.x)
		break
	# 连续失手时把旧的也带回来，每处可容纳多缕，无重叠或永久损失。
	var groups:=mini(3,total)
	for i in groups:
		var x:float=lerpf(49.0,minf(room-11,120.0),float(i)/2.0)
		slots.append(at+Vector2(side*x,-10.0-8.0*(i%2)))
		pieces.append(total/groups+int(i<total%groups))

func _physics_process(dt:float) -> void:
	elapsed+=dt
	if elapsed>0.055:
		var body:Vector2=game.player.global_position-Vector2(0,13)
		for i in pieces.size():
			if pieces[i]==0 or body.distance_to(slots[i])>26.0: continue
			var amount:=pieces[i]
			pieces[i]=0
			sparkles.append(Vector3(slots[i].x,slots[i].y,elapsed))
			recovered.emit(amount)
	while not sparkles.is_empty() and elapsed-sparkles[0].z>0.32: sparkles.pop_front()
	if elapsed<0.8 or remaining()>0 or not sparkles.is_empty(): queue_redraw()

func _draw() -> void:
	var warm:=Color("ffedac")
	# 温和地展开，复活后可立即操作。
	if elapsed<0.68:
		var u:=elapsed/0.68
		for i in 17:
			var v:=Vector2.from_angle(i*2.4)*Vector2(57,37)
			var p:=origin+v*(1.0-pow(1.0-u,3))-Vector2(0,24*u)
			draw_circle(p,1.7*(1.0-u*u),Color(warm,1.0-u*u),true,-1,true)
	for i in pieces.size():
		if pieces[i]==0: continue
		var t:=clampf(elapsed/(0.22+0.05*i),0,1)
		var q:=origin.lerp(slots[i],1-pow(1-t,2))
		q.y+=-sin(t*PI)*(21+6*i)+sin(elapsed*3+i*2)*3
		draw_texture_rect(GLOW,Rect2(q-Vector2(32,32),Vector2(64,64)),false,Color(warm,0.68))
		var r:=15.0+1.8*sin(i*2.1+elapsed*3.3)
		draw_texture_rect(STAR,Rect2(q-Vector2.ONE*r,Vector2.ONE*r*2),false)
		for j in pieces[i]-1:
			draw_circle(q+Vector2.from_angle(elapsed*2+TAU*j/(pieces[i]-1))*10,1.45,warm,true,-1,true)
	for spot in sparkles:
		var k:float=(elapsed-spot.z)/0.32
		for j in 6:
			var p:=Vector2(spot.x,spot.y)+Vector2.from_angle(j*2.4)*16*k-Vector2(0,20*k)
			draw_circle(p,1.6*(1-k),warm,true,-1,true)
