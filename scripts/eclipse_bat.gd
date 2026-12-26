extends Node2D
## 月蚀守钟者。原点固定在胸针，所有姿态都围绕胸针旋转。
const BODY := preload("res://assets/props/bat.png")
const GLOW := preload("res://assets/props/glow.png")
const GOLD := Color("f6c375")
const LIGHT := Color("fff3bf")
const INK := Color("281938")

# 延用同一套双翼节拍、纸张噪点、前后景分层，替换为镶金的长指翼。
class Mantle extends "res://scripts/wings.gd":
	var silk:=Color("702d68")
	var edge:=Color("f1b463")
	var rank:=1
	var radiance:=0.0

	func arc_points(a:Vector2,b:Vector2,c:Vector2)->PackedVector2Array:
		var line:=PackedVector2Array()
		for i in 13:
			var u:=i/12.0
			line.append(a.lerp(b,u).lerp(b.lerp(c,u),u))
		return line

	func wing(canvas:Node2D,far:bool)->void:
		var t:=beat+(0.38 if far else 0.0)
		var bend:=maxf(0,-cos(t-0.4))
		var side:=-1.0 if far else 1.0
		var shoulder:=Vector2(-9*side,-5)
		var waist:=Vector2(23*side,3)
		var wrist:=Vector2(side*(18+10*bend+7*sin(t)),-14+49*sin(t-0.21))
		var tip:=Vector2(side*(93-12*bend-9*absf(sin(t))),-12+101*sin(t-0.89))
		var middle:=Vector2(side*(74-11*bend),-6+62*sin(t-0.66))
		var little:=Vector2(side*(52-5*bend),-4+34*sin(t-0.43))
		wrist=wrist.lerp(Vector2(side*29,-60),flare).lerp(Vector2(22,-23),tuck)
		tip=tip.lerp(Vector2(side*95,-105),flare).lerp(Vector2(99,-31 if far else 9),tuck)
		middle=middle.lerp(Vector2(side*81,-68),flare).lerp(Vector2(77,-12 if far else 13),tuck)
		little=little.lerp(Vector2(side*60,-32),flare).lerp(Vector2(51,0 if far else 11),tuck)
		var sign_y:=clampf(-wrist.y/17,-1,1)
		var bow:=wrist.lerp(tip,0.48)+Vector2(-side*9,-16*sign_y)
		var ridge:=arc_points(shoulder,shoulder.lerp(wrist,0.47)+Vector2(-8*side,-6*sign_y),wrist)
		ridge.append_array(arc_points(wrist,bow,tip).slice(1))
		var fingers:=[tip,middle,little,waist]
		var contour:=ridge.duplicate()
		var seam:=PackedVector2Array()
		for j in 3:
			var a:Vector2=fingers[j]
			var b:Vector2=fingers[j+1]
			var c:=a.lerp(b,0.5).lerp(wrist,0.37)+Vector2(0,-6*sign_y)
			var panel:=arc_points(a,c,b)
			contour.append_array(panel.slice(1))
			for pt in panel:
				seam.append(pt.lerp(wrist,0.16))
		var shadow:=Color("261d39").lerp(silk,0.15)
		var fabric:=silk.darkened(0.35 if far else 0.07)
		var trim:=edge.darkened(0.25 if far else 0.0)
		var hub:=wrist.lerp(little,0.29)
		if canvas==null:
			_capture(far,contour,hub)
			return
		# 三角扇让翼膜拍平、翻面时不出现自交面片。
		for i in contour.size():
			var a:=contour[i]
			var b:=contour[(i+1)%contour.size()]
			if absf((a-hub).cross(b-hub))<0.001:continue
			var tint:=fabric.lerp(shadow,0.45 if i<24 else 0.12*(i/12-2))
			canvas.draw_polygon(PackedVector2Array([hub,a,b]),PackedColorArray([shadow,tint,tint]))
		canvas.draw_polyline(contour,Color(trim,0.82),1.45,true)
		canvas.draw_polyline(ridge,shadow,4.5,true)
		canvas.draw_polyline(ridge,trim,2.15,true)
		canvas.draw_polyline(seam,Color(trim,0.78),1.0,true)
		for i in 3:
			var pt:Vector2=fingers[i]
			var delta:Vector2=pt-wrist
			var d:=delta.normalized()
			canvas.draw_line(wrist,pt,Color(trim,0.68),1.0,true)
			var length:=delta.length()
			if length<12.0:continue
			var h:=minf(21.0,length*0.4)
			var q:=pt-d*h*0.48
			var w:=d.orthogonal()*(2.3 if i==0 else 1.9)*clampf(length/30.0,0,1)
			canvas.draw_colored_polygon(PackedVector2Array([pt+d*(4 if i==0 else 2),q+w,pt-d*h,q-w]),trim)
			if rank>=2:
				canvas.draw_circle(pt-d*h*1.21,1.3,Color("ffeccb"),true,-1,true)
		canvas.draw_circle(wrist,3.4,trim,true,-1,true)
		canvas.draw_circle(wrist,1.85,shadow,true,-1,true)
		if rank==3 or radiance>0.5:
			for j in range(4,24,4):
				canvas.draw_circle(ridge[j].lerp(hub,0.16),1.3,trim,true,-1,true)

