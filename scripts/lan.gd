extends Node2D
## 一台机器作房主，一台加入。场景拥有连接，离开场景后不会影响单人模式。
const ARENA := preload("res://scripts/lan_arena.gd")
const DUEL := preload("res://scripts/lan_duel.gd")
const PROTOCOL := 3
const Beacon := preload("res://scripts/lan_beacon.gd")
const TX_INTERVAL := 1.0/60.0
var maps:Array=ARENA.NAMES
var arena:=ARENA.new()
var lobby:=preload("res://scripts/lan_lobby.gd").new()
var view:=preload("res://scripts/lan_view.gd").new()
var score:=preload("res://scripts/lan_score.gd").new()
var page:="home"
var port:=38627
var hosting:=false
var connected:=false
var host_moth:=true
var map_id:=0
var profile_name:=""
var local_short:=""
var other_name:=""
var target_name:=""
var _finder:=Beacon.new()
var _target_id:=""
var _ticket:=""
var _ignored:=""
var _routes:Array=[]
var _repeat:=0.0
var _invite_left:=0.0
var notice:=""
var local_ready:=false
var other_ready:=false
var state:Dictionary={}
var confirm_leave:=false
var pointer:=Vector2(480,270)
var _net:ENetMultiplayerPeer
var _guest:=0
var _guest_hat:=0
var _wait:=0.0
var _duel
var _round:=0
var _sent:=0
var _last:=0
var _timer:=0.0
var _remote_age:=0.0
var _remote_returned:=false
var _revision:=0
var _hands:=false

class Controls:
	var axis:=Vector2.ZERO
	var aim:=Vector2(480,270)
	var bits:=0
	var events:=[0,0,0,0]
	var seen:=[0,0,0,0]
	func clear() -> void:
		axis=Vector2.ZERO
		bits=0
		seen=events.duplicate()
	func consume() -> Dictionary:
		var command:={"move":axis,"aim":aim,"jump_hold":bool(bits&1),"held":bool(bits&2),"glide":bool(bits&4),
			"jumps":clampi(events[0]-seen[0],0,2),"attack":events[1]>seen[1],
			"release":events[2]>seen[2],"use":events[3]>seen[3]}
		seen=events.duplicate()
		return command

var _mine:=Controls.new()
var _theirs:=Controls.new()

func _ready() -> void:
	profile_name=Beacon.load_name()
	local_short=_finder.uid.left(4).to_upper()
	add_child(arena)
	add_child(view)
	add_child(score)
	add_child(lobby)
	_finder.direct.connect(_contact)
	_finder.departed.connect(_gone)
	multiplayer.peer_connected.connect(_peer_arrived)
	multiplayer.peer_disconnected.connect(_peer_gone)
	multiplayer.connected_to_server.connect(_welcome)
	multiplayer.connection_failed.connect(_failed)
	multiplayer.server_disconnected.connect(_disconnected)
	if profile_name.is_empty():_page("name")
	else:_home()

func _page(next:String,msg:="") -> void:
	page=next
	notice=msg
	confirm_leave=false
	if page!="match": _hands=false
	arena.visible=page=="match"
	view.visible=arena.visible
	score.visible=arena.visible
	lobby.visible=not arena.visible
	lobby.queue_redraw()
	if page=="result": view.end_round()
	_advertise()

func _advertise()->void:
	var available:=hosting and not connected and page=="room" and _target_id.is_empty()
	_finder.presence("idle" if page=="home" else "open" if available else "busy",map_id,_ticket)

func am_moth() -> bool:return hosting==host_moth

func name_for(moth:bool)->String:
	return profile_name if am_moth()==moth else other_name

func target_short()->String:
	return _target_id.left(4).to_upper()

func invite_remaining()->int:
	return maxi(0,ceili(_invite_left))

func nearby()->Array:
	return _finder.peers()

func edit_name()->void:
	if page!="home":return
	_finder.stop()
	_page("name")

func save_name(value:String)->void:
	if page!="name":return
	var nick:=value.strip_edges()
	if not Beacon.valid_name(nick) or value.contains("\n") or value.contains("\r"):
		notice="请输入 1 至 10 个字符，至少含一个汉字、字母或数字"
		return
	profile_name=nick
	var saved:=Beacon.store_name(nick)
	_home("" if saved else "本机无法保存昵称，本次进入仍然有效")

func refresh()->void:
	if page!="home":return
	if not _finder.start(profile_name):
		notice="无法搜索，请关闭多余的游戏窗口后刷新"
		return
	notice=""
	_finder.refresh()

