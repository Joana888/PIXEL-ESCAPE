extends Node2D
## 一条连续的空中航线。距离是飞蛾所在的世界坐标，所有运动只依赖 seek 的两个参数。
const WIDTH := 960.0
const ROOM := 2400.0
const PILOT := 230.0
const PAINTINGS := [
	preload("res://assets/background/level1_bg.png"),
	preload("res://assets/background/level2_bg.png"),
	preload("res://assets/background/level3_bg.png"),
	preload("res://assets/background/level4_bg.png"),
	preload("res://assets/background/level5_bg.png"),
]
const ISLANDS := [
	preload("res://assets/props/island_pink_a.png"),
	preload("res://assets/props/island_blue_b.png"),
	preload("res://assets/props/island_breeze_b.png"),
	preload("res://assets/props/island_amber_a.png"),
	preload("res://assets/props/island_tempest_b.png"),
]
# 原画中五种地表花丛拼成一张小纹理，不必为几簇花加载五张完整碰撞层。
const GARDEN := preload("res://assets/props/sky_gardens.png")
const VINE := preload("res://assets/props/vine.png")
const GLOW := preload("res://assets/props/glow.png")
const PETAL := preload("res://assets/props/petal.png")
const MIST := [Color("ffd8cc"),Color("b5ecff"),Color("f0ffca"),Color("ffd78a"),Color("c5b2ff")]
const INK := [Color("65304a"),Color("1f305e"),Color("155455"),Color("682035"),Color("342456")]
const DUST := [Color("ffe7a9"),Color("acf2ff"),Color("fcffc3"),Color("ffba57"),Color("e5d1ff")]

# 同一时刻最多只有两幅原画在视口内。画面缓慢横移，云雾交界跟随实际世界坐标。
const BLEND := """
shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D left_art : source_color, filter_linear, repeat_disable;
uniform sampler2D right_art : source_color, filter_linear, repeat_disable;
uniform int left_id;
uniform int right_id;
uniform float crossing;
uniform float seconds;
float fog(vec2 v){return exp(-dot(v,v));}

vec3 light_paint(vec3 paint, vec2 uv, int id){
	float t = seconds;
	vec3 shade = vec3(.26,.07,.18);
	vec3 sun = vec3(1.,.73,.43);
	float depth = .12;
	if(id == 0){
		paint += vec3(.12,.071,.022)*fog((uv-vec2(.16,.49))/vec2(.14,.24));
	} else if(id == 1){
		shade = vec3(.055,.052,.22);
		sun = vec3(.49,.86,1.);
		depth = .09;
		float glow = fog((uv-vec2(.206,.125))/vec2(.075,.15));
		paint += vec3(.14,.22,.27)*glow;
		float aurora = smoothstep(.065,.19,paint.g-paint.r)*(1.-smoothstep(.16,.33,uv.y));
		paint += vec3(.05,.24,.18)*aurora*(.55+.36*sin(uv.x*23.+.71*t));
		if(uv.y>.77){
			float pool = smoothstep(.77,.81,uv.y)*(1.-smoothstep(.88,.98,uv.y));
			float ripple = sin(uv.y*290.+1.59*t+sin(uv.x*41.-t*.8)*2.2);
			paint += vec3(.66,.88,1.)*pool*(.021+.12*smoothstep(.46,.85,paint.r))*(ripple+.37);
		}
	} else if(id == 2){
		shade = vec3(.035,.24,.23);
		sun = vec3(.97,1.,.64);
		depth = .15;
		float breeze = sin(uv.x*24.-t*.73+sin(uv.y*19.+t*.43));
		paint += vec3(.048,.08,.065)*fog((uv-vec2(.48,.70))/vec2(.49,.21))*(.58+.42*breeze);
	} else if(id == 3){
		shade = vec3(.26,.045,.12);
		paint += vec3(.125,.078,.022)*fog((uv-vec2(.5,.53))/vec2(.35,.42));
	} else {
		shade = vec3(.085,.05,.23);
		sun = vec3(.59,.47,1.);
		depth = .09;
		float cloud = fog((uv-vec2(.61+.15*sin(.51*t),.245))/vec2(.21,.19));
		paint += vec3(.109,.117,.22)*cloud*pow(.5+.5*cos(1.15*t),5.);
	}
	// 缓慢流动的斜光。月光、风谷和暴雨采用各自的光色。
	float slant = uv.x-.32*uv.y;
	float shafts = max(0.,sin(slant*38.+.28*t)+.44*sin(slant*83.-.21*t));
	paint = mix(paint,shade,depth);
	paint += sun*.042*shafts*max(0.,.82-uv.y);
	return paint;
}

void fragment(){
	vec2 p = UV*vec2(960.,540.);
	float t = seconds;
	float dx = p.x-crossing;
	float v = p.y-270.;
	// 中线穿过飞蛾所在的世界分界。上下起伏的水彩云边会比中线略早或略晚显露新远景。
	float edge = dx + .21*v + 33.*sin(v*.016) + 11.*sin(v*.044) + 6.*sin(v*.093);
	edge += 11.*sin(p.y*.021-.68*t)*sin(v*.01);
	float k = smoothstep(-208.,208.,edge);
	vec2 uv = vec2((p.x*.913+dx*.087+42.)/1212.,(p.y+5.+2.7*sin(.37*t))/550.);
	vec3 paint = vec3(0.);
	if(k<1.){
		vec2 prev = uv+vec2(208.8/1212.,0.);
		paint = light_paint(texture(left_art,prev).rgb,prev,left_id)*(1.-k);
	}
	if(k>0.){
		paint += light_paint(texture(right_art,uv).rgb,uv,right_id)*k;
	}
	float cloud = (1.-smoothstep(.0,203.,abs(edge)))*(.11+.066*sin(p.y*.038+dx*.009+.31*t));
	paint = mix(paint,vec3(.99,.88,.86),cloud);
	vec2 corners = UV*2.-1.;
	float shade = .195*smoothstep(.26,1.91,dot(corners,corners));
	shade += .09*(1.-smoothstep(0.,.2,UV.y))+.13*smoothstep(.84,1.,UV.y);
	COLOR = vec4(mix(paint,vec3(.064,.041,.15),shade),1.);
}
"""

