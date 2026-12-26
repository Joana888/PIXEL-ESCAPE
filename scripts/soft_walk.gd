extends Node2D
# The four feet share the actual printed paper of the approved resting pose.
const SHEET = preload("res://assets/characters/soft.png")
const PIVOTS = [Vector2(447,799),Vector2(565,821),Vector2(913,830),Vector2(1031,830)]
# Curl the paper toes forwards. The lowest edge is exactly 140 units below the joint.
const LEG = [
	Vector2(-31,0),Vector2(32,0),Vector2(32,44),Vector2(29,63),
	Vector2(23,81),Vector2(14,99),Vector2(2,115),Vector2(-13,128),
	Vector2(-28,136),Vector2(-42,140),Vector2(-54,140),Vector2(-62,137),
	Vector2(-66,131),Vector2(-65,123),Vector2(-60,115),Vector2(-48,100),
	Vector2(-39,84),Vector2(-33,66),Vector2(-30,46)]
const PAPER = [Vector2(535,516),Vector2(567,542),Vector2(940,727),Vector2(963,727)]
var feet:Array[Polygon2D]=[]
var body:=Sprite2D.new()
var base:=Vector2(780,950)
func _ready():
	for i in 4:
		var foot:=Polygon2D.new()
		var uv:=PackedVector2Array()
		var shades:=PackedColorArray()
		for v:Vector2 in LEG:
			uv.append(PAPER[i]+v*(0.8 if i<2 else 0.45))
			var shadow:=Color("b77d85") if i<2 else Color("9c6472")
			var tint:=Color.WHITE if i%2==0 else Color("e7cfd0")
			shades.append(shadow.lerp(tint,smoothstep(13,102,v.y)))
		foot.uv=uv
		foot.vertex_colors=shades
		foot.polygon=PackedVector2Array(LEG)
		foot.texture=SHEET
		foot.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		foot.antialiased=true
		add_child(foot)
		feet.append(foot)
	body.texture=SHEET
	body.centered=false
	body.position=-base
	body.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var mat:=ShaderMaterial.new()
	mat.shader=Shader.new()
	mat.shader.code="""shader_type canvas_item;
	void fragment() {
		vec2 p=UV*vec2(1536.0,1024.0);
		float y=960.0;
		if(p.x>418.0 && p.x<606.0) y=830.0+0.44*(p.x-440.)-0.0010*(p.x-440.)*(p.x-440.);
		if(p.x>863.0 && p.x<1050.0) y=875.0-7.0*sin(3.14159*(p.x-863.0)/187.0);
		COLOR.a*=1.-smoothstep(y-2.0,y+1.0,p.y);
	}"""
	body.material=mat
	add_child(body)

func pose(phase:float, speed:float, face:float, land:float, clock:float):
	var bounce:=absf(sin(phase))*speed
	var height:=0.056*(1.0-0.10*land+0.009*sin(clock*4.2))
	scale=Vector2(-face*0.056*(1.0+land*0.045),height)
	position=Vector2(-face*1.0,14.7-0.65*bounce)
	for i in 4:
		var foot:=feet[i]
		var t:=phase+PI*float(i==1 or i==2)+0.30*float(i>=2)
		var swing:=cos(t)*speed
		var lift:=maxf(0,sin(t))*speed
		var anchor:Vector2=PIVOTS[i]-base
		# Shear the stride so a planted sole stays level as the body bobs.
		var stride:=25.5*swing+10.0*speed
		var reach:=-anchor.y+0.65*bounce/height-50.0*lift
		foot.transform=Transform2D(Vector2(1.0 if i<2 else 0.94,0),Vector2(stride,reach)/140.0,anchor)