func _home(message:="")->void:
	_close()
	var ok:=_finder.start(profile_name)
	_page("home",message if ok else "无法搜索，请关闭多余的游戏窗口后刷新")
	if ok:_finder.refresh()

func _exit_tree() -> void:
	_cancel()
	_finder.stop()
	_close()

func _detach()->void:
	_wait=0.0
	if _net:
		var last:=_net
		_net=null
		if multiplayer.multiplayer_peer==last:
			multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()
		last.close()

func _close() -> void:
	connected=false
	local_ready=false
	other_ready=false
	_guest=0
	_guest_hat=0
	hosting=false
	_remote_returned=false
	_invite_left=0
	_repeat=0
	_target_id=""
	target_name=""
	other_name=""
	_ticket=""
	_routes.clear()
	_detach()

func host_room() -> void:
	if page=="home":_host("","")

func choose_peer(id:String)->void:
	if page!="home":return
	var rec:=_finder.info(id)
	if rec.is_empty():
		notice="对方已离开大厅"
		return
	if rec.status=="idle":_host(id,rec.label)
	elif rec.status=="open":_join(id,rec.label,rec.key)
	else:notice="对方暂时忙碌，请稍后再试"

func _host(id:String,label:String)->void:
	_close()
	if not _finder.active():
		refresh()
		if not _finder.active():return
	_net=ENetMultiplayerPeer.new()
	if _net.create_server(port,1,3)!=OK:
		_home("这台电脑已有房间，请先关掉另一个房间，或让朋友建房")
		return
	hosting=true
	host_moth=true
	_ticket=Beacon.token()
	_target_id=id
	target_name=label
	multiplayer.multiplayer_peer=_net
	_page("room")
	if not id.is_empty():
		_invite_left=25.0
		_invite_again()

func _invite_again()->void:
	_finder.send_to("invite",_target_id,_ticket)
	_repeat=0.9

func _cancel()->void:
	if _target_id.is_empty() or connected:return
	if hosting:_finder.send_to("cancel",_target_id,_ticket)
	else:
		_ignored=_ticket
		_finder.send_to("decline",_target_id,_ticket)

func _contact(kind:String,id:String,key:String)->void:
	var who:=_finder.info(id)
	if connected or who.is_empty():return
	if kind=="invite":
		if key==_ignored:
			_finder.send_to("decline",id,key)
			return
		if hosting and id==_target_id and page=="room":
			# 两边同时发出邀请时，使用会话代号确定唯一房主。
			if _finder.uid>id:
				_close()
				_join(id,who.label,key)
			return
		if page!="home":
			if id!=_target_id:_finder.send_to("decline",id,key)
			return
		_target_id=id
		_ticket=key
		target_name=who.label
		_invite_left=25.0
		_page("invite")
	elif _target_id==id and key==_ticket:
		if kind=="decline" and hosting:_home("对方未接受邀请")
		elif kind=="cancel" and not hosting:_home("对方已取消邀请")

func _gone(id:String)->void:
	if id==_target_id and not connected and (page=="invite" or (hosting and page=="room")):
		_home("对方已离开大厅")

func accept_invite()->void:
	if page=="invite":_join(_target_id,target_name,_ticket)

func _join(id:String,label:String,key:String)->void:
	_close()
	_routes=_finder.paths(id)
	if _routes.is_empty() or not Beacon.valid_id(key):
		_home("这个房间已关闭，请刷新后重试")
		return
	_target_id=id
	_ticket=key
	target_name=label
	_page("connecting")
	_dial()

func _dial()->void:
	_detach()
	while not _routes.is_empty():
		var ip:String=_routes.pop_front()
		if not Beacon.is_local(ip):continue
		_net=ENetMultiplayerPeer.new()
		if _net.create_client(ip,port,3)==OK:
			_wait=4.5 if _routes.is_empty() else 2.3
			multiplayer.multiplayer_peer=_net
			return
		_detach()
	_cancel()
	_home("未能进入房间，请让对方重新邀请，或检查游戏的网络权限")

func back() -> void:
	if page=="home" or (page=="name" and profile_name.is_empty()):
		get_tree().change_scene_to_file(GameInput.TITLE_PATH)
		return
	_cancel()
	_home()

func _failed() -> void:
	if page=="connecting":_dial()

func _disconnected() -> void:
	if not hosting and _net:
		if page=="connecting":_dial()
		else:_home("房间已关闭，已返回大厅")

