extends RefCounted
## 只接收本游戏的短报文。连接地址取自实际收到的 UDP 包，不接收对方填写的主机地址。
signal direct(kind:String,peer:String,key:String)
signal departed(peer:String)

const FIRST := 38628
const LAST := 38631
const PROTOCOL := "RGL3"
const PERIOD := 1.0
const LIFETIME := 4.6
const PROFILE := "user://lan_profile.cfg"
const MAX_PEERS := 64
var uid := token()
var _socket:=PacketPeerUDP.new()
var _links:Dictionary={}
var _records:Dictionary={}
var _time:=0.0
var _next:=0.0
var _check:=0.0
var _last_probe:=-5.0
var _seq:=0
var _name:=""
var _status:="idle"
var _map:=0
var _key:=""
var _channel:=0

static func token()->String:
	return Crypto.new().generate_random_bytes(8).hex_encode()

static func valid_id(value:String)->bool:
	return value.length()==16 and value.is_valid_hex_number(false) and not value.begins_with("-") and not value.begins_with("+")

static func valid_name(value:String)->bool:
	if value.length()<1 or value.length()>10 or value.strip_edges()!=value:return false
	var letters:=false
	for j in value.length():
		var n:=value.unicode_at(j)
		if (n>=48 and n<=57) or (n>=65 and n<=90) or (n>=97 and n<=122) or (n>=0x3400 and n<=0x9fff):
			letters=true
		elif n not in [32,45,95,183]:return false
	return letters

static func load_name()->String:
	var c:=ConfigFile.new()
	if c.load(PROFILE)!=OK:return ""
	var value=str(c.get_value("lan","nickname",""))
	return value if valid_name(value) else ""

static func store_name(value:String)->bool:
	if not valid_name(value):return false
	var c:=ConfigFile.new()
	c.set_value("lan","nickname",value)
	return c.save(PROFILE)==OK

static func is_local(addr:String)->bool:
	if not addr.is_valid_ip_address() or addr.contains(":"):return false
	var a:=addr.split(".")
	if a.size()!=4:return false
	return a[0] in ["10","127"] or (a[0]=="172" and int(a[1]) in range(16,32)) or addr.begins_with("192.168.") or addr.begins_with("169.254.") or (a[0]=="100" and int(a[1]) in range(64,128))

static func plain_ip(addr:String)->String:
	return addr.trim_prefix("::ffff:")

func active()->bool:
	return _channel>0 and _socket.is_bound()

func start(label:String)->bool:
	if not valid_name(label):return false
	_name=label
	if active():return true
	for channel in range(FIRST,LAST+1):
		if _socket.bind(channel,"0.0.0.0",65536)==OK:
			_channel=channel
			_socket.set_broadcast_enabled(true)
			_rescan()
			_last_probe=-5.0
			return true
	return false

func _rescan()->void:
	# 每个私网接口单独广播，切换热点后及时移除旧网卡。只探测游戏，绝不轮询网段。
	var current:=IP.get_local_addresses()
	for addr in _links.keys():
		if not current.has(addr):
			_links[addr].close()
			_links.erase(addr)
	for addr in current:
		if _links.has(addr) or not is_local(addr) or addr.begins_with("127.") or addr.begins_with("169.254."):continue
		if _links.size()>=12:break
		var link:=PacketPeerUDP.new()
		if link.bind(0,addr)==OK:
			link.set_broadcast_enabled(true)
			_links[addr]=link
	_check=_time+4.0

func stop()->void:
	if active():
		_announce("bye")
		_socket.close()
	_channel=0
	for link in _links.values():link.close()
	_links.clear()
	_records.clear()
	_name=""

func _packet(kind:String,to:String,key:String)->PackedByteArray:
	_seq+=1
	var packed_name:=""
	for i in _name.length():packed_name+="%04x"%_name.unicode_at(i)
	var fields:=PackedStringArray([PROTOCOL,kind,uid,str(_channel),packed_name,
		_status,str(_map),key,to,str(_seq)])
	return "|".join(fields).to_ascii_buffer()

func _send(sock:PacketPeerUDP,ip:String,channel:int,bytes:PackedByteArray)->void:
	if sock.set_dest_address(ip,channel)==OK:sock.put_packet(bytes)

func _announce(kind:String)->void:
	var payload:=_packet(kind,"",_key)
	for dest in range(FIRST,LAST+1):
		_send(_socket,"255.255.255.255",dest,payload)
		for link in _links.values():_send(link,"255.255.255.255",dest,payload)
		if dest!=_channel:_send(_socket,"127.0.0.1",dest,payload)
	_next=_time+PERIOD+randf_range(-0.12,0.12)

func refresh()->void:
	if not active() or _time-_last_probe<0.30:return
	_last_probe=_time
	_rescan()
	_announce("find")

