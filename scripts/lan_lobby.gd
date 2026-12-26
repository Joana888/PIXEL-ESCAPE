extends Node2D
## 局域网对战共用入口、准备和结算画面。这里只负责显示与输入，房间状态由父场景同步。
const FONT:=preload("res://assets/fonts/serif.ttf")
const GLOW:=preload("res://assets/props/glow.png")
const FLIGHT:=preload("res://assets/characters/flight.tres")
const VIEWS:=[
	preload("res://assets/background/level1_bg.png"),preload("res://assets/background/level2_bg.png"),
	preload("res://assets/background/level4_bg.png"),preload("res://assets/background/level5_bg.png")
]
const LIGHT:=Color("fff1d5")
const GOLD:=Color("ffcf90")
const INK:=Color("401f3c")
const QUIET:=Color("e6ced5")
const MINT:=Color("b8f7db")
const ROSE:=Color("ffbbaf")
const SKY:=Color("bfe2ff")
const PAGES:=["home","name","invite","connecting","room","result"]
const ACTION:=Rect2(532,416,208,46)
const LEFT:=Rect2(220,416,208,46)
const BACK:=Rect2(22,19,132,45)
const MAP_PREV:=Rect2(196,415,50,48)
const MAP_NEXT:=Rect2(405,415,50,48)
const SWAP:=Rect2(429,301,102,42)
const RENAME:=Rect2(612,78,78,30)
const REFRESH:=Rect2(640,127,80,29)
const HOST:=Rect2(368,425,224,45)
const PREVIOUS:=Rect2(402,362,40,38)
const NEXT:=Rect2(518,362,40,38)
const SUBMIT:=Rect2(375,335,210,46)
const DECLINE:=Rect2(294,336,170,45)
const ACCEPT:=Rect2(496,336,170,45)
const STEPS:=4

@onready var game=get_parent()
var _moth:=AnimatedSprite2D.new()
var _bat:=preload("res://scripts/batling.gd").new()
var _field:=LineEdit.new()
var _t:=0.0
var _page:=""
var _choice:=""
var _hover:=""
var _peers:Array=[]
var _sheet:=0
var _msg:=""
var _msg_left:=0.0
var _refresh_age:=0.0
var _invite_age:=0.0
var _wait_time:=0.0

func _ready() -> void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_moth.sprite_frames=FLIGHT
	_moth.flip_h=true
	_moth.play("fly",0.63)
	add_child(_moth)
	GameInput.dress(_moth)
	add_child(_bat)
	add_child(_field)
	_field.position=Vector2(329,204)
	_field.size=Vector2(302,50)
	_field.alignment=HORIZONTAL_ALIGNMENT_CENTER
	_field.placeholder_text="输入你的昵称"
	_field.max_length=10
	_field.keep_editing_on_text_submit=true
	_field.text_submitted.connect(_submitted)
	_field.add_theme_font_override("font",FONT)
	_field.add_theme_font_size_override("font_size",23)
	_field.add_theme_color_override("font_color",INK)
	_field.add_theme_color_override("font_placeholder_color",Color("99536c88"))
	_field.add_theme_color_override("caret_color",INK)
	_field.add_theme_color_override("selection_color",Color("8a4156"))
	_field.add_theme_color_override("font_selected_color",LIGHT)
	for kind in ["normal","focus"]:
		_field.add_theme_stylebox_override(kind,StyleBoxEmpty.new())
	_field.hide()
	visibility_changed.connect(_visibility)

func _visibility() -> void:
	if not is_visible_in_tree():
		_field.release_focus()
		_field.hide()
		_page=""

func _sync() -> void:
	if _page==game.page:return
	_page=game.page
	_hover=""
	_msg_left=0.0
	_wait_time=0
	_choice={"home":"host","name":"save","room":"start","connecting":"cancel","invite":"accept","result":"again"}.get(_page,"")
	_field.visible=_page=="name"
	if _field.visible:
		_field.text=game.profile_name
		_field.grab_focus()
		_field.select_all()
	else:_field.release_focus()
	if _page=="invite":_invite_age=0.0
	if _page=="home":
		_sheet=0
		_scan()

