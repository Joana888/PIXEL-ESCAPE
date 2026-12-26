extends RefCounted
## 蝙蝠纸片碰撞。相对坐标以蝙蝠根节点为原点，保留上一拍与这一拍各自的刚体和翼膜。
## bat.png 原尺寸 1536 × 1024，按 90% 不透明度取外轮廓，忽略纸片外的柔光。
const SILHOUETTE := [
	Vector2(526,192),Vector2(483,210),Vector2(421,256),Vector2(381,300),
	Vector2(342,359),Vector2(334,284),Vector2(328,283),Vector2(308,294),
	Vector2(274,327),Vector2(237,392),Vector2(218,467),Vector2(218,475),
	Vector2(179,512),Vector2(152,555),Vector2(136,620),Vector2(110,663),
	Vector2(111,670),Vector2(123,677),Vector2(231,652),Vector2(265,650),
	Vector2(328,666),Vector2(373,685),Vector2(469,720),Vector2(561,741),
	Vector2(647,748),Vector2(719,748),Vector2(823,738),Vector2(935,716),
	Vector2(1052,679),Vector2(1151,634),Vector2(1284,559),Vector2(1319,549),
	Vector2(1347,548),Vector2(1385,514),Vector2(1442,481),Vector2(1401,485),
	Vector2(1374,485),Vector2(1297,472),Vector2(1222,447),Vector2(1088,388),
	Vector2(1038,370),Vector2(951,348),Vector2(880,339),Vector2(797,339),
	Vector2(704,352),Vector2(633,372),Vector2(539,408),Vector2(484,422),
	Vector2(512,369),Vector2(529,311),Vector2(539,200),Vector2(535,192)
]

var _body:=PackedVector2Array(SILHOUETTE)
var _old:Array[PackedVector2Array]=[]
var _new:Array[PackedVector2Array]=[]
var _facing:=0
var _ball:=0.0
var _spine:=0.0

func reset()->void:
	_old=[]
	_new=[]
	_facing=0

func pose(at:Vector2, body:Sprite2D, wing:Node2D)->void:
	var torso:=body.global_transform
	torso.origin-=at
	var frame:=wing.global_transform
	frame.origin-=at
	pose_parts(torso,frame,wing.contact_far,wing.contact_near)

# 联机的房主也可在物理帧传入与画面相同的相对变换，不依赖渲染帧率。
func pose_parts(torso:Transform2D,frame:Transform2D,far_wing:PackedVector2Array,near_wing:PackedVector2Array)->void:
	torso.origin-=torso.basis_xform(Vector2(768,512))
	var mirror:=1 if frame.determinant()>=0 else -1
	# 瞬时镜像不应该把翅尖扫过身体另一侧。
	if mirror==_facing:
		_old=_new
	else:
		_old=[]
	_facing=mirror
	_new=[torso*_body,frame*far_wing,frame*near_wing]

func touches(start:Vector2, finish:Vector2, radius:float, half_spine:=0.0)->bool:
	if _new.is_empty():return false
	var zone:=185.0+radius+half_spine
	if Geometry2D.get_closest_point_to_segment(Vector2.ZERO,start,finish).length_squared()>zone*zone:return false
	_ball=radius
	_spine=half_spine
	var prior:=_old if not _old.is_empty() else _new
	for i in 3:
		var previous:PackedVector2Array=prior[i]
		var current:PackedVector2Array=_new[i]
		var first:=0 if i==0 else 1
		if i==0 and Geometry2D.is_point_in_polygon(start,previous):return true
		for j in range(first,current.size()):
			var next:=(j+1) if j+1<current.size() else first
			var a:=previous[j]-start
			var b:=previous[next]-start
			var c:=current[j]-finish
			var d:=current[next]-finish
			if _crossed(a,b,c,d):return true
			# 扇翼翻面可能出现自交，逐个检查三角扇，不用凸包填死翼间的空隙。
			if i>0:
				var pivot:=previous[0]-start
				if Geometry2D.point_is_inside_triangle(Vector2.ZERO,pivot,a,b):return true
				if _crossed(pivot,a,current[0]-finish,c):return true
	return false

# 两端点分别线性运动的边。用相对速度的上界排除整段时间；仅在靠近时二分，
# 避免高速俯冲、玩家反向跳或两帧间扇过绒灯时漏碰。最坏误差不足 0.06 个逻辑像素。
func _crossed(a:Vector2,b:Vector2,c:Vector2,d:Vector2)->bool:
	if minf(minf(a.x,b.x),minf(c.x,d.x))>_ball or maxf(maxf(a.x,b.x),maxf(c.x,d.x))< -_ball:return false
	var h:=_ball+_spine
	if minf(minf(a.y,b.y),minf(c.y,d.y))>h or maxf(maxf(a.y,b.y),maxf(c.y,d.y))< -h:return false
	var m:=(a+c)*0.5
	var n:=(b+d)*0.5
	var dist:float
	if _spine>0:
		var pts:=Geometry2D.get_closest_points_between_segments(Vector2(0,-_spine),Vector2(0,_spine),m,n)
		dist=pts[0].distance_to(pts[1])
	else:
		dist=Geometry2D.get_closest_point_to_segment(Vector2.ZERO,m,n).length()
	if dist<=_ball:return true
	var reach:=maxf(a.distance_to(m),b.distance_to(n))
	if dist>_ball+reach:return false
	if reach<0.055:return true
	return _crossed(a,b,m,n) or _crossed(m,n,c,d)