var _paper := ShaderMaterial.new()
var _turn := -1
var _distance := 0.0
var _clock := 0.0
var _edge := 0.0
var _a := 0
var _b := 1
var _fore := Node2D.new()

func _ready() -> void:
	z_index = -80
	var shader := Shader.new()
	shader.code = BLEND
	_paper.shader = shader
	var sky := ColorRect.new()
	sky.size = Vector2(WIDTH, 540)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky.material = _paper
	add_child(sky)
	add_child(_fore)
	_fore.draw.connect(_paint_air)
	_turn = -1
	seek(_distance, _clock)

func seek(distance: float, seconds: float) -> void:
	_distance = distance
	_clock = seconds
	# 以视口中心选择最近的交界。切换纹理对时交界已完全离开视口。
	# 仅起跑时不显示上一圈尾声，之后第五章与第一章和其他相邻章一样衔接。
	var turn := maxi(1, floori((distance + WIDTH*.5 - PILOT) / ROOM + .5))
	_edge = PILOT + turn*ROOM - distance
	if not is_inside_tree(): return
	if turn != _turn:
		_turn = turn
		_a = (turn - 1) % 5
		_b = turn % 5
		_paper.set_shader_parameter("left_art", PAINTINGS[_a])
		_paper.set_shader_parameter("right_art", PAINTINGS[_b])
		_paper.set_shader_parameter("left_id", _a)
		_paper.set_shader_parameter("right_id", _b)
	_paper.set_shader_parameter("crossing", _edge)
	_paper.set_shader_parameter("seconds", seconds)
	_fore.queue_redraw()

func _pool(at: Vector2, radii: Vector2, light: Color, strength: float) -> void:
	_fore.draw_texture_rect(GLOW, Rect2(at-radii,radii*2),false,Color(light,strength))

func _paint_air() -> void:
	# 远处起伏的云底、下方掠过的岩岛、头顶垂下的枝蔓和近处花叶分速移动。
	_clouds()
	_islets()
	_weather()
	_gardens()

func _clouds() -> void:
	var phase := fposmod(_distance*.31, 3720.)
	for i in 10:
		var x := fposmod(i*155.+106.-fposmod(phase, 155.),1550.)-255.
		if x>1200.: continue
		var a := smoothstep(_edge-205.,_edge+205.,x)
		var tone: Color = MIST[_a].lerp(MIST[_b],a)
		var y := 478. + 17.*sin((x+phase)*TAU/620.) + 5.*cos(.41*_clock+x*.015)
		_pool(Vector2(x,y),Vector2(218,46),tone,.21)
		_pool(Vector2(x+25,y-11),Vector2(142,8),tone,.11)

func _islets() -> void:
	var d := _distance*.57
	var span := ROOM*.57/4.0
	var first := floori((d-PILOT-100.)/span)
	for i in range(first,first+5):
		var id := posmod(i,20)
		var room := 0 if i<0 else floori(id/4.0)
		var x := PILOT + (i+.37)*span-d + 43.*sin(id*4.1)
		var y := 522. + 2.*sin(id*2.6+_clock*.74)
		var w := 65.+float(id*19%41)
		var h := w*.48
		_pool(Vector2(x,y+3),Vector2(w,16),MIST[room],.37)
		_fore.draw_texture_rect(ISLANDS[room],Rect2(x-w*.5,y-h*.10,w,h),false,Color(1,1,1,.84))
		var stem := Vector2(x-10.+4.*sin(id*2.1), y-10)
		_fore.draw_texture_rect_region(GARDEN,Rect2(stem,Vector2(21,12)),Rect2(12,room*90+22,106,64),Color(1,1,1,.87))
		_pool(stem+Vector2(6,6),Vector2(11,11),DUST[room],.42)