var _contact:=preload("res://scripts/bat_contact.gd").new()
var _joint:=Node2D.new()
var _back:=Node2D.new()
var _body:=Sprite2D.new()
var _wing:=Mantle.new()
var _near:=Node2D.new()
var _front:=Node2D.new()
var _time:=0.0
var _phase:=1
var _charge:=0.0
var _dive:=0.0
var _hit:=0.0
var _cure:=0.0
var _ruby:=Color("ec567b")
var _gilt:=GOLD

func _ready()->void:
	add_child(_joint)
	_joint.add_child(_back)
	_back.draw.connect(_dial)
	_near.name="Near"
	_joint.add_child(_near)
	_joint.add_child(_wing)
	_joint.move_child(_wing,1)
	_body.texture=BODY
	_body.scale=Vector2.ONE*0.113
	_body.position=Vector2(10,-8)
	_joint.add_child(_body)
	_joint.move_child(_body,2)
	_joint.add_child(_front)
	_front.draw.connect(_mask)
	_wing.position=Vector2(13,-9)
	_near.position=_wing.position
	_wing.beat=5.45
	pose(0,1,0,0,0,0)

func pose(dt:float, phase:int, charge:float, dive:float, hit:float, relief:float) -> void:
	_time+=dt
	_phase=clampi(phase,1,3)
	_cure=clampf(relief,0,1)
	_charge=clampf(charge,0,1)*(1-_cure)
	_dive=clampf(dive,0,1)*(1-_cure)
	_hit=clampf(hit,0,1)
	var ruby:Color=[Color("dc68a9"),Color("fe416e"),Color("ff4e29")][_phase-1]
	var silk:Color=[Color("664381"),Color("94285e"),Color("c73345")][_phase-1]
	_ruby=ruby.lerp(Color("abdccc"),_cure)
	_gilt=GOLD.lerp(LIGHT,_charge*0.85+0.15*_cure)
	_wing.rank=_phase if _cure<0.45 else 1
	_wing.silk=silk.lerp(_ruby,0.46*_charge).lerp(Color("80acb6"),_cure)
	_wing.edge=_gilt
	_wing.radiance=_charge
	_wing.animate(dt*(0.51+0.074*_phase-0.16*_cure),_charge>0.12,_dive,smoothstep(0.1,1,_charge))
	_joint.rotation=0.051*sin(_wing.beat-0.7)+0.11*_charge-0.22*_dive+0.032*_hit
	_joint.modulate=Color.WHITE*(1.0+_hit*0.22)
	_joint.modulate.a=1.0
	_body.modulate=Color(1.13,1.08,1.24).lerp(Color(1.75,1.72,1.68),_cure)
	_contact.pose(global_position,_body,_wing)
	_back.queue_redraw()
	_front.queue_redraw()

func _glow(layer:Node2D, p:Vector2, diameter:float, color:Color)->void:
	var box:=Vector2.ONE*diameter
	layer.draw_texture_rect(GLOW,Rect2(p-box*0.5,box),false,color)

func _gem(layer:Node2D, p:Vector2, dir:Vector2, size:float, col:Color)->void:
	var d:=dir*size
	var n:=d.orthogonal()*0.38
	layer.draw_colored_polygon(PackedVector2Array([p+d,p+n,p-d,p-n]),col)
	layer.draw_colored_polygon(PackedVector2Array([p+d,p+n,p-d]),col.lightened(0.45))