func _peer_arrived(id:int) -> void:
	if not _net:return
	if hosting:
		var address:=Beacon.plain_ip(_net.get_peer(id).get_remote_address())
		if _guest!=0 or page!="room" or not Beacon.is_local(address):
			_net.disconnect_peer(id)
			return
		_guest=id
		_wait=5.0
	_net.get_peer(id).set_timeout(5,1600,5400)

func _peer_gone(id:int) -> void:
	if not hosting or _guest!=id:return
	_guest=0
	_wait=0.0
	if not connected:return
	_guest_hat=0
	local_ready=false
	other_ready=false
	_remote_returned=false
	connected=false
	other_name=""
	_ticket=Beacon.token()
	_page("room","对方已离开，可等待新伙伴加入")

func _welcome() -> void:
	if not hosting and page=="connecting":
		hello.rpc_id(1,PROTOCOL,GameInput.hat,profile_name,_finder.uid,_target_id,_ticket)

@rpc("any_peer","call_remote","reliable",0)
func hello(version:int,hat:int,nick:String,client:String,server:String,key:String) -> void:
	if not hosting or multiplayer.get_remote_sender_id()!=_guest or page!="room" or connected:return
	if version!=PROTOCOL or not Beacon.valid_name(nick) or not Beacon.valid_id(client) or server!=_finder.uid or key!=_ticket or (_target_id!="" and client!=_target_id):
		_net.disconnect_peer(_guest)
		return
	_guest_hat=clampi(hat,0,8)
	_wait=0.0
	connected=true
	_invite_left=0
	target_name=""
	_target_id=""
	other_name=nick
	_remote_returned=true
	_revision+=1
	notice=""
	_advertise()
	_publish()

func _publish() -> void:
	if hosting and connected:
		room_update.rpc_id(_guest,map_id,host_moth,other_ready,_revision,profile_name,_finder.uid,_ticket)

@rpc("authority","call_remote","reliable",0)
func room_update(idx:int,moth:bool,ready_flag:bool,revision:int,nick:String,server:String,key:String) -> void:
	if hosting or page not in ["connecting","room"] or not Beacon.valid_name(nick) or server!=_target_id or key!=_ticket:return
	map_id=clampi(idx,0,maps.size()-1)
	host_moth=moth
	_revision=revision
	connected=true
	target_name=""
	other_name=nick
	_wait=0.0
	local_ready=ready_flag
	other_ready=false
	_page("room")

func _setup_changed() -> void:
	_advertise()
	_revision+=1
	other_ready=false
	notice=""
	_publish()

func change_map(delta:int) -> void:
	if not hosting or page!="room":return
	map_id=posmod(map_id+delta,maps.size())
	_setup_changed()

func swap_roles() -> void:
	if not hosting or page!="room":return
	host_moth=not host_moth
	_setup_changed()

func ready_up() -> void:
	if page!="room":return
	if not connected:
		notice="等另一位玩家加入后再开始"
		return
	if not hosting:
		guest_ready.rpc_id(1,not local_ready,_revision)
	elif other_ready and _remote_returned:
		_start()
	else: notice="等待对方准备"

@rpc("any_peer","call_remote","reliable",0)
func guest_ready(flag:bool,revision:int) -> void:
	if not hosting or not connected or multiplayer.get_remote_sender_id()!=_guest or page not in ["room","result"]:return
	if revision==_revision and _remote_returned:
		other_ready=flag
		notice=""
	_publish()

func rematch() -> void:
	if page!="result" or not connected:return
	local_ready=false
	_page("room")
	if hosting: _publish()
	else: returned.rpc_id(1)

@rpc("any_peer","call_remote","reliable",0)
func returned() -> void:
	if hosting and connected and multiplayer.get_remote_sender_id()==_guest and page in ["room","result"]:
		_remote_returned=true
		_publish()

func _start() -> void:
	_round+=1
	arena.setup(map_id)
	_duel=DUEL.new()
	state=_duel.begin(arena.ledges,arena.spots,GameInput.hat if host_moth else _guest_hat)
	kickoff.rpc_id(_guest,_round,map_id,host_moth,DUEL.encode(state))
	_play()

func _play() -> void:
	_mine=Controls.new()
	_theirs=Controls.new()
	_hands=false
	_sent=0
	_last=0
	_timer=0.0
	_remote_age=0.0
	local_ready=false
	other_ready=false
	_remote_returned=false
	_page("match")
	view.begin_round()

@rpc("authority","call_remote","reliable",0)
func kickoff(id:int,idx:int,moth:bool,data:PackedFloat32Array) -> void:
	if hosting or not connected or page!="room" or idx<0 or idx>=maps.size():return
	var snapshot:=DUEL.decode(data)
	if snapshot.is_empty():return
	_round=id
	map_id=idx
	host_moth=moth
	state=snapshot
	arena.setup(map_id)
	_play()

