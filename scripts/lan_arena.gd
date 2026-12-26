extends Node2D
## 960 × 540 的同屏竞技场。所有角色使用同一套固定坐标，风景动画不参与碰撞。
const NAMES := ["樱灯渡", "镜月湾", "金枫涧", "惊雷岬"]
# 第 0 项是地面。其余坐标既供联机判定，也用来对齐浮岛的金边。
const FLOOR := Vector3(0,960,503)
const ROUTES := [
	# 樱灯渡：两侧逐级攀登，中间另有一条低线。
	[FLOOR,Vector3(45,205,376),Vector3(236,380,266),Vector3(404,563,169),
	Vector3(603,738,266),Vector3(772,919,376),Vector3(386,577,382)],
	# 镜月湾：月牙形双峰，中央可绕行。
	[FLOOR,Vector3(48,170,267),Vector3(190,342,392),Vector3(402,564,302),
	Vector3(616,767,392),Vector3(810,928,332),Vector3(225,372,175),Vector3(586,716,175)],
	# 金枫涧：高低交错的树冠，左右落差不同。
	[FLOOR,Vector3(39,191,353),Vector3(267,495,413),Vector3(563,692,323),
	Vector3(767,924,376),Vector3(83,248,176),Vector3(326,475,262),Vector3(646,778,170)],
	# 惊雷岬：峡口窄台与交替上升的山脊。
	[FLOOR,Vector3(44,169,401),Vector3(61,171,240),Vector3(244,391,321),
	Vector3(414,522,211),Vector3(443,552,400),Vector3(602,729,290),Vector3(789,920,379),Vector3(660,771,158)]
]
# 每座浮岛有一个可直接拾取的点。其余点沿地面、跳跃弧线和岛间空隙分布。
const OPENINGS := [
	[Vector2(248,456),Vector2(408,456),Vector2(649,456),Vector2(833,456),
	Vector2(166,166),Vector2(233,350),Vector2(715,363),Vector2(880,139)],
	[Vector2(184,456),Vector2(481,456),Vector2(801,456),Vector2(82,113),
	Vector2(365,267),Vector2(593,271),Vector2(852,118)],
	[Vector2(225,456),Vector2(537,456),Vector2(716,456),Vector2(903,456),
	Vector2(278,254),Vector2(520,137),Vector2(896,141)],
	[Vector2(209,456),Vector2(379,456),Vector2(659,456),Vector2(905,456),
	Vector2(291,153),Vector2(872,116)]
]
var ledges:Array[Vector3]=[]
var spots:Array[Vector2]=[]
var _which:=0
var _clock:=0.0
const THEMES:=["pink","blue","amber","tempest"]
const LEVELS:=[1,2,4,5]
const BLOOM:=preload("res://assets/props/glow.png")
const SHRUB:=preload("res://assets/props/sky_gardens.png")
const EDGES:=[Color("ffedac"),Color("c0f8ff"),Color("ffe39b"),Color("e0d2ff")]
const TRIMS:=[Color("b65166"),Color("578cb4"),Color("c86d27"),Color("9776d3")]
const INKS:=[Color("471a37"),Color("161b40"),Color("47172a"),Color("201a43")]
var _sky:Texture2D
var _stone:Texture2D
var _ground:Texture2D

func setup(which:int) -> void:
	_which=clampi(which,0,NAMES.size()-1)
	ledges.assign(ROUTES[_which])
	spots.clear()
	for i in range(1,ledges.size()):
		var ledge:=ledges[i]
		spots.append(Vector2((ledge.x+ledge.y)*0.5,ledge.z-47))
	for point in OPENINGS[_which]: spots.append(point)
	var theme:String=THEMES[_which]
	_sky=load("res://assets/background/level%d_bg.png"%LEVELS[_which])
	_stone=load("res://assets/props/island_%s_a.png"%theme)
	_ground=load("res://assets/props/ledge_mark_%s.png"%theme)
	_clock=0.0
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	queue_redraw()

