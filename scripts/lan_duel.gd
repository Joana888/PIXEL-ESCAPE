extends RefCounted
## 房主唯一推进碰撞、计时、随机数和胜负。坐标为角色身体中心。
const ROUND := 90.0
const GOAL := 10
const LIVES := 3
const ELBOW := 95.0
const CHARGE := 0.82
const HALF := 19.0
const SPEED := 355.0
const DASH_CD := 1.85
const ELBOW_CD := 3.0
const RED_TIME := 5.0
const BAT_SCALE := 0.79
const BODY_SCALE := 0.055
const HIT_PROTECTION := 1.6
const WINGS := preload("res://scripts/wings.gd")
const ITEM_NAMES := ["空","冰冻枪","隐身衣","护身铃","疾风羽","紫晶","赤焰晶"]
const VECTORS := ["m","b","mv","bv","aim","face","ice","ice_v","a","c","loot","gem","fx_at","e_dir","line","origin","maim","ember"]
const NUMBERS := ["time","countdown","charge","dash","dash_cd","stun","freeze","invis","immune","elbow","elbow_cd","arm","shield","haste","fast","ice_left","hit","touch","glide","fx_age","item_left","gem_left","lock","burst","charge_on","energy","red","ember_left","beat","tilt"]
const INTS := ["echoes","hits","winner","item","kind","floor","flap","hat","fx","fx_no","m_dir","b_dir","jump_no","dash_no","shot_no","pickup_no","b_pick"]
var _ledges:Array[Vector3]
var _spots:Array[Vector2]
var _rng:=RandomNumberGenerator.new()
var _takeoff:=0.0
var _cut:=false
var _second:=false
var _buf:Array[float]=[]
var _clock:=0.0
var _respawn:=0.0
var _gem_respawn:=0.0
var _ember_respawn:=0.0
var _red_latched:=false
var _apart:=0.0
var _contact:=preload("res://scripts/bat_contact.gd").new()
var _bag:Array[int]=[]
var _mslow:=0.0
var _elbow_buf:=0.0
var _counter:=0.0
var _release_armed:=false

func begin(ledges:Array[Vector3],spots:Array[Vector2],hat:int)->Dictionary:
	_ledges=ledges
	_spots=spots
	_rng.randomize()
	var s:={}
	for k in VECTORS: s[k]=Vector2.ZERO
	for k in NUMBERS: s[k]=0.0
	for k in INTS: s[k]=0
	s.time=ROUND
	s.countdown=3.0
	s.m=Vector2(105,503-HALF)
	s.b=Vector2(831,206)
	s.aim=Vector2.LEFT
	s.maim=Vector2.RIGHT
	s.face=Vector2.LEFT
	s.m_dir=1
	s.b_dir=-1
	s.hat=clampi(hat,0,8)
	s.flap=1
	s.floor=1
	s.energy=1.0
	s.winner=-1
	s.fx_age=5.0
	s.a=_pick(s,Vector2(350,380),true)
	s.c=_pick(s,Vector2(640,210),true)
	_loot(s)
	_gem(s)
	_ember(s)
	return s

# 固定顺序的快照，首包携带完整角色与关卡信息，后续数据每帧不足 400 字节。
static func encode(s:Dictionary)->PackedFloat32Array:
	var out:=PackedFloat32Array()
	for k in VECTORS:
		out.append(s[k].x)
		out.append(s[k].y)
	for k in NUMBERS: out.append(s[k])
	for k in INTS: out.append(s[k])
	return out

static func decode(data:PackedFloat32Array)->Dictionary:
	if data.size()!=VECTORS.size()*2+NUMBERS.size()+INTS.size(): return {}
	var s:={}
	var i:=0
	for k in VECTORS:
		s[k]=Vector2(data[i],data[i+1])
		i+=2
	for k in NUMBERS:
		s[k]=data[i]
		i+=1
	for k in INTS:
		s[k]=roundi(data[i])
		i+=1
	return s