func _scan() -> void:
	_peers=game.nearby()
	_sheet=mini(_sheet,_pages()-1)
	if _choice.begins_with("peer:") and not _actions().has(_choice):_choice=""
	if _hover.begins_with("peer:") and not _actions().has(_hover):_hover=""

func _submitted(value:String) -> void:
	if visible and game.page=="name":game.save_name(value)

func _pages() -> int:
	return maxi(1,ceili(_peers.size()/float(STEPS)))

func _row(i:int) -> Rect2:
	return Rect2(229,164+49*i,502,46)

func _process(dt:float) -> void:
	if not is_visible_in_tree():return
	_sync()
	if _page not in PAGES:return
	_t+=dt
	_refresh_age+=dt
	_invite_age+=dt
	_wait_time+=dt
	_msg_left=maxf(0.0,_msg_left-dt)
	if _page=="home":_scan()
	var home:=_page=="home"
	var narrow:=_page in ["name","invite","connecting"]
	var win:=int(game.state.get("winner",-1)) if _page=="result" else -1
	var x:=118 if home else 145 if narrow else 252
	var y:=230 if home else 215 if narrow else 193
	_moth.position=Vector2(x,y+4*sin(_t*2.7))
	_bat.position=Vector2(960-x,y+4*sin(_t*2.5))
	_moth.scale=Vector2.ONE*(0.36 if home else 0.405 if narrow else 0.445)
	_bat.scale=Vector2.ONE*(0.71 if home else 0.83 if narrow else 1.0)
	_bat.flutter(dt,0.62,0.65 if win==1 else 0.0,0.7 if win==0 else 0.0,0.08)
	_moth.modulate=Color.WHITE if win!=1 else Color("dbbecb")
	_bat.modulate=Color.WHITE if win!=0 else Color("e2d2d9")
	queue_redraw()

func _can_start() -> bool:
	return game.connected and (not game.hosting or game.other_ready)

func _actions() -> Dictionary:
	var a:={"back":BACK}
	match _page:
		"home":
			a.host=HOST
			a.rename=RENAME
			a.refresh=REFRESH
			if _pages()>1:
				a.prev=PREVIOUS
				a.next=NEXT
			for i in STEPS:
				var k:=i+_sheet*STEPS
				if k>=_peers.size():break
				if _peers[k].status!="busy":a["peer:"+str(_peers[k].id)]=_row(i)
		"name":a.save=SUBMIT
		"invite":
			a.decline=DECLINE
			a.accept=ACCEPT
		"connecting":a.cancel=SUBMIT
		"room":
			if game.hosting:
				a.prev=MAP_PREV
				a.next=MAP_NEXT
				a.swap=SWAP
			if _can_start():a.start=ACTION
		"result":
			a.again=LEFT
			a.leave=ACTION
	return a

func _say(line:String) -> void:
	_msg=line
	_msg_left=2.2

func _cycle(direction:int) -> void:
	var ids:Array=[]
	if _page=="home":
		ids=["host","rename","refresh"]
		for id in _actions():
			if id.begins_with("peer:"):ids.append(id)
	elif _page=="invite":ids=["accept","decline"]
	else:ids=["again","leave"]
	_choice=ids[posmod(ids.find(_choice)+direction,ids.size())]
	_hover=""

func _act(id:String) -> void:
	if id.begins_with("peer:"):
		if _actions().has(id):game.choose_peer(id.substr(5))
		return
	match id:
		"host":game.host_room()
		"rename":game.edit_name()
		"refresh":
			_refresh_age=0.0
			game.refresh()
			_scan()
		"save":
			if _field.has_ime_text():_field.apply_ime()
			game.save_name(_field.text)
		"accept":game.accept_invite()
		"prev","next":
			var dir:=1 if id=="next" else -1
			if _page=="home":
				_sheet=posmod(_sheet+dir,_pages())
				_choice="host"
			else:
				game.change_map(dir)
				_choice="start"
		"swap":
			game.swap_roles()
			_choice="start"
		"start":
			if _can_start():game.ready_up()
			else:_say("等对方准备好后，房主就能开始对战")
		"again":game.rematch()
		"back","cancel","leave","decline":game.back()