func _ready() -> void:
	if not _sky: setup(_which)

func _process(delta:float) -> void:
	_clock+=delta
	queue_redraw()

func _draw() -> void:
	if not _sky:return
	_distant_view()
	match _which:
		0:_sakura()
		1:_lake()
		2:_autumn()
		3:_rain()
	for i in range(1,ledges.size()): _island(ledges[i],i)
	_shore()

func _light(p:Vector2,r:Vector2,c:Color) -> void:
	draw_texture_rect(BLOOM,Rect2(p-r,2*r),false,c)

func _spark(p:Vector2,r:float,c:Color) -> void:
	var a:=Vector2(0,r)
	var b:=Vector2(r*0.8,0)
	draw_colored_polygon(PackedVector2Array([p+a,p+(a+b)*0.21,p+b,p+(b-a)*0.21,p-a,p-(a+b)*0.21,p-b,p+(a-b)*0.21]),c)

func _distant_view() -> void:
	# 原画保留纵横比，只裁两侧，保持天体、拱桥和塔楼的比例。
	var x:float=[-69,-48,-70,-84][_which]
	var offset:=29.0 if _which==1 else 0.0
	var sky_size:=_sky.get_size()
	var ratio:=(505.0-offset)/sky_size.y
	var w:=ratio*sky_size.x
	if _which==1:
		# 月牙留在计分栏下方，上沿用原画里的柳梢补足。
		var seam:=offset+55.0*ratio
		draw_texture_rect_region(_sky,Rect2(x,0,w,seam),Rect2(0,0,sky_size.x,55))
		draw_texture_rect_region(_sky,Rect2(x,seam,w,505-seam),Rect2(0,55,sky_size.x,sky_size.y-55))
	else:
		draw_texture_rect(_sky,Rect2(x,0,w,505),false)
	var shade:Color=[Color("64234422"),Color("1819431e"),Color("5e163026"),Color("18133920")][_which]
	draw_rect(Rect2(0,0,960,503),shade)
	_light(Vector2(480,457),Vector2(762,174),Color(INKS[_which],0.22))
	# 下缘的暖雾或冷雾区分前景与背景。
	for side in [0,960]:
		_light(Vector2(side,290),Vector2(250,468),Color(INKS[_which],0.27))

func _sprig(p:Vector2,sz:Vector2,flip:bool=false) -> void:
	var row:float=(LEVELS[_which]-1)*90
	draw_set_transform(p,0,Vector2(-1 if flip else 1,1))
	draw_texture_rect_region(SHRUB,Rect2(0,-sz.y,sz.x,sz.y),Rect2(2,row+3,222,83))
	draw_set_transform(Vector2.ZERO)

func _island(a:Vector3,idx:int) -> void:
	var w:=a.y-a.x
	var p:=Vector2((a.x+a.y)*0.5,a.z)
	var edge:Color=EDGES[_which]
	var size:float=[260.0,260.0,188.0,156.0][_which]
	var scale_y:=clampf(0.34+w*0.00078,0.41,0.5)
	var source_width:=size+30
	var shadow:=Color(INKS[_which],0.5)
	_light(p+Vector2(3,22),Vector2(w*0.9,45),shadow)
	_light(p,Vector2(w*0.78,14),Color(edge,0.45))
	# 以原图真实的台面为锚点。靠近地面的岛上省去长坠子。
	var sh:=86 if a.z>372 else 135
	var sw:=w*source_width/size
	draw_texture_rect_region(_stone,Rect2(p.x-sw*0.5,p.y,sw,sh*scale_y),Rect2(180-source_width*0.5,16,source_width,sh))
	var left:=Vector2(a.x,a.z)
	var right:=Vector2(a.y,a.z)
	draw_line(left,right,edge,2,true)
	draw_line(left+Vector2(4,2),right+Vector2(-4,2),TRIMS[_which],1,true)
	for end in [left,right]:
		_spark(end,3.9,edge)
		_light(end,Vector2(24,18),Color(edge,0.34+0.17*sin(_clock*2+end.x)))
	# 边角长出的枝条只占台面外端，不盖住落脚点。
	var side:float=-1 if idx%2==0 else 1
	if idx%3!=0:
		var swidth:=minf(49.0,w*0.32)
		var anchor:=Vector2(p.x+side*(w/2-swidth+2),p.y+0.5)
		_sprig(anchor,Vector2(swidth,17+idx%4),side<0)
	if sh>90:
		_light(p+Vector2(-2,scale_y*115),Vector2(26,26),Color(edge,0.35+0.12*sin(_clock*2+idx)))