func _pick(s:Dictionary,near:=Vector2.ZERO,first:=false)->Vector2:
	var best:Vector2=_spots[0]
	var high:=-INF
	for pt in _spots:
		if pt==s.a or pt==s.c or pt==s.loot or pt==s.gem or pt==s.ember: continue
		var d:=minf(minf(pt.distance_to(s.a),pt.distance_to(s.c)),minf(pt.distance_to(s.loot),pt.distance_to(s.gem)))
		if s.ember!=Vector2.ZERO:d=minf(d,pt.distance_to(s.ember))
		var score:=_rng.randf()*190.0+minf(140,d)
		if d<103: score-=450
		if first:
			score-=pt.distance_to(near)*1.1
		elif near==Vector2.ZERO:
			if pt.distance_to(s.m)<145 or pt.distance_to(s.b)<75: score-=360
		else:
			score+=minf(pt.distance_to(near),475.0)*0.55
			if pt.distance_to(near)<290: score-=420
		if score>high:
			best=pt
			high=score
	return best

func _loot(s:Dictionary)->void:
	# 每轮四种道具随机各出现一次，再重新洗牌。
	if _bag.is_empty():
		_bag.assign([1,2,3,4])
		for i in range(3,0,-1):
			var j:=_rng.randi_range(0,i)
			var old:=_bag[i]
			_bag[i]=_bag[j]
			_bag[j]=old
	s.loot=_pick(s)
	s.kind=_bag.pop_back()
	s.item_left=10.0

func _gem(s:Dictionary)->void:
	s.gem=_pick(s)
	s.gem_left=13.0

func _ember(s:Dictionary)->void:
	s.ember=_pick(s)
	s.ember_left=12.0

# 红晶有自己的刷新位，不替代紫晶或飞蛾的道具。按本帧实际飞行路径拾取。
func _red_item(s:Dictionary,dt:float,prior:Vector2)->void:
	if s.ember==Vector2.ZERO:
		_ember_respawn-=dt
		if _ember_respawn<=0:_ember(s)
		return
	if s.freeze<=0 and s.stun<=0 and Geometry2D.get_closest_point_to_segment(s.ember,prior,s.b).distance_to(s.ember)<36:
		s.red=RED_TIME
		_flash(s,12,s.ember)
		s.ember=Vector2.ZERO
		s.ember_left=0.0
		_ember_respawn=_rng.randf_range(18.0,23.0)
	elif s.ember_left<=0:_ember(s)

func _flash(s:Dictionary,kind:int,at:Vector2)->void:
	# 拾取回声和受击可能在同一物理帧，至少给两端留出几帧显示护盾与命中。
	if kind in [1,2,3] and s.fx in [10,11,13] and s.fx_age<0.08:return
	s.fx=kind
	s.fx_at=at
	s.fx_age=0.0
	s.fx_no+=1

func _items(s:Dictionary,dt:float)->void:
	if s.kind>0:
		if s.item==0 and s.loot.distance_to(s.m)<36:
			s.item=s.kind
			s.pickup_no+=1
			_flash(s,1,s.loot)
			s.kind=0
			s.loot=Vector2.ZERO
			_respawn=_rng.randf_range(3.6,6.0)
		elif s.item_left<=0: _loot(s)
	else:
		_respawn-=dt
		if _respawn<=0: _loot(s)
	if s.gem!=Vector2.ZERO:
		if s.freeze<=0 and s.stun<=0 and s.gem.distance_to(s.b)<39:
			s.fast=5.0
			s.b_pick+=1
			s.dash_cd=maxf(0,s.dash_cd-0.9)
			_flash(s,2,s.gem)
			s.gem=Vector2.ZERO
			_gem_respawn=_rng.randf_range(7,10)
		elif s.gem_left<=0: _gem(s)
	else:
		_gem_respawn-=dt
		if _gem_respawn<=0: _gem(s)
	for key in ["a","c"]:
		if s[key].distance_to(s.m)<36:
			s.echoes+=1
			_flash(s,3,s[key])
			s[key]=_pick(s,s.m)

func _use(s:Dictionary)->void:
	match s.item:
		1:
			s.ice=s.m+s.maim*8
			s.ice_v=s.maim*865
			s.ice_left=1.25
			s.shot_no+=1
		2: s.invis=5.0
		3: s.shield=8.0
		4: s.haste=5.0
		_: return
	_flash(s,3+s.item,s.m)
	s.item=0

