extends Node2D
## 天光只作用于远景原画，近景的落点、角色、回声和界面保持清晰。
## 近景光以实际机关为锚点；浮岛移动和碎散时，连同投影一起变化。

const SKY_SHADER := """
shader_type canvas_item;
render_mode unshaded;
uniform float clock = 0.0;
uniform bool lunar = false;
uniform int chapter = 1;
uniform sampler2D canopy : filter_linear, repeat_enable;
uniform float dawn = 0.0;
float glow(vec2 d) { return exp(-dot(d,d)); }
void fragment(){
	vec2 uv = UV;
	vec2 p = uv * vec2(1214., 548.);
	float t = clock;
	vec3 paint = COLOR.rgb;
	vec3 sun = lunar ? vec3(.52,.83,1.) : vec3(1.,.74,.34);
	vec3 shade = lunar ? vec3(.065,.079,.24) : vec3(.31,.095,.26);
	if (chapter == 3) {
		sun = vec3(.96,.99,.67);
		shade = vec3(.02,.22,.24);
	} else if (chapter == 4) {
		shade = vec3(.26,.06,.11);
	} else if (chapter == 5) {
		sun = vec3(.73,.66,1.);
		shade = vec3(.11,.06,.28);
	}
	// 斜射的薄光穿过两层缓慢错动的林冠，随远景视差移动。
	float slant = lunar ? .52 : .79;
	float u = (p.x - slant * p.y + 270.)/(1280. + .58*p.y);
	float shaft = texture(canopy, vec2(u + .006*sin(.36*t),.5)).r;
	float leaf = texture(canopy, vec2(.24 + u*1.84 - .007*cos(.30*t),.5)).r;
	float beams = shaft * (.64+.54*leaf) * (1. - smoothstep(.08,1.,uv.y));
	vec2 edge = SCREEN_UV*2.-1.;
	float vignette = smoothstep(.22,1.95,dot(edge,edge));
	float depth = .10 + .32*vignette + .06*uv.y;
	paint = mix(paint,shade,depth);
	paint += (.14+.03*sin(.6*t)) * beams * sun;
	if(chapter==2){
		// 月晕、极光丝带和窗边暖光
		float moon = glow((p-vec2(246.,74.))/100.);
		paint += moon*vec3(.10,.16,.21);
		float curtain = smoothstep(.065,.175,COLOR.g-COLOR.r) * (1.-smoothstep(.18,.33,uv.y));
		paint += vec3(.08,.29,.225)*curtain*(.66+.34*sin(uv.x*23.+.67*t));
		paint += vec3(.17,.098,.023)*glow((p-vec2(932.,251.))/vec2(82.,79.));
		// 仅照亮湖面的倒影，岸线与屋顶不受扰动。
		if (p.y>427.) {
			float water = smoothstep(427.,443.,p.y) * (1.-smoothstep(472.,526.,p.y));
			float ripple = sin(p.y*.67 + t*1.48 + sin(p.x*.042-t*.82)*2.7);
			float refl = smoothstep(.52,.94,COLOR.r);
			paint += water*(.012+refl*.24)*(.40+ripple)*vec3(.78,.95,1.);
		}
	} else if (chapter==3) {
		// 穿行山谷的薄雾和逆光。
		float breeze = .5+.5*sin(uv.x*22.-t*.74+sin(uv.y*18.+t*.43));
		paint += glow((uv-vec2(.48,.68))/vec2(.55,.19))*vec3(.045,.082,.075)*breeze;
	} else if (chapter==4) {
		float haze = glow((uv-vec2(.54,.39))/vec2(.33,.42));
		paint += haze*vec3(.13,.082,.018)*(.78+.20*sin(t*.79));
	} else if (chapter==5) {
		// 云内亮度缓慢起伏，不让整屏闪白。
		float storm = pow(max(0.,cos(.94*t+.4)),8.);
		vec2 uv_d = uv-vec2(.71+.05*sin(t*.63),.25);
		paint += storm*glow(uv_d/vec2(.20,.25))*vec3(.15,.155,.26);
	} else {
		float disk = glow((p-vec2(193.,254.))/vec2(187.,127.));
		paint += disk*vec3(.23,.155,.045);
		paint += vec3(.11,.061,.012)*glow((p-vec2(989.,265.))/vec2(126.,96.));
	}
	paint += dawn*vec3(.20,.132,.048)*glow((p-vec2(975.,245.))/365.);
	COLOR.rgb = paint;
}
"""

@onready var game := get_parent()
var sky := ShaderMaterial.new()
var halo := GradientTexture2D.new()
var surfaces: Array[CollisionShape2D] = []
var clock := 0.0
var lunar := false
var dawn := 0.0