func _shore() -> void:
	var edge:Color=EDGES[_which]
	var ink:Color=INKS[_which]
	var top:=int(ledges[0].z)
	_light(Vector2(480,top),Vector2(860,46),Color(ink,0.5))
	for side in [0,1]:
		_sprig(Vector2(side*960,top),Vector2(70,34),side==1)
	for i in 11:
		var x:=62+88*i
		var blocked:=x<149
		for spot in spots:
			if spot.y>433 and absf(x-spot.x)<39: blocked=true
		if not blocked:
			_sprig(Vector2(x,top),Vector2(52+i%4*6,19+i%3*4),i%2==1)
	draw_rect(Rect2(0,top,960,37),ink)
	for i in 4:
		draw_set_transform(Vector2(240*(i+i%2),top),0,Vector2(1 if i%2==0 else -1,1))
		draw_texture_rect_region(_ground,Rect2(0,0,240,38),Rect2(12,960,480,118))
	draw_set_transform(Vector2.ZERO)
	draw_line(Vector2(0,top),Vector2(960,top),edge,2,true)
	draw_line(Vector2(0,top+3),Vector2(960,top+3),Color(TRIMS[_which],0.85),1.3,true)
	for i in 10:
		var x:=48+i*96
		var p:=Vector2(x,top+7)
		draw_circle(p,4.9,ink,true,-1,true)
		_spark(p,4,edge)
		for side in [-1,1]:
			draw_line(p+Vector2(6*side,0),p+Vector2(23*side,0),Color(edge,0.62),0.8,true)
			draw_circle(p+Vector2(27*side,0),1.1,edge,true,-1,true)

# 四种天气只在岛屿背后流动，物件和玩家永远在最前层。
func _sakura() -> void:
	_light(Vector2(109,258),Vector2(191,191),Color(1,0.78,0.41,0.29+0.04*sin(_clock)))
	for i in 29:
		var t:=_clock*(0.8+i%5*0.07)
		var p:=Vector2(fposmod(i*209.7+24*t+42*sin(t*1.33+i*2.3),1020)-30,65+fposmod(i*98.7+30*t+29*cos(i*2.7),460))
		var r:=2.3+(i%4)*0.85
		var tint:=Color("ffdccc") if i%3!=1 else Color("d55779")
		draw_set_transform(p,-0.65+sin(t*0.9+i),Vector2(r,r*(0.21+absf(cos(2*t+i))*0.48)))
		draw_colored_polygon(PackedVector2Array([Vector2(-1,0),Vector2(-0.3,-0.9),Vector2(0.66,-0.9),Vector2(1,-0.4),Vector2(0.78,0),Vector2(1,0.45),Vector2(0.6,0.9),Vector2(-0.45,0.72)]),Color(tint,0.81))
	draw_set_transform(Vector2.ZERO)