func _gardens() -> void:
	var d := _distance*.92
	var span := ROOM*.92/6.
	var first := floori((d-PILOT-164.)/span)
	for i in range(first,first+5):
		var id := posmod(i,30)
		var room := 0 if i<0 else floori(id/6.0)
		var x := PILOT + (i+.74)*span-d + 46.*cos(id*3.71)
		var src := Rect2(2,room*90+2,224,85)
		var y := 549.+sin(.79*_clock+id)*1.8
		var col: Color = INK[room]
		# 贴着最下缘的两笔岩脊让前景花簇有落脚处，不在飞行高度画任何平台。
		var rim := PackedVector2Array([Vector2(x-132,y),Vector2(x-71,y-9),Vector2(x-19,y-14),
			Vector2(x+27,y-11),Vector2(x+106,y-6),Vector2(x+151,y),Vector2(x+151,y+26),Vector2(x-132,y+26)])
		_fore.draw_colored_polygon(rim,Color(col,.83))
		for j in 3:
			var k := sin(3.32*id+j*2.1)
			var w := 75.+19.*k
			var h := 31.+5.5*k
			var base := Vector2(x+(63.+7.*k)*(j-1),y+5*absi(j-1))
			_fore.draw_set_transform(base,.105*(j-1),Vector2(-1 if (j+id)%2 else 1,1))
			_fore.draw_texture_rect_region(GARDEN,Rect2(-.5*w,-h,w,h),src,Color(.80,.78,.93,.95))
		_fore.draw_set_transform(Vector2.ZERO)
		if id%3==1 or room==4: continue
		# 只在树冠边缘垂下花枝，和原画里的花、铃兰与树叶交叠。
		var angle := .09*sin(1.15*_clock+id)
		_fore.draw_set_transform(Vector2(x-54,-16),angle)
		_fore.draw_texture_rect(VINE,Rect2(-11,0,22,40),false,Color(1,1,1,.46))
		_fore.draw_texture_rect(VINE,Rect2(8,0,17,30),false,Color(1,1,1,.39))
		_fore.draw_set_transform(Vector2(x-54,-10),PI-angle*.5)
		_fore.draw_texture_rect_region(GARDEN,Rect2(-38,-24,76,24),src,Color(1,1,1,.67))
		_fore.draw_set_transform(Vector2.ZERO)

func _weather() -> void:
	# 在视口内按交界位置混合两地气候。落英、微尘和雨丝均不参与碰撞。
	var drift := fposmod(_distance*.36,1080.)
	for i in 52:
		var k := float(i)
		var x := fposmod(k*653.24-drift+12.*sin(.59*_clock+k),1080.)-60.
		var y := fposmod(k*137.29-_clock*(4.+i%7),600.)-30.
		var weight := smoothstep(_edge-155.,_edge+155.,x)
		var tone: Color = DUST[_a].lerp(DUST[_b],weight)
		var blink := .5+.5*sin(_clock*(.77+.16*(i%5))+k*3.15)
		var spot := Vector2(x,y)
		if blink>.35: _pool(spot,Vector2(10,10),tone,blink*.63)
		_fore.draw_circle(spot,.55+blink*.83,Color(tone,.33+.48*blink),true,-1.,true)
	if _a==4 or _b==4:
		for i in 54:
			var y := fposmod(i*113.5+_clock*(196.+i%13*7.),574.)-18.
			var x := fposmod(i*795.6-drift-y*.38,1080.)-60.
			var k := smoothstep(_edge-150.,_edge+150.,x)
			var power := k if _b==4 else 1.-k
			if power>.04: _fore.draw_line(Vector2(x,y),Vector2(x-3.1,y+8.5),Color(.87,.9,1.,power*.23),.82,true)
	for i in 16:
		var y := fposmod(i*237.5+_clock*(14.+i%4*4.),590.)-25.
		var x := fposmod(i*339.92-fposmod(_distance*.54,1080.)-y*.48+21.*sin(_clock*.86+i),1080.)-60.
		var k := smoothstep(_edge-193.,_edge+193.,x)
		var a := 1. if _a in [0,2,3] else 0.
		var b := 1. if _b in [0,2,3] else 0.
		var opacity := lerpf(a,b,k)
		if opacity<.02: continue
		var tone: Color = MIST[_a].lerp(MIST[_b],k)
		var half := 3.3+1.5*sin(_clock+i)
		_fore.draw_set_transform(Vector2(x,y),.7*sin(_clock+i)-.4)
		_fore.draw_texture_rect(PETAL,Rect2(-half,-2,half*2,4),false,Color(tone,.69*opacity))
	_fore.draw_set_transform(Vector2.ZERO)