func _moth(s:Dictionary,i:Dictionary,dt:float)->void:
	var dir:float=i.move.x
	if dir!=0.0: s.m_dir=signi(roundi(dir))
	var aim:Vector2=s.m.direction_to(i.aim)
	s.maim=aim if aim.length_squared()>0.1 else Vector2(s.m_dir,0)
	if i.use: _use(s)
	if i.attack and s.elbow_cd<=0.0: _elbow_buf=0.17
	var grounded:bool=s.floor==1
	if grounded:
		_takeoff=0.15
		s.flap=1
		s.energy=minf(1,s.energy+dt*0.98)
	else: _takeoff=maxf(0,_takeoff-dt)
	for n in mini(2,i.jumps):
		if _buf.size()==2:_buf.pop_front()
		_buf.append(_clock+0.15)
	while not _buf.is_empty() and _buf[0]<_clock: _buf.pop_front()
	var v:Vector2=s.mv
	var p:Vector2=s.m
	var top:=SPEED*(1.34 if s.haste>0 else 1.0)
	if _mslow<=0: v.x=move_toward(v.x,dir*top,dt*(8900 if grounded else 6200))
	if not _buf.is_empty() and (_takeoff>0 or s.flap>0):
		var touching:=false
		if _takeoff<=0 and v.y>0:
			for step in _ledges:
				if p.x>step.x-8 and p.x<step.y+8 and p.y+HALF<=step.z and p.y+HALF+minf(1200.0,v.y+51)*dt>=step.z:
					touching=true
					break
		if not touching:
			_second=_takeoff<=0
			if _second: s.flap=0
			v.y=clampf(v.y-85,-1195,-925) if _second else -1110.0
			_takeoff=0.0
			_cut=true
			_buf.pop_front()
			_mslow=0.0
			s.jump_no+=1
	if _cut and not i.jump_hold and v.y<0:
		v.y=v.y*0.74 if _second else maxf(v.y*0.52,-535)
		_cut=false
	var gravity:=3400.0 if v.y<0 else 6120.0
	if absf(v.y)<100 and _cut and i.jump_hold: gravity*=0.5
	v.y=minf(v.y+gravity*dt,1200)
	s.glide=0.0
	if i.glide and v.y>0 and s.energy>0 and not grounded:
		v.y=minf(v.y,138)
		s.energy=maxf(0,s.energy-dt*0.48)
		s.glide=1.0
	# 高处振翅时柔和收速，使头顶与计时框之间保留空隙。
	if v.y<0: v.y=maxf(v.y,-maxf(0,p.y-87)*13.0)
	var dest:=p+v*dt
	dest.x=clampf(dest.x,29.0,931.0)
	s.floor=0
	if v.y>=0:
		for step in _ledges:
			if dest.x>=step.x-8 and dest.x<=step.y+8 and p.y+HALF<=step.z+0.01 and dest.y+HALF>=step.z:
				dest.y=step.z-HALF
				v.y=0.0
				s.floor=1
				s.flap=1
				_cut=false
	s.m=dest
	s.mv=v

func _interrupt(s:Dictionary)->void:
	s.charge_on=0.0
	s.charge=0.0
	s.dash=0.0
	s.bv=Vector2.ZERO
	_release_armed=false

static func clamp_bat(pt:Vector2)->Vector2:
	return pt.clamp(Vector2(29,87),Vector2(931,484))

static func dash_end(pt:Vector2,axis:Vector2,power:float)->Vector2:
	var span:=142.0+power*384.0
	if absf(axis.x)>0.0001: span=minf(span,((931.0 if axis.x>0 else 29.0)-pt.x)/axis.x)
	if absf(axis.y)>0.0001: span=minf(span,((484.0 if axis.y>0 else 87.0)-pt.y)/axis.y)
	return clamp_bat(pt+axis*maxf(0,span))