func _input(e:InputEvent) -> void:
	if not is_visible_in_tree() or game.page not in PAGES:return
	_sync()
	if _page=="invite" and _invite_age<0.28:return
	var actions:=_actions()
	if e is InputEventMouse:
		_hover=""
		for id in actions:
			if actions[id].has_point(e.position):
				_hover=id
				break
		if e is InputEventMouseButton and e.pressed:
			if _page=="home" and _pages()>1 and e.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
				get_viewport().set_input_as_handled()
				_act("prev" if e.button_index==MOUSE_BUTTON_WHEEL_UP else "next")
			elif e.button_index==MOUSE_BUTTON_LEFT and _hover!="":
				get_viewport().set_input_as_handled()
				_act(_hover)
		return
	if not e is InputEventKey or not e.pressed or e.echo:return
	var key:int=e.keycode if e.keycode!=KEY_NONE else e.physical_keycode
	var id:=""
	# 输入法选字和回车提交交给 LineEdit。输入框外点击不影响再次聚焦。
	if _page=="name":
		if _field.has_ime_text():return
		if key==KEY_TAB:
			_field.grab_focus()
			get_viewport().set_input_as_handled()
			return
		if key!=KEY_ESCAPE:
			if _field.has_focus() or key not in [KEY_ENTER,KEY_KP_ENTER]:return
	if key==KEY_ESCAPE:id="back"
	elif key in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE]:
		id=_hover if _hover!="" and _hover!="back" and _page in ["invite","result","home"] else _choice
	elif _page=="room" and game.hosting:
		match key:
			KEY_A,KEY_LEFT:id="prev"
			KEY_D,KEY_RIGHT:id="next"
			KEY_R:id="swap"
	elif _page in ["home","invite","result"]:
		if _page=="home" and key==KEY_F5:id="refresh"
		elif _page=="home" and key==KEY_F2:id="rename"
		elif _page=="home" and key in [KEY_LEFT,KEY_RIGHT] and _pages()>1:
			id="prev" if key==KEY_LEFT else "next"
		elif key in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_W,KEY_S,KEY_TAB]:
			_cycle(-1 if key in [KEY_UP,KEY_LEFT,KEY_W] or e.shift_pressed else 1)
			get_viewport().set_input_as_handled()
			return
	if id!="":
		get_viewport().set_input_as_handled()
		_hover=""
		_act(id)

func _text(s:String,x:float,y:float,size:int,col:Color=LIGHT,limit:=900.0) -> void:
	var w:=FONT.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	while w>limit and size>12:
		size-=1
		w=FONT.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var pos:=Vector2(roundf(x-w*0.5),roundf(y+(FONT.get_ascent(size)-FONT.get_descent(size))*0.5))
	draw_string(FONT,pos,s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,col)

func _star(p:Vector2,r:float,c:Color) -> void:
	var pts:=PackedVector2Array()
	for i in 8:pts.append(p+Vector2.from_angle(i*PI/4.0)*r*(1 if i%2==0 else 0.29))
	draw_colored_polygon(pts,c)

func _halo(p:Vector2,r:float,c:Color) -> void:
	draw_texture_rect(GLOW,Rect2(p-Vector2.ONE*r,Vector2.ONE*2*r),false,c)

func _cut(r:Rect2,n:float) -> PackedVector2Array:
	var a:=r.position
	var b:=r.end
	return PackedVector2Array([Vector2(a.x+n,a.y),Vector2(b.x-n,a.y),Vector2(b.x,a.y+n),
		Vector2(b.x,b.y-n),Vector2(b.x-n,b.y),Vector2(a.x+n,b.y),Vector2(a.x,b.y-n),
		Vector2(a.x,a.y+n),Vector2(a.x+n,a.y)])