func _ready() -> void:
	z_index = -17
	lunar = game.fade_tint.b > game.fade_tint.r
	var shader := Shader.new()
	shader.code = SKY_SHADER
	sky.shader = shader
	sky.set_shader_parameter("lunar", lunar)
	var chapter:=GameInput.SCENES.find(game.scene_file_path)+1
	sky.set_shader_parameter("chapter",chapter)
	if chapter==3:
		game.get_node("Petals").color=Color(0.85,1.0,0.62,0.40)
	if chapter==4:
		game.get_node("Petals").color=Color(1.0,0.56,0.17,0.73)
		game.get_node("Petals").direction=Vector2(0.73,1.0)
	if chapter==5:
		game.get_node("Petals").emitting=false
		game.get_node("Vines").hide()
	var canopy := GradientTexture1D.new()
	canopy.width = 1024
	var g := Gradient.new()
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	g.set_color(0, Color.BLACK)
	g.set_color(1, Color.BLACK)
	# 疏密有别的叶隙，保留大块安静的天空。
	for v in [Vector2(.105,.04),Vector2(.135,.72),Vector2(.15,0),
		Vector2(.224,0),Vector2(.255,.91),Vector2(.267,.09),Vector2(.271,.67),
		Vector2(.278,0),Vector2(.306,.20),Vector2(.36,.02),Vector2(.382,.71),
		Vector2(.392,.28),Vector2(.396,.83),Vector2(.401,.38),Vector2(.443,.95),
		Vector2(.474,0),Vector2(.518,0),Vector2(.55,.54),Vector2(.566,.04),
		Vector2(.58,.82),Vector2(.588,.24),Vector2(.61,.33),Vector2(.65,0),
		Vector2(.72,.09),Vector2(.75,.67),Vector2(.759,.17),Vector2(.763,.73),
		Vector2(.771,.30),Vector2(.815,.63),Vector2(.83,.04),Vector2(.9,0)]:
		g.add_point(v.x, Color(v.y,v.y,v.y))
	canopy.gradient = g
	sky.set_shader_parameter("canopy",canopy)
	game.get_node("Backdrop").material = sky

	var falloff := Gradient.new()
	falloff.colors = PackedColorArray([Color.WHITE,Color(1,1,1,.67),Color(1,1,1,.23),Color(1,1,1,.045),Color(1,1,1,0)])
	falloff.offsets = PackedFloat32Array([0,.16,.40,.68,1])
	halo.gradient = falloff
	halo.width = 256
	halo.height = 256
	halo.fill = GradientTexture2D.FILL_RADIAL
	halo.fill_from = Vector2(.5,.5)
	halo.fill_to = Vector2(1,.5)
	for node in [game.get_node("Terrain"),game.get_node("Islands")]:
		for body in node.get_children():
			surfaces.append(body.get_node("CollisionShape2D"))

func _process(delta: float) -> void:
	clock += delta
	dawn = move_toward(dawn, 1.0 if game.lit else 0.0, delta*.8)
	sky.set_shader_parameter("clock",clock)
	sky.set_shader_parameter("dawn",dawn)
	queue_redraw()

func _pool(center: Vector2,radius: Vector2,c: Color,alpha: float) -> void:
	draw_texture_rect(halo,Rect2(center-radius,radius*2),false,Color(c,alpha))

func _draw() -> void:
	var glow := Color("fff1ae")
	var rim := Color("99e8ff") if lunar else Color("fff3c3")
	var shade := Color("0f113a") if lunar else Color("491437")
	var p: Vector2 = game.player.global_position
	var cx: float = game.camera.position.x
	var pulse := .5+.5*sin(clock*1.75)
	# 浮岛下的阴影、岛沿的亮边，白蛾掠过时的暖色反光。
	for collider in surfaces:
		var half: Vector2 = collider.shape.size*.5
		var at := collider.global_position - Vector2(0,half.y)
		if collider.disabled or absf(at.x-cx)>550+half.x:
			continue
		var body := collider.get_parent()
		var a: float = body.sprite.modulate.a if body is AnimatableBody2D else 1.
		if half.y < 20:
			_pool(at+Vector2(7,19), Vector2(half.x*1.6,32),shade,.39*a)
			_pool(at-Vector2(0,2), Vector2(half.x*1.55,9),rim,.58*a)
		var dx := clampf(p.x-at.x,-half.x,half.x)
		var spot := at+Vector2(dx,0)
		var strength := 1.0-smoothstep(16.,118.,spot.distance_to(p))
		if strength>0.:
			_pool(spot,Vector2(66,16),glow,strength*.64*a)
	_pool(p-Vector2(0,12),Vector2(87,76),glow,.18+.07*pulse)
	for stone in game.checkpoint_root.get_children():
		if stone.is_lit:
			_pool(stone.position-Vector2(0,39),Vector2(70,78),glow,.29+.12*pulse)
			_pool(stone.position,Vector2(82,23),glow,.42+.10*pulse)
	var light: Vector2 = game.lighthouse.glow.global_position
	_pool(light,Vector2(124,144)*(1+dawn),glow,.40+.09*pulse+.45*dawn)
	_pool(light+Vector2(0,77),Vector2(114,27),glow,.31+.41*dawn)
	if game.scene_file_path.ends_with("level5.tscn"):
		# 斜雨仅存在于暮雷峰，避开明亮的跳跃反馈。
		for i in 95:
			var h := fposmod(i*211.7 + clock*(193.0 + i%11*6.0),1170.0)-588.0
			var xx := fposmod(i*877.6-h*0.33,2400.0)
			if absf(xx-cx)>508:continue
			var drop:=Vector2(xx,h)
			draw_line(drop,drop+Vector2(-2.7,8.5),Color(0.83,0.87,1.0,0.18),0.85,true)
	# 零星浮尘，亮度与体量远低于可收集的回声。
	for i in 196:
		var x := fmod(i*953.31,2400.)+sin(clock*.49+i*3.27)*17.
		if absf(x-cx)>500.: continue
		var y := fposmod(98.53*i-clock*(3.+i%7),1020.)-480.0
		var shimmer := pow(.5+.5*cos(clock*(.73+.15*(i%5))+i*1.51),2)
		shimmer *= smoothstep(-480,-415,y)*smoothstep(0,90,540.-y)
		if shimmer<.07: continue
		var q := Vector2(x,y)
		_pool(q,Vector2(11,11),glow,.68*shimmer)
		draw_circle(q,.75+.36*(i%3),Color(Color.WHITE,.93*shimmer),true,-1.,true)