@rpc("authority","call_remote","unreliable_ordered",1)
func snapshot(id:int,seq:int,data:PackedFloat32Array) -> void:
	if hosting or id!=_round or page!="match" or seq<=_last:return
	var frame:=DUEL.decode(data)
	if not frame.is_empty():
		state=frame
		_last=seq
		_remote_age=0.0

@rpc("any_peer","call_remote","unreliable_ordered",1)
func commands(id:int,seq:int,axis:Vector2,aim:Vector2,bits:int,events:PackedInt32Array) -> void:
	if not hosting or multiplayer.get_remote_sender_id()!=_guest or page!="match" or id!=_round or seq<=_last:return
	if events.size()!=4 or not axis.is_finite() or not aim.is_finite():return
	_theirs.axis=axis.limit_length()
	_theirs.aim=aim.clamp(Vector2.ZERO,Vector2(960,540))
	_theirs.bits=bits&7
	for j in 4:
		_theirs.events[j]=maxi(_theirs.events[j],events[j])
	_last=seq
	_remote_age=0.0

@rpc("authority","call_remote","reliable",0)
func finish(id:int,data:PackedFloat32Array) -> void:
	if hosting or id!=_round or page!="match":return
	var frame:=DUEL.decode(data)
	if frame.is_empty():return
	state=frame
	_page("result")

func _input(e:InputEvent) -> void:
	if page!="match":return
	if e is InputEventMouse: pointer=e.position
	if e.is_action_pressed("ui_cancel",false):
		confirm_leave=not confirm_leave
		_hands=false
		_mine.clear()
		get_viewport().set_input_as_handled()
		return
	if confirm_leave:
		if e.is_action_pressed("ui_accept",false):
			back()
		elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed:
			if Rect2(485,269,130,45).has_point(e.position): back()
			elif Rect2(345,269,130,45).has_point(e.position): confirm_leave=false
		get_viewport().set_input_as_handled()
		return
	if state.countdown>0:return
	if e.is_action_pressed("jump",false): _mine.events[0]+=1
	if e is InputEventKey and e.pressed and not e.echo and (e.physical_keycode==KEY_E or e.keycode==KEY_E):
		_mine.events[3]+=1
	if e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_LEFT:
			_hands=e.pressed
			_mine.events[1 if e.pressed else 2]+=1
		if e.button_index==MOUSE_BUTTON_RIGHT and e.pressed: _mine.events[3]+=1

func _notification(what:int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT: _hands=false

func _process(dt:float) -> void:
	_finder.poll(dt)
	if _invite_left>0.0 and not connected:
		_invite_left-=dt
		_repeat-=dt
		if _invite_left<=0.0:
			_cancel()
			_home("邀请已过期，可以再次邀请")
			return
		if hosting and _repeat<=0.0:_invite_again()
	if _wait>0:
		_wait=maxf(0,_wait-dt)
		if _wait<=0:
			if hosting and _guest!=0 and not connected:
				_net.disconnect_peer(_guest)
			elif page=="connecting": _failed()

func _physics_process(dt:float) -> void:
	if page!="match" or not connected:return
	_timer+=dt
	_remote_age+=dt
	if confirm_leave:
		_mine.clear()
	else:
		var dx:=Input.get_axis("move_left","move_right")
		var dy:=float(Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S))-float(Input.is_action_pressed("ui_up") or Input.is_physical_key_pressed(KEY_W))
		_mine.axis=Vector2(dx,0.0 if am_moth() else dy).limit_length()
		_mine.aim=pointer
		_mine.bits=int(Input.is_action_pressed("jump"))+2*int(_hands)+4*int(Input.is_action_pressed("glide"))
	var send:=_timer>=TX_INTERVAL-0.000001
	if send:
		_timer-=TX_INTERVAL
		_sent+=1
	if not hosting:
		if send:
			commands.rpc_id(1,_round,_sent,_mine.axis,_mine.aim,_mine.bits,PackedInt32Array(_mine.events))
		return
	if _remote_age>0.35:_theirs.clear()
	var a:=_mine.consume()
	var b:=_theirs.consume()
	_duel.step(state,dt,a if host_moth else b,b if host_moth else a)
	if state.winner>=0:
		finish.rpc_id(_guest,_round,DUEL.encode(state))
		_page("result")
	elif send:
		snapshot.rpc_id(_guest,_round,_sent,DUEL.encode(state))