func _plate(r:Rect2,fill:Color,edge:Color,n:=12.0)->void:
	var p:=_cut(r,n)
	draw_colored_polygon(p,fill)
	draw_polyline(p,edge,1.1,true)

func _btn(id:String,r:Rect2,title:String,enabled:=true,small:=false) -> void:
	var lit:=enabled and (id==_hover or (_hover=="" and id==_choice))
	var center:=r.get_center()
	var fill:=Color("ffde9c") if lit else Color("482544") if enabled else Color("39233f9f")
	var edge:=GOLD if enabled else Color("a78d9999")
	var ink:=INK if lit else LIGHT if enabled else Color("d0b9c5cf")
	if lit:_halo(center,95.0,Color("ffbe7e3e"))
	_plate(r,fill,edge,8.0 if small else 14.0)
	if lit:draw_polyline(_cut(r.grow(-4),6.0 if small else 12.0),Color("a35b52"),0.8,true)
	if not small:
		for side in [-1,1]:
			_star(center+Vector2(side*(r.size.x*0.5-29),0),5,ink)
	_text(title,center.x,center.y,15 if small else 20,ink,r.size.x-(15 if small else 70))

func _arrow(p:Vector2,sign_x:int,id:String,w:=7.0) -> void:
	var c:=LIGHT if _hover==id else GOLD
	draw_polyline(PackedVector2Array([p+Vector2(-sign_x*w,-w),p+Vector2(0.35*sign_x*w,0),p+Vector2(-sign_x*w,w)]),c,2.0,true)

func _rule(p:Vector2,inner:float,outer:float,c:Color) -> void:
	for side in [-1,1]:
		draw_line(p+Vector2(inner*side,0),p+Vector2(outer*side,0),Color(c,0.55),1,true)
		_star(p+Vector2((inner-8)*side,0),4,c)
		_star(p+Vector2((outer+6)*side,0),2.7,c)

func _background() -> void:
	draw_rect(Rect2(0,0,960,540),INK)
	var split:=_page in ["home","name","invite","connecting"]
	for i in 2:
		var x0:=0 if i==0 else 570
		var x1:=390 if i==0 else 960
		var pts:=PackedVector2Array([Vector2(x0,0),Vector2(570 if i==0 else 960,0),Vector2(x1,540),Vector2(0 if i==0 else 390,540)])
		var tex:Texture2D=VIEWS[i if split else clampi(game.map_id,0,3)]
		var uv:=PackedVector2Array()
		for p in pts:uv.append(Vector2(p.x/1080.0+0.06,p.y/540.0))
		draw_colored_polygon(pts,Color.WHITE,uv,tex)
		if split:draw_colored_polygon(pts,Color("9d3e7150") if i==0 else Color("23265842"))
	# 深色剪纸渐变落在文字下，保留中间的两片山影。
	for band in [[0,100,"21152ef8","311831b2"],[100,201,"311831b2","39182e28"],[201,289,"39182e28","2c172fe9"],[289,540,"2c172fe9","23152bfa"]]:
		var a:=Color(band[2])
		var b:=Color(band[3])
		draw_polygon(PackedVector2Array([Vector2(0,band[0]),Vector2(960,band[0]),Vector2(960,band[1]),Vector2(0,band[1])]),PackedColorArray([a,a,b,b]))
	# 浮星不穿过标题。房间中不遮住地图的特征建筑。
	if split:
		var a:=Vector2(570,0)
		var b:=Vector2(390,540)
		draw_line(a.lerp(b,0.19),a.lerp(b,0.5),Color(GOLD,0.38),0.9,true)
		for pos in [a.lerp(b,0.19),a.lerp(b,0.5)]:_star(pos,3.1,GOLD)
	for j in 49:
		var p:=Vector2(fposmod(j*293.71+7*sin(_t+j),954)+3,32+fposmod(j*119.3+sin(j)*12-_t*3,236))
		if p.y<111.0 and (p.x<153.0 or (p.x>209 and p.x<751)):continue
		var c:=Color(LIGHT,0.54+0.40*sin(j*2.32+_t*1.75))
		if j%4==0:_star(p,3.4,c)
		else:draw_circle(p,1,c,true,-1,true)
	_halo(_moth.position,126,Color("ffdeab95"))
	_halo(_bat.position,131,Color("d5c5ffbf"))