func presence(status:String,which:int,key:String)->void:
	if not active():return
	var was:=_status+"."+str(_map)+"."+_key
	_status=status
	_map=which
	_key=key if status=="open" else ""
	if was!=_status+"."+str(_map)+"."+_key:_announce("here")

func peers()->Array:
	var rows:=[]
	for id in _records:
		var rec:Dictionary=_records[id]
		rows.append({"id":id,"short":id.left(4).to_upper(),"label":rec.label,"status":rec.status,"map":rec.map})
	rows.sort_custom(func(a,b):
		if a.status!=b.status:return ["open","idle","busy"].find(a.status)<["open","idle","busy"].find(b.status)
		if a.label==b.label:return a.id<b.id
		return a.label<b.label)
	return rows

func info(id:String)->Dictionary:
	return _records.get(id,{})

func paths(id:String)->Array:
	var entry:=info(id)
	if entry.is_empty():return []
	var routes:Dictionary=entry.routes
	var result:=routes.keys()
	# 同机双开走回环。跨设备优先使用收到正常私网回应的地址。
	result.sort_custom(func(a,b):
		var pa=_weight(a)
		var pb=_weight(b)
		if pa!=pb:return pa>pb
		return routes[a]>routes[b])
	return result

func _weight(ip:String)->int:
	if ip.begins_with("127."):return 3
	if ip.begins_with("169.254."):return 0
	return 2

func send_to(kind:String,id:String,key:String)->void:
	if not active() or not _records.has(id):return
	var data:=_packet(kind,id,key)
	for ip in paths(id):
		_send(_socket,ip,int(_records[id].port),data)

func poll(delta:float)->void:
	if not active():return
	_time+=delta
	if _time>=_check:_rescan()
	if _time>=_next:_announce("here")
	# 限制每帧处理的数量，恶意或损坏的报文不影响对战。
	for i in mini(48,_socket.get_available_packet_count()):
		if not active():return
		var data:=_socket.get_packet()
		var addr:=plain_ip(_socket.get_packet_ip())
		if data.size()<35 or data.size()>220 or not is_local(addr):continue
		_read(data,addr)
	for id in _records.keys():
		var routes:Dictionary=_records[id].routes
		for ip in routes.keys():
			if _time-routes[ip]>LIFETIME:routes.erase(ip)
		if routes.is_empty():
			_records.erase(id)
			departed.emit(id)

func _read(data:PackedByteArray,addr:String)->void:
	if data[0]!=82 or data[1]!=71:return
	for byte in data:
		if byte<32 or byte>126:return
	var cells:=data.get_string_from_ascii().split("|",true,10)
	if cells.size()!=10 or cells[0]!=PROTOCOL:return
	var kind:=cells[1]
	var id:=cells[2]
	if id==uid or not valid_id(id):return
	if kind not in ["here","find","bye","invite","decline","cancel"]:return
	var dst:=cells[8]
	if dst!="" and dst!=uid:return
	if kind in ["invite","decline","cancel"] and dst!=uid:return
	var port:=int(cells[3])
	if port<FIRST or port>LAST:return
	var status:=cells[5]
	var key:=cells[7]
	if status not in ["idle","open","busy"] or cells[6] not in ["0","1","2","3"]:return
	if (key!="" or status=="open" or kind in ["invite","decline","cancel"]) and not valid_id(key):return
	var nick_hex:=cells[4]
	# 昵称为固定四位十六进制的 Unicode 字符，过滤控制符和非法编码。
	if nick_hex.length()<4 or nick_hex.length()>40 or nick_hex.length()%4!=0:return
	var label:=""
	for i in range(0,nick_hex.length(),4):
		var chunk:=nick_hex.substr(i,4)
		if not chunk.is_valid_hex_number(false) or chunk[0] in ["-","+"]:return
		var n:=chunk.hex_to_int()
		if n<32 or n>0x9fff:return
		label+=String.chr(n)
	if not valid_name(label) or not cells[9].is_valid_int() or cells[9].length()>10:return
	var seq:=int(cells[9])
	if seq<1:return
	var entry:=info(id)
	if entry.is_empty():
		if kind=="bye" or _records.size()>=MAX_PEERS:return
		entry={"routes":{},"seq":0,"last_reply":-5.0}
		_records[id]=entry
	if seq<entry.seq:return
	if entry.routes.has(addr) or entry.routes.size()<8:entry.routes[addr]=_time
	if seq==entry.seq:return
	if kind=="bye":
		_records.erase(id)
		departed.emit(id)
		return
	entry.seq=seq
	entry.label=label
	entry.status=status
	entry.map=int(cells[6])
	entry.port=port
	entry.key=key if status=="open" else ""
	if kind=="find" and _time-entry.last_reply>0.35:
		entry.last_reply=_time
		_send(_socket,addr,port,_packet("here",id,_key))
	if kind in ["invite","decline","cancel"]:
		direct.emit(kind,id,key)
