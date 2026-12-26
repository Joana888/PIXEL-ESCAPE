extends Control
## 标题和序章共用 960 x 540 画幅。所有文字由字体实时绘制，背景不含角色和界面。
const SERIF := preload("res://assets/fonts/serif.ttf")
const GLOW := preload("res://assets/props/glow.png")
const WALK := preload("res://scripts/soft_walk.gd")
const INK := Color("#57233c")
const LIGHT := Color("#fff0cf")
const GOLD := Color("#f4c989")
const NIGHT := Color("#17152e")
@onready var bg:TextureRect = $Background
var time := 0.0
var clock := 0.0
var busy := false
var glow := Node2D.new()
var front := Node2D.new()
var ui := Node2D.new()
var fade := ColorRect.new()
var perch := Node2D.new()
var walk = WALK.new()
var moth := Sprite2D.new()
var frames:Array[Texture2D] = []
var note := AudioStreamPlayer.new()
var dim := GradientTexture2D.new()

func _ready() -> void:
	add_child(glow)
	add_child(perch)
	perch.add_child(walk)
	perch.hide()
	for i in 12:
		frames.append(load("res://assets/characters/moth_%02d.png"%i))
	add_child(moth)
	moth.flip_h=true
	GameInput.dress(walk.body,true)
	GameInput.dress(moth)
	moth.hide()
	add_child(front)
	add_child(ui)
	glow.draw.connect(behind)
	front.draw.connect(foreground)
	ui.draw.connect(letters)
	fade.color=NIGHT
	fade.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(fade)
	fade.size=Vector2(960,540)
	fade.modulate.a=0
	note.stream=preload("res://assets/audio/chime.wav")
	note.volume_db=-10.0
	add_child(note)
	dim.width=8
	dim.height=256
	dim.fill_to=Vector2(0,1)
	dim.gradient=Gradient.new()
	dim.gradient.colors=PackedColorArray([Color(NIGHT,0.0),Color(NIGHT,0.69)])
	setup()
	move_art()
	
func _process(dt:float) -> void:
	time+=dt
	clock+=dt
	move_art()
	glow.queue_redraw()
	front.queue_redraw()
	ui.queue_redraw()

func setup() -> void: pass
func behind() -> void: pass
func foreground() -> void: pass
func letters() -> void: pass
func move_art() -> void: pass

func settle(x:float,y:float,magnify:float) -> void:
	perch.show()
	perch.scale=Vector2.ONE*magnify
	perch.position=Vector2(x,y-14.7*magnify)
	walk.pose(0.0,0.0,1.0,0.0,clock*0.72)

func fly(pos:Vector2,fac:float,angle:float,rate:float) -> void:
	moth.show()
	moth.texture=frames[int(time*rate)%12]
	moth.scale=Vector2.ONE*fac
	moth.position=pos
	moth.rotation=angle

func text_at(s:String,x:float,y:float,px:int,col:Color,center:=true) -> void:
	var w:=SERIF.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
	var base:float = y+(SERIF.get_ascent(px)-SERIF.get_descent(px))*0.5
	ui.draw_string(SERIF,Vector2(roundf(x-w*0.5) if center else roundf(x),roundf(base)),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,col)

func star(canvas:Node2D,p:Vector2,r:float,col:Color) -> void:
	if r<0.85 or col.a<0.015: return
	var points:=PackedVector2Array()
	for i in 8:
		points.append(p+Vector2.from_angle(i*PI*0.25)*r*(1.0 if i%2==0 else 0.29))
	canvas.draw_colored_polygon(points,col)

func halo(canvas:Node2D,p:Vector2,r:float,col:Color) -> void:
	canvas.draw_texture_rect(GLOW,Rect2(p-Vector2.ONE*r*0.5,Vector2.ONE*r),false,col)

func fire(canvas:Node2D,p:Vector2,amount:float,rad:=1.0) -> void:
	if amount<=0.01:return
	var f:=amount*(0.91+0.08*sin(5.8*time+p.x))
	halo(canvas,p,127*rad,Color(1,0.65,0.22,0.96*f))
	halo(canvas,p,56*rad,Color(1,0.84,0.38,f))
	star(canvas,p,7.1*rad*f,Color(LIGHT,amount))
	canvas.draw_circle(p,2.3*rad*f,Color(1,1,0.87,amount))

func divider(x:float,y:float,r:float,space:float,c:Color) -> void:
	for side in [-1,1]:
		ui.draw_line(Vector2(x+r*side,y),Vector2(x+space*side,y),Color(c,0.66),0.8,true)
		star(ui,Vector2(x+side*(space-7),y),3.7,c)

# 两层飘落轨迹。距离不同，落速、横摆和翻面周期也不同。
func petals(amount:int,alpha:float,until:=980.0) -> void:
	for i in amount:
		var near:=float(i%4==1)
		var t:=clock*(0.7+near*0.45)+i*8.63
		var y:=fposmod(i*73.54+clock*(16+12*near+i%8),630)-45
		var x:=fposmod(i*127.6+clock*(30+10*near)+27*sin(t),until+70)-35
		var r:=2.9+near*1.9+(i%3)*0.38
		var p:=Vector2(x,y)
		var tint:=Color("ffdecd") if i%3!=0 else Color("ed88a0")
		tint.a=alpha*(0.55+0.23*near+0.16*sin(t))
		front.draw_set_transform(p,0.9*sin(t*1.4)-0.6,Vector2(r,r*(0.15+absf(cos(t*1.7))*0.42)))
		front.draw_colored_polygon(PackedVector2Array([Vector2(-1,0),Vector2(-0.5,-0.8),Vector2(0.45,-1),Vector2(1,-0.35),Vector2(0.82,0),Vector2(1,0.45),Vector2(0.38,1),Vector2(-0.54,0.65)]),tint)
	front.draw_set_transform(Vector2.ZERO)

func dust(count:int,low:float,high:float) -> void:
	for i in count:
		var x:=fposmod(i*162.88+sin(i+clock)*7+clock*4,960)
		var y:=low+fposmod(i*68.35-clock*(4+i%6),high-low)
		var a:=clampf(sin(clock*1.9+i*8.17),0,1)
		var p:=Vector2(x,y)
		halo(glow,p,20,Color(1,0.75,0.43,0.58*a))
		star(glow,p,1.2+(i%4)*0.69,Color(LIGHT,a))

func accepted(e:InputEvent) -> bool:
	return e.is_action_pressed("start") or e.is_action_pressed("ui_accept") or (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed)