func _head(title:String) -> void:
	_arrow(Vector2(35,41),-1,"back")
	_text("返回   Esc",96,41,16,GOLD if _hover=="back" else LIGHT)
	var half:=FONT.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,34).x*0.5
	_rule(Vector2(480,43),half+27,half+91,GOLD)
	_text(title,480,42,34)

func _footer(default_hint:String)->void:
	var message:String=_msg if _msg_left>0 else game.notice
	var body:=message if message!="" else default_hint
	_text(body,480,501,15,GOLD if message!="" else QUIET,880)

func _duel() -> void:
	var p:=Vector2(480,194)
	draw_line(p-Vector2(0,73),p+Vector2(0,73),Color(GOLD,0.55),1,true)
	for side in [-1,1]:_star(p+Vector2(0,73*side),5,GOLD)
	draw_circle(p,44,Color("411d39"),true,-1,true)
	draw_arc(p,44,0,TAU,96,GOLD,1.2,true)
	draw_arc(p,39,0,TAU,96,Color(GOLD,0.46),0.8,true)
	for side in [-1,1]:
		draw_set_transform(p,0,Vector2(side,1))
		draw_arc(Vector2.ZERO,51,-0.56,0.78,32,Color(GOLD,0.86),0.9,true)
		for i in 4:
			var angle:=0.57-0.22*i
			var pt:=Vector2.from_angle(angle)*51
			var tip:=Vector2.from_angle(angle-0.135)*59
			var mid:=pt.lerp(tip,0.45)
			var v:=(tip-pt).normalized().orthogonal()*1.9
			draw_colored_polygon(PackedVector2Array([pt,mid+v,tip,mid-v]),GOLD)
		_star(Vector2.from_angle(-0.62)*51,3.5,LIGHT)
	draw_set_transform(Vector2.ZERO)
	for i in 4:_star(p+Vector2.from_angle(PI/2*i)*44,5.2,LIGHT)
	_text("VS",480,193,30,GOLD)

func _dots(x:float,y:float) -> void:
	for j in 3:
		_star(Vector2(x+(j-1)*24,y),4.2+2*sin(_t*4-j*1.4),GOLD)

func _peer_row(data:Dictionary,i:int) -> void:
	var id:="peer:"+str(data.id)
	var open:bool=data.status=="open"
	var busy:bool=data.status=="busy"
	var tone:=GOLD if open else QUIET if busy else MINT
	var box:=_row(i)
	var y:=box.get_center().y
	if i!=0:draw_line(Vector2(245,y-25),Vector2(715,y-25),Color(GOLD,0.18),1,true)
	if id==_hover or (_hover=="" and _choice==id):
		_plate(box.grow(-1),Color("663859"),Color(GOLD,0.7),9)
	if not busy:_halo(Vector2(252,y),23,Color(tone,0.40))
	_star(Vector2(252,y),6,tone)
	_text(data.label,362,y,18,QUIET if busy else LIGHT,184)
	_text("#"+str(data.short),489,y,14,QUIET,53)
	if busy:_text("忙碌中",669,y,15,QUIET)
	else:
		_text(game.maps[clampi(data.map,0,3)] if open else "空闲",571,y,16,tone)
		_btn(id,Rect2(624,y-16,90,32),"加入" if open else "邀请",true,true)

