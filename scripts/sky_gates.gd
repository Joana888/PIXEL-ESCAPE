extends Node2D
## 五地的纸灯塔。图集按实际塔宽的四倍绘制，出光沿就是飞行缺口的碰撞边界。
const TOWERS := preload("res://assets/props/paper_lighthouses.svg")
const HALO := preload("res://assets/props/glow.png")
const LAMP := Color("ffbd58")
const LIGHT := Color("fff9c8")
const FIBER := """
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D grain : filter_linear, repeat_enable;
void fragment(){
	// 以塔的纹理坐标定位，纸张颗粒和渗色会随塔一起移动。
	if (TEXTURE_PIXEL_SIZE.x < .001) {
		vec2 p = UV / TEXTURE_PIXEL_SIZE;
		float tooth = texture(grain,p/480.).r-.5;
		float fiber = texture(grain,p/vec2(1360.,540.)).r-.5;
		float wash = texture(grain,p/3960.).r-.5;
		COLOR.rgb += vec3(.091*tooth+.041*fiber+.058*wash);
	}
}
"""
@onready var g = get_parent()

func _ready() -> void:
	var pixels := PackedByteArray()
	pixels.resize(128*128)
	var rng := RandomNumberGenerator.new()
	rng.seed = 701
	for i in pixels.size():
		pixels[i] = rng.randi() & 255
	var paper := Image.create_from_data(128,128,false,Image.FORMAT_L8,pixels)
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = FIBER
	mat.set_shader_parameter("grain",ImageTexture.create_from_image(paper))
	material = mat

func halo(p:Vector2,n:float,c:Color) -> void:
	draw_texture_rect(HALO,Rect2(p-Vector2.ONE*n*.5,Vector2.ONE*n),false,c)

func spark(p:Vector2,r:float,c:Color) -> void:
	if r < .4: return
	halo(p,r*5,Color(c,c.a*.51))
	draw_circle(p,r*.52,c,true,-1,true)

func _lamp(p:Vector2,dir:float,index:int,lit:float,depth:float,mirror:float) -> void:
	draw_set_transform(p,0,Vector2(mirror,dir))
	var h := minf(431.,depth+1.)
	draw_texture_rect_region(TOWERS,Rect2(-42.,0.,84.,h),Rect2(index*336.,0.,336.,h*4.))
	var pulse := .53+.29*sin(g.clock*2.7+depth)+.18*cos(g.clock*4.8+index)
	halo(Vector2(0,31),94.,Color(LAMP,.32+.14*pulse+.22*lit))
	halo(Vector2(0,31),32.,Color(LIGHT,.33+.28*pulse+.26*lit))
	draw_texture_rect(HALO,Rect2(-54,-12,108,29),false,Color(LAMP,.41+.36*lit))
	if lit>.02: halo(Vector2(0,3),105.,Color(LAMP,lit*.38))
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	if g.mode!=g.Mode.READY:
		modulate.a=smoothstep(.0,.21,g.age) if g.mode==g.Mode.PLAY else 1.
		for q in g.gates:
			var dx:float=q.x-g.distance
			var x:float=g.PX+dx
			if x>1018 or x< -58:continue
			var y0:float=q.center-q.gap*.5
			var y1:float=q.center+q.gap*.5
			var lit:=1.-smoothstep(20.,163.,absf(dx))
			var facing:=1. if int(q.x / 300.)%2==0 else -1.
			_lamp(Vector2(x,y0),-1,q.chapter,lit,y0,facing)
			_lamp(Vector2(x,y1),1,q.chapter,lit,540-y1,-facing)
			if not q.passed:
				var p:=Vector2(x,q.center)
				var rise:=.5+.5*sin(g.clock*2.2+q.x)
				halo(p,49.,Color("e893547a"))
				spark(p,5.7+rise,LIGHT)
				halo(p,14.,Color("fffdf7da"))
			elif dx> -165:
				var u:=clampf((-dx-47)/118.,0,1)
				for i in 7:
					var a:=i*2.4
					var pos:=Vector2(x,q.center)+Vector2.from_angle(a)*(7.+u*(21.+i%3*6.))
					spark(pos,4.5*(1.-u),Color(LIGHT,1.-u))
	else:modulate.a=1
	if g.mode==g.Mode.LOST:
		var u:=minf(1.,g.age/.56)
		if u<1:
			for i in 18:
				var v:=Vector2.from_angle(i*2.4)
				spark(g.lost_at+v*(15+u*(55+i%4*12))+Vector2.DOWN*60*u*u,(1.-u)*6.,LIGHT)
			halo(g.lost_at,190,Color("ff986a",.85*(1.-u)))
		return
	var center:=Vector2(g.PX,g.height)
	halo(center,113,Color("ffd788",.52+g.kick*1.8))
	for i in 10:
		var f:=fposmod(i*.1+g.clock*1.27,1.)
		var pt:Vector2=center+Vector2(-17-f*93,4+sin(i*47+g.clock*4.)*8.*f-clampf(g.vy,-230,240)*.16*f)
		spark(pt,3.6*(1.-f),Color(LIGHT,.82*(1.-f)))
