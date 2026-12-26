extends Sprite2D
## 用同一张纸艺图集在衣帽间、站姿与飞行中显示头饰。各个矩形均留出采样边距。
const SHEET:="res://assets/hats/paper.png"
const REGIONS:=[
	Rect2(52,130,392,257),Rect2(476,166,399,205),Rect2(926,169,364,197),Rect2(1357,157,333,209),
	Rect2(52,567,377,208),Rect2(481,542,381,254),Rect2(891,514,425,272),Rect2(1361,529,369,272)
]
const LABELS := ["不佩戴","圣诞帽","小猫耳","恶魔角","小王冠","新芽","蝴蝶结","巫师帽","绯樱花"]
# 原画里的宽度、帽子底部贴住绒毛的比例、相对于额头的位移、倾角。
const FIT := [
	Vector4.ZERO,Vector4(334,0.86,14,-0.16),Vector4(349,0.81,0,-0.13),
	Vector4(324,0.87,2,-0.12),Vector4(276,0.83,-4,-0.19),Vector4(237,0.91,0,-0.12),
	Vector4(251,0.62,14,-0.18),Vector4(330,0.88,0,-0.13),Vector4(221,0.59,18,-0.12)
]
const EYES := [Vector2(159,309),Vector2(160,308),Vector2(161,306),Vector2(161,304),
	Vector2(160,301),Vector2(160,299),Vector2(159,298),Vector2(158,298),
	Vector2(157,300),Vector2(157,303),Vector2(157,306),Vector2(158,308)]
static var PIECES:Array=[]
var grounded:=false
var wing
var _fit:=Vector4.ZERO
var _factor:=1.0
var _tex:Texture2D
var _frame:=0

static func prepare() -> void:
	if not PIECES.is_empty():return
	var atlas:=load(SHEET) as Texture2D
	var pieces:=[null]
	for area in REGIONS:
		var item:=AtlasTexture.new()
		item.atlas=atlas
		item.region=area
		item.filter_clip=true
		pieces.append(item)
	PIECES=pieces

func _ready() -> void:
	name="Headwear"
	wing=get_parent()
	process_priority=20
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	visible=false
	set_process(false)

func wear(which:int) -> void:
	texture=PIECES[which]
	visible=which!=0
	set_process(visible and not grounded)
	if not visible:return
	_fit=FIT[which]
	offset=Vector2(0,texture.get_height()*(0.5-_fit.y))
	_factor=_fit.x/texture.get_width()
	if grounded:
		position=Vector2(621+_fit.z,357)
		rotation=_fit.w
		scale=Vector2.ONE*_factor
	else:
		_process(0)

func _process(_dt:float) -> void:
	if not visible:return
	if wing is AnimatedSprite2D:
		_frame=wing.frame
	elif wing.texture!=_tex:
		_tex=wing.texture
		if _tex: _frame=clampi(_tex.resource_path.get_file().get_basename().right(2).to_int(),0,11)
	var face:float=-1.0 if wing.flip_h else 1.0
	var at:Vector2=EYES[_frame]+Vector2(36+_fit.z*0.228,-37)-Vector2(256,256)
	position=Vector2(face*at.x,at.y)+wing.offset
	scale=Vector2(face,1.0)*(_factor*0.228)
	rotation=_fit.w*face
