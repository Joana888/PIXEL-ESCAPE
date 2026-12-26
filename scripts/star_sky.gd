extends Node2D
## 踏星逐灯 / 月镜湖、星河、绯色云海。爬升和局内时钟是唯一的动画来源。
const ART := [
	preload("res://assets/background/level2_bg.png"),
	preload("res://assets/background/level5_bg.png"),
	preload("res://assets/background/prologue_3.png"),
]
const TOWER := preload("res://assets/props/paper_lighthouses.svg")
const GLOW := preload("res://assets/props/glow.png")
const SPAN := 3200.0
const NIGHT := """
shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D first : source_color, filter_linear, repeat_disable;
uniform sampler2D second : source_color, filter_linear, repeat_disable;
uniform int layer;
uniform float phase;
uniform float seconds;
uniform sampler2D tower : source_color, filter_linear, repeat_disable;
uniform vec2 lamp;
uniform float flare;
uniform float reveal;
uniform vec2 sweep;
uniform vec3 zenith : source_color;
uniform vec3 horizon : source_color;
uniform vec3 silk : source_color;
float mist(vec2 p){ return exp(-dot(p,p)); }

vec3 paper(vec3 sky, vec2 uv, sampler2D art, float height, int id){
	vec2 st = uv;
	st.y -= height;
	// Cut away the borders and the small moon on the original landscape.
	st.x = .278 + .715 * uv.x;
	if(id == 1){st.x = .01 + uv.x * .98;}
	if(id == 2){st.x = .299 + uv.x * .698;}
	vec3 p = texture(art, clamp(st,vec2(.0),vec2(1.))).rgb;
	if(id == 0){
		float ripple = sin(st.y*450. + seconds*1.7 + 2.*sin(st.x*39. + seconds*.51));
		p += vec3(.044,.076,.091) * smoothstep(.77,.83,st.y)*ripple*smoothstep(.45,.85,p.g);
	}
	float fade = smoothstep(.04,.33,st.y)*(1.-smoothstep(id == 0 ? .84 : .76,1.,st.y));
	float edge = smoothstep(.15,.54,abs(uv.x-.5));
	float weight = .48 + edge*.25;
	if(id == 2){weight -= .14;}
	return mix(sky,p*vec3(.91,.92,1.) + zenith*.15,fade*weight);
}

void fragment(){
	vec2 p = UV;
	float t = seconds;
	vec3 c = mix(zenith,horizon,p.y);
	c = paper(c,p,first,phase*.96,layer);
	c = paper(c,p,second,(phase-1.)*.96,(layer+1)%3);
	// The lower fold has a sharp cut. A thinner, brighter edge catches the light.
	float x = p.x;
	float wave = .103*sin(x*6.+t*.135) + .035*sin(13.*x-t*.16);
	float h = p.y - wave - .203 -.045*sin(t*.155);
	float band = smoothstep(-.155,.0,h)*(1.-smoothstep(-.002,.002,h));
	float striae = .5+.25*cos(x*77.+t*.46)+.25*sin(x*123.-t*.61);
	c += silk * (.043 + .094*striae) * band;
	c += silk * .031 * (1.-smoothstep(.0,.002,abs(h)));
	c += silk * .065 * mist(vec2((p.x-.71)*2.6,(h+.09)*6.));
	c *= 1.-.23*mist((p-vec2(.5,.48))*vec2(2.95,1.67));

	vec2 m = p*vec2(960.,540.)-lamp;
	float r = length(m);
	vec3 gold = vec3(1.,.78,.435);
	c = mix(c,zenith+.025,.57*mist(m/94.));
	// The paper tower emerges from the haze, its lower windows hidden in the cloud bank.
	vec2 local = vec2(m.x/(.99+.0025*max(0.,m.y-22.)),m.y*.87)+vec2(42.,31.);
	if(local.x>0. && local.x<84. && local.y>0. && local.y<431.){
		vec4 g = texture(tower,vec2((local.x+84.)/420.,local.y/432.));
		float base = 1.-smoothstep(54.,190.+104.*reveal,m.y);
		vec3 tone = mix(g.rgb,zenith*1.6,.23);
		c = mix(c,tone,g.a*base*(.58+.36*reveal));
	}
	// Gilded conical cap. The same soft wash and grain run through both roof and stone.
	if(abs(m.x)<35. && m.y > -71. && m.y < -35.){
		float rise = clamp((-m.y-35.)/35.,0.,1.);
		float edge = 34.*(1.-rise)*(1.-.63*rise);
		float rib = m.x/max(.001,edge);
		float light = .26+.22*step(-.55,rib)+.15*step(.0,rib)-.32*step(.55,rib);
		vec3 cap = mix(zenith,vec3(.46,.47,.68),light);
		c = mix(c,cap,(1.-smoothstep(-1.,.0,abs(m.x)-edge))*.93);
		float seam = min(abs(abs(m.x)-edge),abs(abs(m.x)-edge*.55));
		c += gold*.39*(1.-smoothstep(.0,.94,seam));
	}
	// Sweep rotates above and below the exact screen centre on a six second cycle.
	float radius = 9. + max(m.x,.0)*.185;
	float d = abs(m.y-m.x*sweep.x)/radius;
	float rays = .21*(1.-smoothstep(.53,1.,d)) + .35*(1.-smoothstep(.0,1.3,d));
	rays += .28*(1.-smoothstep(.0,.36,d)) + .14*(1.-smoothstep(.0,.034,abs(d-.79)));
	float strength = smoothstep(2.,17.,m.x)*(1.-smoothstep(.0,1040.,m.x));
	c += gold*rays*strength*sweep.y*(.34+flare*.17);
	c += gold*(.14+.28*flare)*mist(m/87.);
	c += gold*(.34+.19*sweep.y+flare*.3)*mist(m/25.);
	c += gold*(.47+.2*flare)*mist(m/vec2(53.,4.));
	c += gold*.3*flare*mist(m/vec2(8.,94.));
	float ring = 33. + (1.-flare)*93.;
	c += gold*.53*flare*(1.-smoothstep(.0,2.3,abs(r-ring)));
	c += gold*.19*(1.-smoothstep(.0,1.05,abs(r-56.)));
	// Fine paper tooth, fixed in screen space so the sky stays still when paused.
	float grain = fract(52.982 * fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
	c += (grain-.5)*.032;
	COLOR = vec4(c,1.);
}
"""
const HIGH := [Color("111533"), Color("231437"), Color("46203f")]
const LOW := [Color("33628b"), Color("635097"), Color("b45f70")]
const VEIL := [Color("4be6d6"), Color("da95fa"), Color("ffd18c")]
var _paper := ShaderMaterial.new()
var _air := Node2D.new()
var _climb := -1.0
var _clock := -1.0
var _index := -1
var _lamp := Vector2.ZERO
var _flare := 0.0
var _stars: Array[Vector4] = []
var _folds: Array[PackedVector2Array] = []
var _mist := Color.WHITE