func _home() -> void:
	_head("双 人 联 机")
	_text("我",285,93,16,GOLD)
	_star(Vector2(309,93),3.9,GOLD)
	_text(game.profile_name,424,93,20,LIGHT,211)
	_text("#"+game.local_short,571,93,15,QUIET,62)
	_btn("rename",RENAME,"改名",true,true)
	_plate(Rect2(207,118,546,287),Color("2f1835ed"),Color("ebc78abf"),22)
	_text("附近玩家",285,142,18,GOLD)
	_text(str(_peers.size()),344,142,17,GOLD)
	draw_line(Vector2(372,143),Vector2(620,143),Color(GOLD,0.40),1,true)
	_star(Vector2(372,143),4.6,GOLD)
	_btn("refresh",REFRESH,"搜索中" if _refresh_age<0.8 else "刷新",true,true)
	if _peers.is_empty():
		_dots(480,219)
		_text("正在寻找附近的玩家",480,261,21,LIGHT)
		_text("请双方使用相同版本，在同一局域网进入大厅",480,300,16,QUIET)
		if _wait_time>=7.0:
			_text("仍未找到？请检查防火墙与热点设备隔离",480,365,15,GOLD)
		else:_text("可以先建房，等朋友加入",480,365,15,GOLD)
	else:
		for i in STEPS:
			var k:=_sheet*STEPS+i
			if k>=_peers.size():break
			_peer_row(_peers[k],i)
		if _pages()>1:
			_arrow(PREVIOUS.get_center(),-1,"prev")
			_arrow(NEXT.get_center(),1,"next")
			_text("%d / %d"%[_sheet+1,_pages()],480,381,15,GOLD)
		else:_text("点击玩家名，发出邀请或加入房间",480,381,15,QUIET)
	for i in 2:
		var x:=107 if i==0 else 853
		_text("绒 灯" if i==0 else "蝙 蝠",x,310,21)
		_rule(Vector2(x,311),44,66,ROSE if i==0 else SKY)
		_text("收集 10 缕回声" if i==0 else "命中 3 次或守满 90 秒",x,351,15,ROSE if i==0 else SKY,185)
	_btn("host",HOST,"创建房间")
	var turn:="← →  翻页    ·    " if _pages()>1 else ""
	_footer("↑ ↓  选择    ·    "+turn+"Enter  确认    ·    F2  改名    ·    F5  刷新    ·    Esc  返回")

func _center() -> void:
	var naming:=_page=="name"
	var invite:=_page=="invite"
	var first:bool=game.profile_name.is_empty()
	_head(("取 个 名 字" if first else "修 改 昵 称") if naming else "对 战 邀 请" if invite else "正 在 连 接")
	_plate(Rect2(246,123,468,308),Color("321935ef"),Color("efcf9dc0"),25)
	_rule(Vector2(480,167),111,166,GOLD)
	if naming:
		_text("你的玩家名",480,166,21)
		_plate(Rect2(318,202,324,54),LIGHT,GOLD)
		_text("1 至 10 个字符，至少含一个汉字、字母或数字",480,282,16,QUIET)
		_text("昵称会显示给局域网中的其他玩家",480,307,14,QUIET)
		_btn("save",SUBMIT,"进入大厅" if first else "保存昵称")
		_footer("Enter  确认    ·    Esc  返回")
	else:
		_text("收到邀请" if invite else "正在加入房间",480,166,20)
		_text(game.target_name,480,215,28,GOLD,357)
		_text("#"+game.target_short(),480,246,15,QUIET)
		if invite:
			_text("邀请你一起对战",480,282,18)
			_text("邀请将在 %d 秒后失效"%game.invite_remaining(),480,309,14,QUIET)
			_btn("decline",DECLINE,"婉拒")
			_btn("accept",ACCEPT,"接受")
			_footer("← →  选择    ·    Enter  确认    ·    Esc  婉拒")
		else:
			_dots(480,290)
			_btn("cancel",SUBMIT,"取消连接")
			_footer("Esc  取消连接")