func _bat(s:Dictionary,i:Dictionary,dt:float)->void:
	if s.freeze>0: return
	if s.stun>0:
		s.b=clamp_bat(s.b+s.bv*dt)
		s.bv=s.bv.move_toward(Vector2.ZERO,dt*1550)
		return
	if s.dash>0:
		s.dash=maxf(0,s.dash-dt)
		s.b=s.origin.lerp(s.line,1.0-s.dash/s.burst)
		if s.dash<=0: s.bv=Vector2.ZERO
		return
	var aim:Vector2=s.b.direction_to(clamp_bat(i.aim))
	if aim.length_squared()>0.1: s.aim=aim
	# 临近冷却结束时提前按住左键，恢复后就开始蓄力。已经松开的点击不会补发。
	if not _release_armed and (i.attack or i.held) and s.dash_cd<=0:
		_release_armed=true
		s.charge_on=1.0
		s.charge=0.0
	if _release_armed:
		s.charge=minf(1,s.charge+dt/CHARGE*(1.65 if s.fast>0 else 1.0))
		if absf(s.aim.x)>0.05: s.b_dir=signf(s.aim.x)
		if i.release or not i.held:
			s.face=s.aim
			s.origin=s.b
			s.line=dash_end(s.b,s.face,s.charge)
			s.burst=0.125+0.125*s.charge
			s.dash=s.burst
			s.dash_cd=DASH_CD if s.fast<=0 else 1.23
			s.dash_no+=1
			s.charge_on=0.0
			s.charge=0.0
			_release_armed=false
			s.bv=(s.line-s.origin)/s.burst
			return
	var speed:=288.0 if s.fast<=0 else 362.0
	if s.charge_on>0: speed*=0.44
	elif absf(i.move.x)>0.1: s.b_dir=signf(i.move.x)
	s.bv=s.bv.move_toward(i.move*speed,dt*2350)
	s.b=clamp_bat(s.b+s.bv*dt)

func _ice(s:Dictionary,dt:float,prior:Vector2)->void:
	if s.ice_left<=0:return
	var old:Vector2=s.ice
	s.ice+=s.ice_v*dt
	s.ice_left=maxf(0,s.ice_left-dt)
	if Geometry2D.get_closest_point_to_segment(Vector2.ZERO,old-prior,s.ice-s.b).length()<34:
		_interrupt(s)
		s.ice_left=0.0
		s.freeze=3.0
		s.stun=0.0
		s.dash_cd=maxf(s.dash_cd,0.65)
		_flash(s,8,s.b)
	elif not Rect2(-10,0,980,555).has_point(s.ice): s.ice_left=0

func _pose(s:Dictionary,dt:float)->void:
	if s.freeze<=0:
		s.beat=fposmod(WINGS.next_beat(s.beat,dt*(1.5 if s.fast>0 else 1.0),s.charge_on>0),TAU)
	var angle:=clampf(s.bv.y/1300.0,-0.27,0.27)
	if s.dash>0:angle=clampf(s.face.y,-1.08,1.08)
	if s.stun>0:angle=0.31*sin(_clock*21)
	s.tilt=lerp_angle(s.tilt,angle*s.b_dir,1.0-exp(-dt*22))

func _red_touch(s:Dictionary,old_rel:Vector2,diff:Vector2,distance:float,dt:float)->bool:
	if s.red<=0:
		_contact.reset()
		_red_latched=false
		_apart=0.0
		return false
	var touching:=false
	# 以两翼和身体的纸片轮廓扫过飞蛾的 28×38 胶囊，排除外侧的辉光、粒子。
	if distance<155:
		var fold:=1.0 if s.dash>0 else 0.0
		var offset:=Vector2(0,WINGS.rise(s.beat,fold,s.charge)*BAT_SCALE)
		var rig:=Transform2D(s.tilt,Vector2(-s.b_dir,1)*BAT_SCALE,0.0,offset)
		var body:=rig*Transform2D(0,Vector2.ONE*BODY_SCALE,0.0,Vector2(0,-5))
		var far_wing:=WINGS.shape_at(s.beat,fold,s.charge,true)
		var near_wing:=WINGS.shape_at(s.beat,fold,s.charge,false)
		_contact.pose_parts(body,rig,WINGS.collision_fan(far_wing.border,far_wing.hub),
			WINGS.collision_fan(near_wing.border,near_wing.hub))
		# 刚拾取时不追溯红晶之前的移动。
		touching=_contact.touches(-diff if s.red==RED_TIME else -old_rel,-diff,14.0,5.0)
	else:_contact.reset()
	# 同一次贴身接触只能生效一次。拍翅间隙不算分开，避免原地刷命中。
	if touching:_apart=0.0
	elif _red_latched:
		_apart+=dt
		if _apart>=0.12:_red_latched=false
	return touching