func _ready() -> void:
	var ink := Shader.new()
	ink.code = NIGHT
	_paper.shader = ink
	_paper.set_shader_parameter("tower",TOWER)
	var backing := ColorRect.new()
	backing.size = Vector2(960,540)
	backing.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backing.material = _paper
	add_child(backing)
	add_child(_air)
	_air.draw.connect(_paint)
	var rng := RandomNumberGenerator.new()
	rng.seed = 55328
	for i in 168:
		_stars.append(Vector4(rng.randf_range(0,960),rng.randf_range(0,600),rng.randf(),rng.randf()*TAU))
	# Each strip is the cut edge of a rolled paper cloud, mirrored on alternate sides.
	for k in 6:
		var pts := PackedVector2Array()
		var length := rng.randf_range(119,237)
		var scale := rng.randf_range(.71,1.27)
		for n in 70:
			var u := n/69.0
			var ridge := 0.0
			for m in 4:
				var x := (m*.235+.016*sin(k+2.0*m))
				var radius := .26-.027*m
				var d := (u-x)/radius
				ridge = maxf(ridge, sqrt(maxf(0,1.-d*d))*(55.-m*12.))
			pts.append(Vector2(u*length,(u*15.-ridge)*scale))
		for n in range(68,-1,-1):
			var u := n/69.0
			pts.append(Vector2(u*length,(15.+sin(u*PI)*3.5)*scale))
		_folds.append(pts)
	update_sky(0,0)

## 6 秒一轮。第 2 秒光束通过画心。集星触发时，调用方在 1.4 秒内将 flare 从 1 降至 0。
func update_sky(climb:float,clock:float,flare:float=0.0) -> void:
	if _climb==climb and _clock==clock and _flare==flare:
		return
	_climb = climb
	_clock = clock
	_flare = flare
	var height := fposmod(climb/SPAN,3.0)
	var i := int(height)
	var j := (i+1)%3
	var f := height-i
	if i != _index:
		_index = i
		_paper.set_shader_parameter("first",ART[i])
		_paper.set_shader_parameter("second",ART[j])
		_paper.set_shader_parameter("layer",i)
	var w := smoothstep(.03,.93,f)
	_mist = LOW[i].lerp(LOW[j],w).lerp(Color("ffe7e3"),.51)
	_paper.set_shader_parameter("zenith",HIGH[i].lerp(HIGH[j],w))
	_paper.set_shader_parameter("horizon",LOW[i].lerp(LOW[j],w))
	_paper.set_shader_parameter("silk",VEIL[i].lerp(VEIL[j],w))
	_lamp = Vector2(111+12*sin(height*TAU/3),166+31*sin(height*TAU/3-.85))
	var sweep_time := fposmod(clock,6.)
	var strength := smoothstep(0.,.64,sweep_time)*(1.-smoothstep(4.,5.35,sweep_time))
	var slope := (270.-_lamp.y+(minf(sweep_time,4.)-2.)*137.)/(480.-_lamp.x)
	_paper.set_shader_parameter("sweep",Vector2(slope,strength))
	_paper.set_shader_parameter("lamp",_lamp)
	_paper.set_shader_parameter("flare",flare)
	_paper.set_shader_parameter("reveal",.23+.77*smoothstep(0.,1480.,climb))
	_paper.set_shader_parameter("phase",f)
	_paper.set_shader_parameter("seconds",clock)
	_air.queue_redraw()