func _dial()->void:
	var restless:=(_phase-1)*0.5*(1-_cure)
	var radius:float=(62+restless*11+_charge*12+sin(_time*2)*1.6)*(1-0.28*_dive)
	var angle:=_time*(0.21+0.055*_phase)
	var glow_strength:=0.36+_charge*0.44+restless*0.14
	_glow(_back,Vector2.ZERO,radius*3.6,Color(_ruby,glow_strength))
	_back.draw_circle(Vector2.ZERO,radius,Color(INK,0.36*(1-_cure)),true,-1,true)
	_back.draw_circle(Vector2.ZERO,radius,Color(_gilt,0.9),false,1.4,true)
	_back.draw_circle(Vector2.ZERO,radius-4,Color(_gilt,0.55),false,0.85,true)
	for i in 12:
		var a:=TAU*i/12+angle
		_back.draw_arc(Vector2.ZERO,radius-10,a+0.026,a+0.48,12,Color(_ruby,0.65),2.8,true)
		var d:=Vector2.from_angle(a)
		var major:=i%3==0
		_gem(_back,d*radius,d,(9.5 if major else 4.0)+restless*4,_gilt)
		_back.draw_circle(d*(radius-15),1.65 if major else 1.1,LIGHT,true,-1,true)
		if restless>0.01:
			var spike:=Vector2.from_angle(a+PI/12)
			_gem(_back,spike*(radius+5),spike,restless*10+4,_ruby)
	for sign_x in [-1.0,1.0]:
		var theta:float=-angle*0.46+sign_x*PI/2.0
		_back.draw_arc(Vector2.ZERO,radius+9,theta-0.50,theta+0.46,24,Color(_gilt,0.68),1.2,true)
	# 两枚挂在钟盘上的流苏，俯冲时随风向后摆。
	for i in 2:
		var base:=Vector2(-0.52 if i==0 else 0.55,0.84)*radius
		var strand:=Vector2.DOWN.rotated(-_dive*1.17+sin(_time*3.6+i)*0.18)
		var lower:=base+strand*(25 if i==0 else 18)
		_back.draw_line(base,lower,_gilt,1.0,true)
		_back.draw_circle(base+strand*8,2.0,_gilt,true,-1,true)
		_gem(_back,lower,strand,8.0,_gilt)
		_gem(_back,lower,strand,4.4,_ruby)

func _mask()->void:
	# 双耳之间的小冠与眉间红玉。
	var at:=Vector2(-39,-24)
	var crown:=PackedVector2Array([Vector2(-13,1),Vector2(-17,-15),Vector2(-7,-9),Vector2(0,-25),Vector2(6,-10),Vector2(15,-18),Vector2(11,0)])
	for i in crown.size():crown[i]+=at
	_front.draw_colored_polygon(crown,Color("923b53").lerp(Color("6594a2"),_cure))
	crown.append(crown[0])
	_front.draw_polyline(crown,_gilt,1.8,true)
	_gem(_front,at+Vector2(0,-8),Vector2.UP,7.5,_gilt)
	_gem(_front,at+Vector2(0,-7.5),Vector2.UP,4.4,_ruby)
	for i in [1,3,5]:
		_front.draw_circle(crown[i],2.0,LIGHT,true,-1,true)
	var eye:=Vector2(-53.3,0.5)
	_glow(_front,eye,34,Color(_ruby,0.82))
	var blink:=1-smoothstep(0.987,1,cos(_time*1.98+0.43))*0.87*(1-_charge)
	_front.draw_set_transform(eye,0.22*(1-_cure),Vector2(1,blink))
	_front.draw_circle(Vector2.ZERO,4.9,INK,true,-1,true)
	_front.draw_circle(Vector2.ZERO,3.7,_ruby,true,-1,true)
	_front.draw_circle(Vector2(-0.7,0.2),2.35,LIGHT,true,-1,true)
	_front.draw_set_transform(Vector2.ZERO)
	_front.draw_line(eye+Vector2(-5,-2),eye+Vector2(8,-8+5*_cure),Color(_gilt,1-_cure),1.5,true)
	var pulse:=sin(5.0*_time+0.3)*0.7
	var size:=18+_charge*4+_hit*5+pulse-4*_cure
	_glow(_front,Vector2.ZERO,100+_charge*35,Color(_ruby,0.71))
	_front.draw_circle(Vector2.ZERO,size+3,INK,true,-1,true)
	_front.draw_circle(Vector2.ZERO,size+1,_gilt,false,1.35,true)
	for i in 8:
		var dir:=Vector2.from_angle(i*TAU/8+sin(_time*1.3)*0.1)
		_gem(_front,dir*(size+1),dir,(7.0 if i%2==0 else 3.3)+_charge*3,_gilt)
	_front.draw_circle(Vector2.ZERO,size-2,_ruby,true,-1,true)
	_front.draw_circle(Vector2(-2,-1),size-4,INK.lerp(_ruby,0.32),true,-1,true)
	_glow(_front,Vector2.ZERO,58,Color(_ruby,0.96))
	_gem(_front,Vector2.ZERO,Vector2.UP,size*0.83,LIGHT)
	_gem(_front,Vector2.ZERO,Vector2.RIGHT,size*0.57,LIGHT)
	_front.draw_circle(Vector2.ZERO,3.7+_charge*1.8,Color.WHITE,true,-1,true)
	if _hit>0.01:
		_glow(_front,Vector2.ZERO,147,Color(LIGHT,_hit))
		_front.draw_circle(Vector2.ZERO,size+11+(1-_hit)*18,Color(LIGHT,_hit),false,2,true)

func touches_moth(previous_relative:Vector2,current_relative:Vector2)->bool:
	return _contact.touches(previous_relative,current_relative,5.0)