func _hit(s:Dictionary,axis:Vector2,red_hit:bool)->void:
	_interrupt(s)
	if s.shield>0:
		s.shield=0.0
		_flash(s,10,s.m)
	else:
		s.hits+=1
		_mslow=0.11
		s.mv=Vector2(axis.x*215,minf(s.mv.y,-202))
		s.hit=0.38
		_flash(s,13 if red_hit else 11,s.m)
	s.immune=HIT_PROTECTION
	_counter=0.30

func _resolve(s:Dictionary,old_rel:Vector2,was_dashing:bool,dt:float)->void:
	var diff:Vector2=s.b-s.m
	var distance:=Geometry2D.get_closest_point_to_segment(Vector2.ZERO,old_rel,diff).length()
	var red_touch:=_red_touch(s,old_rel,diff,distance,dt)
	if _elbow_buf>0.0 and s.elbow_cd<=0 and (distance<=ELBOW or red_touch or _counter>0):
		var away:=diff.normalized() if diff.length()>0.1 else Vector2(s.m_dir,0)
		s.e_dir=away
		s.elbow=0.26
		s.elbow_cd=ELBOW_CD
		s.immune=maxf(s.immune,0.38)
		_interrupt(s)
		# 冻结与击退不叠加，不会连续没收对方的控制时间。
		if s.freeze<=0:
			s.stun=1.25
			s.bv=away*445
		s.dash_cd=maxf(1.0,s.dash_cd)
		_elbow_buf=0.0
		_counter=0.0
		_flash(s,9,s.m+away*30)
		return
	if s.stun>0 or s.freeze>0: return
	if (distance<=45 or red_touch) and s.touch<=0:
		s.touch=0.58
		_counter=0.3
	# 冲撞与红晶共享一笔伤害和一次护盾消耗。受保护时擦到也不延迟扣血。
	var dash_hit:bool=(was_dashing or s.dash>0) and distance<=39
	var new_contact:=red_touch and not _red_latched
	if red_touch:_red_latched=true
	if s.immune>0 or not (dash_hit or new_contact):return
	var axis:Vector2=s.face if dash_hit else -diff.normalized()
	if axis.is_zero_approx():axis=Vector2(s.b_dir,0)
	_hit(s,axis,new_contact)

func step(s:Dictionary,dt:float,moth:Dictionary,bat:Dictionary)->void:
	if s.winner>=0: return
	if s.countdown>0:
		s.countdown=maxf(0,s.countdown-dt)
		_pose(s,dt)
		return
	_clock+=dt
	s.time=maxf(0.0,s.time-dt)
	s.fx_age+=dt
	for k in ["dash_cd","freeze","stun","invis","immune","elbow","elbow_cd","shield","haste","fast","hit","touch","item_left","gem_left","red","ember_left"]:
		s[k]=maxf(0.0,s[k]-dt)
	_elbow_buf=maxf(0,_elbow_buf-dt)
	_counter=maxf(0,_counter-dt)
	_mslow=maxf(0,_mslow-dt)
	var before:Vector2=s.b
	var old_rel:Vector2=s.b-s.m
	var was_dashing:bool=s.dash>0.0
	_moth(s,moth,dt)
	_bat(s,bat,dt)
	_ice(s,dt,before)
	_red_item(s,dt,before)
	_pose(s,dt)
	_resolve(s,old_rel,was_dashing,dt)
	_items(s,dt)
	s.arm=_counter
	if s.echoes>=GOAL: s.winner=0
	elif s.hits>=LIVES or s.time<=0: s.winner=1
