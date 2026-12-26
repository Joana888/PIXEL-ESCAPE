extends Node2D
# 肩、腕、指尖分段拍动。外侧指骨滞后，俯冲时向肩部折叠。
var beat := 0.0
var tuck := 0.0
var pulse := -1.0
var aim := Vector2.ZERO
var facing := 1.0
var bob := 0.0

func _ready() -> void:
	var grain := Shader.new()
	grain.code = """shader_type canvas_item;
	varying vec2 paper;
	void vertex(){paper=VERTEX;}
	void fragment(){
	float n=fract(sin(dot(floor(paper*2.0),vec2(12.9898,78.233)))*43758.5453);
	COLOR.rgb += (n-.5)*.075;
	}"""
	var mat := ShaderMaterial.new()
	mat.shader = grain
	material = mat

	$"../Near".material = mat
	$"../Near".draw.connect(draw_near)

var contact_far:=PackedVector2Array()
var contact_near:=PackedVector2Array()
static func collision_fan(border:PackedVector2Array,hub:Vector2)->PackedVector2Array:
	var fan:=PackedVector2Array([hub])
	fan.append_array(border)
	return fan

func _capture(far:bool,border:PackedVector2Array,hub:Vector2)->void:
	if far:contact_far=collision_fan(border,hub)
	else:contact_near=collision_fan(border,hub)

var flare := 0.0
static func next_beat(phase:float,dt:float,locking:bool)->float:
	return phase + dt * (17.0 if locking else 12.5) * (1.0 + 0.22*cos(phase))

static func rise(phase:float,fold:float,spread:float)->float:
	return -3.8*sin(phase-0.84)*(1.0-maxf(fold,spread))

func animate(dt: float, locking: bool, fold: float, spread: float) -> void:
	set_pose(next_beat(beat,dt,locking),fold,spread)

func set_pose(phase:float,fold:float,spread:float)->void:
	beat = phase
	tuck = fold
	flare = spread
	# 碰撞帧也在无渲染时生成，与画面共用下面的骨骼和翼膜轮廓。
	wing(null,true)
	wing(null,false)
	bob = rise(beat,tuck,flare)
	queue_redraw()
	$"../Near".queue_redraw()

func _draw() -> void:
	wing(self,true)

func draw_near() -> void:
	wing($"../Near",false)

# 同一肩点、腰点。肘部先下压，腕部和三个翼指依次跟进，回程屈腕。
static func shape_at(beat:float,tuck:float,flare:float,far:bool)->Dictionary:
	var t := beat + (0.14 if far else 0.0)
	var flex := maxf(0,-cos(t-0.4))
	var root := Vector2(-9,0)
	var hip := Vector2(21,1)
	var span := 0.84 if far else 1.0
	var offset := -24.0 if far else 0.0
	var wrist := Vector2(offset+4+11*flex+6*sin(t), -12+40*sin(t-0.21))
	var tip := Vector2(offset+span*(86-18*flex-9*absf(sin(t))),-14+81*sin(t-0.89))
	var outer := Vector2(offset*0.6+span*(67-12*flex),-4+52*sin(t-0.66))
	var inner := Vector2(offset*0.27+span*(44-7*flex),-1+28*sin(t-0.43))
	wrist = wrist.lerp(Vector2(offset,-45),flare).lerp(Vector2(19,-13),tuck)
	tip = tip.lerp(Vector2(offset+77,-93),flare).lerp(Vector2(75,-15),tuck)
	outer = outer.lerp(Vector2(offset*0.6+62,-52),flare).lerp(Vector2(58,-2),tuck)
	inner = inner.lerp(Vector2(39,-26),flare).lerp(Vector2(41,2),tuck)
	var sign_y := clampf(-wrist.y/16.0,-1,1)
	var knuckle := (wrist+root)*0.5+Vector2(-5, -3*sign_y)
	var bow := (wrist+tip)*0.5+Vector2(-6,-13*sign_y)
	var ribs := [tip,outer,inner,hip]
	var border := PackedVector2Array()
	for j in 2:
		var a := root if j==0 else wrist
		var b := knuckle if j==0 else bow
		var c := wrist if j==0 else tip
		for i in 17:
			var u := i/16.0
			border.append(a.lerp(b,u).lerp(b.lerp(c,u),u))
	for j in 3:
		var a:Vector2 = ribs[j]
		var c:Vector2 = ribs[j+1]
		var b := a.lerp(c,0.5).lerp(wrist,0.33)+Vector2(0,-4*sign_y)
		for i in range(1,13):
			var u := i/12.0
			border.append(a.lerp(b,u).lerp(b.lerp(c,u),u))
	# 分片绘制，翼膜翻面时无需切换到凸包。
	var hub := wrist.lerp(inner,0.26)
	return {"border":border,"hub":hub,"wrist":wrist,"inner":inner,"outer":outer}

func wing(canvas:Node2D,far:bool) -> void:
	var shape:=shape_at(beat,tuck,flare,far)
	var border:PackedVector2Array=shape.border
	var hub:Vector2=shape.hub
	if canvas==null:
		_capture(far,border,hub)
		return
	var wrist:Vector2=shape.wrist
	var inner:Vector2=shape.inner
	var outer:Vector2=shape.outer
	var ink := Color("594659") if far else Color("3d303f")
	var rim := Color("ba8c8266")
	for i in border.size():
		var a := border[i]
		var b := border[(i+1)%border.size()]
		if absf((a-hub).cross(b-hub))>0.001:
			canvas.draw_colored_polygon(PackedVector2Array([hub,a,b]),ink)
	canvas.draw_polyline(border.slice(0,34),ink,2.0,true)
	canvas.draw_polyline(border.slice(6,34),rim,0.85,true)
	for finger in [inner,outer]:
		canvas.draw_line(wrist,finger,Color("a0768659"),0.98,true)
