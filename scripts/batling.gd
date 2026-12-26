extends Node2D
## 脱去钟盘的小蝙蝠。保留关卡里肩、腕、翼指的分层拍动，表情附在脸上。
const BODY:=preload("res://assets/props/batling.png")
const GLOW:=preload("res://assets/props/glow.png")
const EYE:=Vector2(-35.1,15.8)
const CHEEK:=Vector2(-25.1,21.6)
var wings:=preload("res://scripts/wings.gd").new()
var blush:=0.0
var surprise:=0.0
var closed:=0.0
var time:=0.0
var face:=Node2D.new()
var lid:=ShaderMaterial.new()

func _ready()->void:
	var near:=Node2D.new()
	near.name="Near"
	add_child(near)
	add_child(wings)
	move_child(wings,0)
	wings.position=Vector2(15,11)
	wings.scale=Vector2(0.89,0.78)
	near.position=wings.position
	near.scale=wings.scale
	wings.self_modulate=Color(1.42,1.42,1.43)
	near.self_modulate=Color(1.55,1.51,1.54)
	var body:=Sprite2D.new()
	body.texture=BODY
	body.scale=Vector2.ONE*0.11
	body.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	# 眼皮用脸颊相邻的原画纸纹覆盖，眨眼时不留下黑边。
	lid.shader=Shader.new()
	lid.shader.code="""shader_type canvas_item;
	uniform float close = 0.0;
	varying vec4 tint;
	void vertex(){ tint = COLOR; }
	void fragment() {
		COLOR = texture(TEXTURE,UV,-0.65) * tint;
		vec2 eye = (UV - vec2(0.2456,0.6140))*vec2(1.0,0.94);
		float cover = 1.0-smoothstep(0.028,0.034,length(eye));
		vec3 cheek = texture(TEXTURE, UV+vec2(0.080,-0.033)).rgb;
		COLOR.rgb = mix(COLOR.rgb,cheek,cover*close);
	}"""
	body.material=lid
	add_child(body)
	move_child(body,1)
	add_child(face)
	face.draw.connect(_expression)

func flutter(dt:float,rate:float,happy:float,startled:float,fold:float)->void:
	time+=dt
	wings.animate(dt*rate,false,fold,0.0)
	blush=happy
	surprise=startled
	var blink:=smoothstep(0.994,1.0,cos(time*2.3+0.4))
	closed=maxf(blink*(1.0-surprise),blush)
	lid.set_shader_parameter("close",closed)
	face.queue_redraw()

func _expression()->void:
	if closed>0.0:
		face.draw_arc(EYE+Vector2(0,2),4.7,PI*1.15,PI*1.85,14,Color("3f2729",closed),2.2,true)
	if blush>0.0:
		face.draw_texture_rect(GLOW,Rect2(CHEEK-Vector2(23,15),Vector2(46,30)),false,Color("ff6175",blush))
		face.draw_set_transform(CHEEK,-0.10,Vector2(1,0.58))
		face.draw_circle(Vector2.ZERO,8.8,Color("ff6571",0.67*blush),true,-1,true)
		face.draw_set_transform(Vector2.ZERO)
		for i in 3:
			var p:=CHEEK+Vector2(i*4-3.0,-2.1)
			face.draw_line(p,p+Vector2(-1.8,4.0),Color("ffcebb",0.9*blush),1.4,true)
		face.draw_arc(Vector2(-40,22),3.1,0.22,2.71,12,Color("45252e",blush),1.45,true)
	if surprise>0.0:
		face.draw_circle(EYE,5.1,Color("ffecd1",surprise),true,-1,true)
		face.draw_circle(EYE,2.4,Color("3c2229",surprise),true,-1,true)
		face.draw_circle(Vector2(-40,23),2.2,Color("3e232d",surprise),true,-1,true)
