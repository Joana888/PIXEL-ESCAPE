extends Node2D
## 蝙蝠接触的独立反馈。两个场景都用逻辑画幅，时间随关卡暂停，不改变全局时速。
const FONT := preload("res://assets/fonts/serif.ttf")
const GLOW := preload("res://assets/props/glow.png")
const LIGHT := Color("fff5cf")
const GOLD := Color("ffcf83")
const RED := Color("ff646f")
const HOLD := 0.125
const LENGTH := 0.70

var age := LENGTH
var center := Vector2.ZERO
var active := false
var dive := false
var thud := AudioStreamPlayer.new()
var ring := AudioStreamPlayer.new()
var shade := GradientTexture2D.new()

func _ready() -> void:
	z_index=30
	visible=false
	thud.stream=preload("res://assets/audio/impact.wav")
	thud.pitch_scale=0.64
	thud.volume_db=-3.0
	add_child(thud)
	ring.stream=preload("res://assets/audio/chime.wav")
	ring.pitch_scale=0.50
	ring.volume_db=-8.0
	add_child(ring)
	shade.width=384
	shade.height=216
	shade.fill=GradientTexture2D.FILL_RADIAL
	shade.fill_from=Vector2(0.5,0.5)
	shade.fill_to=Vector2(1,1)
	shade.gradient=Gradient.new()
	shade.gradient.offsets=PackedFloat32Array([0,0.42,0.73,1])
	shade.gradient.colors=PackedColorArray([Color("2a11350e"),Color("35112841"),Color("84173794"),Color("fa404ccd")])

func start(at:Vector2,from_dive:=false) -> void:
	dive=from_dive
	center=at
	age=0.0
	active=true
	show()
	thud.play()
	queue_redraw()

# 先留下碰撞那一帧，再让绒灯碎成纸片。
func advance(dt:float) -> float:
	if age<HOLD and age+dt>=HOLD: ring.play()
	age+=dt
	if age>=LENGTH:
		active=false
		hide()
	queue_redraw()
	return 1.0-smoothstep(HOLD,HOLD+0.13,age)

func _kite(p:Vector2,v:Vector2,length:float,width:float,c:Color) -> void:
	var axis:=v*length
	var norm:=v.orthogonal()*width
	draw_colored_polygon(PackedVector2Array([p+axis,p+norm,p-axis*0.63,p-norm]),c)

func _caption(alpha:float) -> void:
	var anchor:=Vector2(clampf(center.x,130,830),center.y+(103 if center.y<295 else -105))
	anchor.y+=6*(1.0-smoothstep(0.03,0.18,age))
	draw_set_transform(anchor.round())
	var edge:=PackedVector2Array([Vector2(-115,0),Vector2(-95,-19),Vector2(95,-19),Vector2(115,0),Vector2(95,19),Vector2(-95,19),Vector2(-115,0)])
	draw_colored_polygon(edge.slice(0,6),Color("370f26",0.94*alpha))
	draw_polyline(edge,Color("ffa18b",0.94*alpha),1.4,true)
	for side in [-1,1]:
		_kite(Vector2(side*92,0),Vector2.UP,7,3.3,Color(GOLD,alpha))
		_kite(Vector2(side*82,0),Vector2.UP,3,1.6,Color(GOLD,alpha))
	var text:="被俯冲击中" if dive else "撞上了蝙蝠"
	var base:=roundf((FONT.get_ascent(21)-FONT.get_descent(21))*0.5)
	draw_string(FONT,Vector2(-79,base),text,HORIZONTAL_ALIGNMENT_CENTER,158,21,Color(LIGHT,alpha))
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	if not active:return
	var u:=clampf((age-HOLD)/(LENGTH-HOLD),0,1)
	var out:=1.0-smoothstep(0.50,LENGTH,age)
	var shock:=1.0-smoothstep(0.09,0.33,age)
	var pulse:=smoothstep(0.0,0.135,age)
	draw_texture_rect(shade,Rect2(0,0,960,540),false,Color(1,1,1,out*(0.78+0.22*shock)))
	draw_rect(Rect2(1,1,958,538),Color(RED,shock*0.78),false,5.0)
	var radius:=30.0+10.0*pulse+58*u*(2-u)
	draw_texture_rect(GLOW,Rect2(center-Vector2.ONE*93,Vector2.ONE*186),false,Color(RED,(0.10+0.55*smoothstep(HOLD-0.02,HOLD+0.09,age))*out))
	for i in 4:
		var a:float=PI*(i*0.5+0.04+u*0.16)
		draw_arc(center,radius,a,a+1.22,18,Color(RED,(1-u)*out),4.0-3.0*u,true)
		draw_arc(center,radius-3,a,a+1.22,18,Color(LIGHT,(1-u)*out),1.5,true)
	if shock>0:
		for i in 10:
			var v:=Vector2.from_angle(0.36+i*TAU/10.0)
			var length:=12.0+12.0*(i%2)
			_kite(center+v*(radius+length*0.67),v,length,2.4,Color(LIGHT if i%2 else RED,shock))
	if u>0.0:
		var speed:=1.0-pow(1.0-u,3.3)
		for j in 32:
			var v:=Vector2.from_angle(2.4*j+0.08)
			var pos:=center+v*(22+(j*23)%87)*speed+Vector2(0,51*u*u-18*u)
			var col:Color=[LIGHT,GOLD,RED,LIGHT][j%4]
			var size:float=(3.4+j%7)*(1.0-0.83*u)
			var axis:=v.rotated(u*(4+j%8))
			_kite(pos,axis,size,size*(0.20+0.30*absf(cos(u*8+j))),Color(col,out))
			if j%3==0:draw_line(pos,pos-v*size*1.8,Color(LIGHT,0.64*out),1.2,true)
		draw_circle(center,18.0*(1.0-smoothstep(0.0,0.35,u)),Color(LIGHT,shock),true,-1,true)
	_caption(out)