func _lake() -> void:
	_light(Vector2(169,91),Vector2(113,113),Color(0.74,0.89,1,0.44))
	for i in 22:
		var f:=0.5+0.5*sin(_clock*1.63+i*12.84)
		var p:=Vector2(fposmod(i*113.71,960),76+fposmod(i*96.53,146))
		_spark(p,1.3+2.3*f,Color(0.86,0.96,1.0,0.22+0.55*f))
	for i in 38:
		var t:=_clock*1.73+i
		var p:=Vector2(fposmod(i*369.44+6*sin(t),960),419+fposmod(i*81.19,73))
		var w:=Vector2(5+4*sin(t),0)
		draw_line(p-w,p+w,Color(0.94,0.99,1,(0.25+0.18*sin(t*1.34))),1.1,true)
	var phase:=fposmod(_clock+0.33,6.4)
	if phase<1.7:
		var tail:=Vector2(130,-52)
		var at:=Vector2(673,57)-phase*tail
		var f:=sin(phase*PI/1.7)
		draw_polyline_colors(PackedVector2Array([at,at+tail]),PackedColorArray([Color(1,1,0.9,f),Color(0.5,1,1,0)]),1.3,true)
		_spark(at,4.2,Color(1,1,0.93,f))

func _autumn() -> void:
	_light(Vector2(365,322),Vector2(318,297),Color(1,0.81,0.29,0.41+0.04*sin(_clock*0.92)))
	for i in 15:
		var t:=_clock*(0.79+0.09*(i%5))
		var p:=Vector2(fposmod(i*101+29*sin(t+i)-23*t,994)-17,54+fposmod(i*229+34*t,482))
		var f:=0.54+0.35*sin(t+i)
		draw_set_transform(p,0.65*t+i,Vector2(0.55+0.14*(i%4),f))
		var c:=Color("e55620") if i%2==0 else Color("ffdf6e")
		draw_colored_polygon(PackedVector2Array([Vector2(-9,0),Vector2(-4,-1),Vector2(-6,-6),Vector2(-2,-4),Vector2(0,-10),Vector2(3,-3),Vector2(8,-5),Vector2(5,-1),Vector2(9,0),Vector2(3,4),Vector2(0,5),Vector2(-5,3)]),Color(c,0.83))
		draw_line(Vector2(0,8),Vector2(0,-5),Color("994735b2"),0.84,true)
	draw_set_transform(Vector2.ZERO)
	for j in 19:
		var p:=Vector2(fposmod(j*197.53+14*_clock,960),492-fposmod(j*85+_clock*15,264))
		var a:=0.41+0.35*sin(_clock*2+j*2.19)
		_light(p,Vector2(17,17),Color(1,0.78,0.19,a))
		draw_circle(p,1.45,Color(1,0.94,0.73,a),true,-1,true)

func _rain() -> void:
	for i in 112:
		var d:=_clock*(240+i%8*19)
		var p:=Vector2(fposmod(i*71.9-d*0.23,980),60+fposmod(i*163.27+d,456))
		draw_line(p,p+Vector2(-0.23,1)*(5+i%12),Color(0.79,0.84,1,0.12+0.045*(i%4)),1.0,true)
	# 雷光仅照亮局部云层，不把整幅画面刷白。
	var t:=fposmod(_clock+0.31,5.8)
	var side:=1 if floori((_clock+0.31)/5.8)%2==0 else -1
	var glow:=exp(-pow((t-1.1)/0.43,2.0))
	var p:=Vector2(480+side*117,77)
	_light(p,Vector2(340,190),Color(0.74,0.73,1,0.08+glow*0.35))
	if glow>0.06:
		draw_set_transform(p,0,Vector2(side,1))
		var bolt:=PackedVector2Array([Vector2(0,0),Vector2(-16,19),Vector2(-18,31),Vector2(-47,47),Vector2(-42,54),Vector2(-57,76),Vector2(-59,89),Vector2(-76,98)])
		draw_polyline(bolt,Color(0.78,0.62,1,0.20*glow),4,true)
		draw_polyline(bolt,Color(0.88,0.87,1,0.87*glow),1.3,true)
		draw_polyline(PackedVector2Array([Vector2(-47,47),Vector2(-70,50),Vector2(-86,66),Vector2(-101,69)]),Color(0.86,0.80,1,0.6*glow),0.9,true)
		draw_set_transform(Vector2.ZERO)