func _identity(i:int) -> void:
	var mine:bool=game.am_moth()==(i==0)
	var host:bool=game.host_moth==(i==0)
	var role:="绒灯" if i==0 else "蝙蝠"
	var x:=260 if i==0 else 700
	var tint:=ROSE if i==0 else SKY
	var ready:bool=game.local_ready if mine else game.other_ready
	var status:="已准备" if ready else "未准备"
	if host:status="可选地图和角色" if mine else "正在等你准备" if not game.local_ready else "等待房主开始"
	var label:String=game.name_for(i==0)
	if not mine and not game.connected:
		label="等待加入" if game.target_name=="" else game.target_name
		status="等待回应  #"+game.target_short() if game.target_name!="" else "房间已开放"
	_text(label,x,285,22,LIGHT,298)
	_text(role+" · "+("房主" if host else "客人")+("（你）" if mine else "")+"  /  "+status,x,319,16,MINT if ready and not host else tint,375)
	_text("收集 10 缕回声，避开变红的蝙蝠" if i==0 else "命中 3 次或守满 90 秒",x,348,16)
	_text("A、D 移动   空格二段跳   Shift 滑翔   左键肘击   右键道具" if i==0 else "WASD 飞行   左键蓄力冲撞   拾取赤焰晶后触碰扣血",x,372,14,QUIET,406)

func _room() -> void:
	_head("对 战 房 间")
	var heading:="每局 90 秒    ·    客人准备后由房主开始"
	if not game.connected:
		heading="等待对方接受邀请    ·    剩余 %d 秒"%game.invite_remaining() if game.target_name!="" else "房间已开放，朋友可在大厅点击你的名字加入"
	_text(heading,480,90,17,GOLD)
	_duel()
	for i in 2:_identity(i)
	if game.hosting:_btn("swap",SWAP,"交换角色",true,true)
	_rule(Vector2(480,390),18,358,GOLD)
	_star(Vector2(480,390),5.1,GOLD)
	var map_center:=Vector2(326,439)
	_text(game.maps[game.map_id],326,438,23,LIGHT,150)
	if game.hosting:
		_arrow(MAP_PREV.get_center(),-1,"prev")
		_arrow(MAP_NEXT.get_center(),1,"next")
	else:_rule(map_center,64,96,GOLD)
	var action:="取消准备" if game.local_ready else "准备"
	if game.hosting:
		action="开始对战" if _can_start() else "等待准备" if game.connected else "等待加入"
	_btn("start",ACTION,action,_can_start())
	_footer("← →  选图      R  交换角色      Enter  开始" if game.hosting else "房主更换地图或角色后，请重新按 Enter 准备")

func _result() -> void:
	var winner:=int(game.state.get("winner",0))
	var won:bool=(winner==0)==game.am_moth()
	_head("获 得 胜 利" if won else "惜 败 一 局")
	var remaining:=maxf(0.0,float(game.state.get("time",0.0)))
	var hits:=int(game.state.get("hits",0))
	var count:=int(game.state.get("echoes",0))
	var reason:="绒灯收齐回声" if winner==0 else "蝙蝠击中绒灯三次" if hits>=3 else "时间已到，蝙蝠守住了灯塔"
	if winner==1 and hits>=3 and game.state.get("fx",0)==13:reason="赤焰触碰，绒灯失去了最后一颗心"
	_text(reason,480,88,18,GOLD)
	_duel()
	for i in 2:
		var x:=260 if i==0 else 700
		var nameplate:="绒灯" if i==0 else "蝙蝠"
		if (i==0)==game.am_moth():nameplate+="（你）"
		_text(game.name_for(i==0),x,288,22,GOLD if winner==i else LIGHT,304)
		_text(nameplate,x,321,16,ROSE if i==0 else SKY)
		_rule(Vector2(x,321),70,117,GOLD if winner==i else QUIET)
		_text("回声   %d / 10"%count if i==0 else "命中   %d / 3"%hits,x,349,19)
	_text("%s    ·    用时 %d 秒"%[game.maps[game.map_id],clampi(ceili(90-remaining),0,90)],480,377,18,GOLD)
	_btn("again",LEFT,"返回房间")
	_btn("leave",ACTION,"离开房间")
	_footer("可返回原房间，再次选择地图与角色")

func _draw() -> void:
	if _page not in PAGES:return
	_background()
	match _page:
		"home":_home()
		"name","invite","connecting":_center()
		"room":_room()
		"result":_result()