func lamp_position() -> Vector2:
	return _lamp

func _spark(p: Vector2, r: float, col: Color) -> void:
	var x := Vector2(r*.67,0)
	var y := Vector2(0,r)
	_air.draw_colored_polygon(PackedVector2Array([
		p-x,p-(x+y)*.21,p-y,p+(x-y)*.21,p+x,p+(x+y)*.21,p+y,p+(y-x)*.21
	]),col)

func _paint() -> void:
	for s in _stars:
		var p := Vector2(s.x+3*sin(_clock*.26+s.w),fposmod(s.y+_climb*(.031+s.z*.118),600.)-30)
		var pulse := .5+.5*sin(_clock*(.84+s.z)+s.w)
		var col := Color("ffdc9c") if s.z>.8 else Color("c4e8ff")
		col.a = (.24+.53*pulse)*(1.-.87*smoothstep(190.,545.,p.y))
		if s.z>.906:
			_air.draw_texture_rect(GLOW,Rect2(p-Vector2(14,14),Vector2(28,28)),false,Color(col,col.a*.34))
			_spark(p,2.7+pulse*2.4,col)
		else:
			_air.draw_circle(p,.36+s.z*.82,col,true,-1,true)
	var gilt := Color("ffdda6")
	# Brass finial and a fine ring marked in quarters.
	for i in 4:
		var angle := _clock*.043+float(i)*PI*.5-.58
		var q := _lamp + Vector2.from_angle(angle)*56
		_spark(q,4.1 if i%2==0 else 2.6,Color(gilt,.8))
	_air.draw_line(_lamp+Vector2(0,-67),_lamp+Vector2(0,-84),Color(gilt,.86),1.,true)
	_air.draw_circle(_lamp+Vector2(0,-68),2.1,Color(gilt,.82),true,-1,true)
	_spark(_lamp+Vector2(0,-84),5.7,gilt)
	_spark(_lamp,9.+_flare*7.,Color("fff8de"))
	# The tower floor is obscured by wisps crossing at different depths.
	for k in 2:
		var x0 := -26.+sin(_clock*.17+k*3.)*16.
		var y0 := _lamp.y+144.+k*32.+50.*smoothstep(0.,1480.,_climb)
		_air.draw_set_transform(Vector2(x0,y0),0,Vector2(1.68-k*.29,.78+k*.4))
		_air.draw_colored_polygon(_folds[1+k],Color(_mist,.19-k*.061))
		_air.draw_polyline(_folds[1+k].slice(0,70),Color(_mist,.23-k*.09),.88,true)
	_air.draw_set_transform(Vector2.ZERO)
	# The moving foreground and the distant stars have separate parallax rates.
	for k in _folds.size():
		var side := 1.0 if k%2==0 else -1.0
		var x := (0. if side>0 else 960.) - side*(26.+18.*sin(k*3.+_clock*.19))
		var y := fposmod(_climb*.27+k*181.+337.,1086.)-180.
		if y < -30. or y > 620.:
			continue
		_air.draw_set_transform(Vector2(x,y),0,Vector2(side,1.))
		_air.draw_colored_polygon(_folds[k],Color(_mist,.16))
		_air.draw_polyline(_folds[k].slice(0,70),Color(_mist,.28),1.,true)
		_air.draw_set_transform(Vector2(x-side*39,y+14),0,Vector2(side*.81,.76))
		_air.draw_colored_polygon(_folds[k],Color(_mist,.12))
		_air.draw_set_transform(Vector2.ZERO)
	# One distant shooting star at a time, never bright enough to read as a pickup.
	var pass_id := int(_clock/6.7)
	var elapsed := fposmod(_clock,6.7)
	if elapsed < 1.64:
		var p := Vector2(934-186*sin(pass_id*2.41),34+36*cos(pass_id*11.61))
		var tail := Vector2(139,-52)
		p -= tail * elapsed*1.55
		var alpha := .51*sin(elapsed*PI/1.64)
		for i in 12:
			_air.draw_line(p+tail*i/12.,p+tail*(i+1)/12.,Color(gilt,alpha*(1.-i/12.)),1.,true)
		_spark(p,4.1,Color(gilt,alpha*1.3))
