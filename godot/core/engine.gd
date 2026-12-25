extends RefCounted
## Motor único para partida, editor e laboratório headless. Sem dependência da UI.
const D = preload("res://core/data.gd")
const RNG = preload("res://core/rng.gd")
var seed_value
var rng
var elapsed: float = 0.0
var tick: int = 0 # DRAGO sample index in seconds, never combat clock
var substeps: int = 0
var delta_bank: float = 0.0
const HZ = 5
const STEP = 1.0 / HZ
var estado
var vidas
var onda_idx
var slots
var heroes
var enemies
var pending
var next_deploy
var next_wave_at
var serial
var total_abates
var total_fugas
var log_events
var draft_opcoes
var draft_hero
var drago_trace
var drago_waves
var drago_offers
var drago_choices
var drago_actions
var drago_casts
var drago_truncated
var committed
var events
var event_serial
var wave_start
var route_cache = {}

func _init(value = 42):
	for key in D.ROUTES:
		var route = D.ROUTES[key]
		var segments = []
		var length = 0.0
		for i in range(route.size()-1):
			var a = route[i]
			var b = route[i+1]
			var distance = sqrt(pow(a[0]-b[0],2)+pow(a[1]-b[1],2))
			segments.append([length,length+distance,a,b])
			length += distance
		route_cache[key] = [segments,length]
	reset(value)

static func pyround(n):
	var base = floor(n)
	var fraction = n - base
	if fraction == 0.5:
		return int(base) + (int(base) & 1)
	return int(floor(n+0.5))

# Python round(x,6) rounds the represented binary64 value, not x*1e6
# rounded to another float. Split the exact mantissa product into 32-bit limbs.
static func round6(n):
	if n==0 or absf(n)<0.00000049999999999:
		return 0.0
	var bits=PackedFloat64Array([absf(n)]).to_byte_array().decode_u64(0)
	var exponent=((bits >> 52) & 0x7ff)-1023
	var mantissa=(bits & 0xfffffffffffff) | 0x10000000000000
	var shift=46-exponent
	var product_lo=(mantissa & 0xffffffff)*15625
	var product_hi=(mantissa >> 32)*15625+(product_lo >> 32)
	product_lo &= 0xffffffff
	var sh=shift-32
	var whole=product_hi >> sh
	var remainder=product_hi & ((1 << sh)-1)
	var half=1 << (sh-1)
	if remainder>half or (remainder==half and (product_lo>0 or whole & 1)):
		whole+=1
	return (whole/1000000.0)*(-1 if n<0 else 1)

# CPython 3.12+ sum uses compensated summation for float inputs.
static func accurate_sum(values):
	var hi=0.0
	var lo=0.0
	for x in values:
		var t=hi+x
		lo+=((hi-t)+x) if absf(hi)>=absf(x) else ((x-t)+hi)
		hi=t
	return hi+lo

static func effectiveness(move_type,target_type):
	return 1.5 if D.BEATS[move_type] == target_type else (0.5 if D.BEATS[target_type] == move_type else 1.0)

static func cooldown(base,speed):
	return max(1.0,base*100.0/max(1,speed))

static func rank_skill(move,rank = 1):
	return move.ranks[clampi(int(rank),1,5)-1] if move.has("ranks") else move

static func effective_stat(actor,key):
	return max(1,pyround(actor[key]*actor.get("protection_multiplier",1)))

static func damage_value(attacker,defender,move,rank=1,roll=100,critical=false,spread=false,buff=0,modifier=1.0,critical_boost=1.0):
	var m = rank_skill(move,rank)
	var attack = effective_stat(attacker,"impact" if m.category == D.IMPACT else "power")
	var defense = effective_stat(defender,"armor" if m.category == D.IMPACT else "ward")
	defense = max(1,floori(defense*(1.0-m.get("pierce",0)/100.0)))
	var base = floori(floori((floori(2*attacker.level/5.0)+2)*m.power*(attack+buff)/float(defense))/50.0)+2
	var stab = 1.25 if m.type == attacker.type else 1.0
	return max(1,floori(base*(0.75 if spread else 1.0)*(1.5*critical_boost if critical else 1.0)*roll/100.0*stab*effectiveness(m.type,defender.type)*modifier))

func point(route,p):
	var seg = route_cache[route][0]
	for s in seg:
		if p <= s[1]:
			var t = max(0.0,(p-s[0])/(s[1]-s[0]))
			return [s[2][0]+t*(s[3][0]-s[2][0]),s[2][1]+t*(s[3][1]-s[2][1])]
	return seg[-1][3]

static func dist(a,b):
	return sqrt(pow(a.x-b.x,2)+pow(a.y-b.y,2))

func reset(value=42):
	seed_value = int(value)
	rng = RNG.new(seed_value)
	elapsed = 0.0
	tick = 0
	substeps = 0
	delta_bank = 0.0
	estado = "PREP"
	vidas = 20
	onda_idx = 0
	slots = {}
	for i in range(D.SLOTS.size()):
		var sid = "S%d" % (i+1)
		slots[sid] = {"id":sid,"x":D.SLOTS[i][0],"y":D.SLOTS[i][1],"hero":null}
	heroes = {}
	for hid in D.HEROES:
		var h = D.HEROES[hid].duplicate(true)
		h.merge({"id":hid,"hp_max":h.hp,"xp":0,"level":D.START_LEVEL,"slot":null,"respawn_at":0,"shield":0,"buff":0,"buff_until":0,"basic_at":0,"passive_at":0,"immune_until":0,"basic_level":1,"negative":{},"fanatic_bonus":0,"protection_multiplier":1.0,"moves":[]},true)
		for s in h.skills.slice(0,2):
			h.moves.append({"id":s,"level":1,"ready_at":0})
		heroes[hid] = h
	enemies = []
	pending = []
	next_deploy = 0
	next_wave_at = null
	serial = 0
	total_abates = 0
	total_fugas = 0
	log_events = []
	draft_opcoes = []
	draft_hero = null
	drago_trace = []
	drago_waves = []
	drago_offers = []
	drago_choices = []
	drago_actions = []
	drago_casts = []
	drago_truncated = false
	committed = {}
	events = []
	event_serial = 0
	wave_start = 0

func event(message):
	log_events.append("%05.1f s · %s" % [elapsed,message])
	if log_events.size() > 100:
		log_events.pop_front()

func active():
	return heroes.values().filter(func(h): return h.slot != null and h.hp > 0)

func can_deploy(hid,sid):
	var h = heroes.get(hid)
	var s = slots.get(sid)
	return h != null and s != null and h.slot == null and s.hero == null and elapsed+0.000001 >= max(next_deploy,h.respawn_at) and estado in ["PREP","EM_ONDA"]

func place_hero(sid,hid):
	if not can_deploy(hid,sid):
		return false
	var h = heroes[hid]
	var s = slots[sid]
	h.merge({"slot":sid,"x":s.x,"y":s.y,"hp":h.hp_max,"shield":0,"buff":0,"buff_until":0,"basic_at":elapsed,"immune_until":0,"negative":{}},true)
	for m in h.moves:
		m.ready_at = max(elapsed,m.ready_at)
	s.hero = hid
	sync_protection()
	next_deploy = elapsed + D.DEPLOY_DELAY
	committed[hid] = true
	drago_actions.append([floori(elapsed),"place",sid,hid])
	event(h.name+" entrou em combate.")
	if estado == "PREP":
		estado = "EM_ONDA"
		start_wave()
		sample()
	return true

func start_wave():
	wave_start = elapsed
	next_wave_at = null
	pending = []
	for i in range(D.WAVES[onda_idx].size()):
		pending.append([elapsed+2+i*4,rng.choice(D.ROUTES.keys()),D.WAVES[onda_idx][i]])
	if pending.size() > 1:
		pending[0][1] = "oeste"
		pending[1][1] = "norte"
	var formation = []
	var policies = {}
	for s in slots.values():
		formation.append({"slot":s.id,"hero":s.hero})
	for h in active():
		policies[h.id] = h.moves.map(func(m): return [m.id,m.level,D.SKILLS[m.id].target])
	drago_waves.append({"wave":onda_idx+1,"tick":floori(elapsed),"formation":formation,"policies":policies})
	event("Onda %d começou." % (onda_idx+1))

func spawn(kind,route):
	var d = D.ENEMY[kind].duplicate(true)
	serial += 1
	var p = point(route,0)
	d.merge({"id":serial,"kind":kind,"hp_max":d.hp,"route":route,"p":0.0,"x":p[0],"y":p[1],"blocked":null,"bypass":[],"stun":0,"slow":0,"attack_at":elapsed+1,"control_at":0,"bleed_until":0,"bleed_at":0,"bleed":0,"bleed_owner":null,"weaken":0,"weaken_until":0,"passive_at":elapsed if d.passive=="adaptive" else elapsed+10},true)
	enemies.append(d)
	for h in active():
		if h.id == "yuina":
			xp(h,2)

func xp(h,n):
	if h.slot != null and h.hp > 0 and h.level < D.MAX_LEVEL:
		h.xp += n

func threshold(h):
	return 32+18*(h.level-D.START_LEVEL)

func combat_event(kind,payload):
	event_serial += 1
	var row = {"id":event_serial,"kind":kind,"time":elapsed}
	row.merge(payload)
	events.append(row)

func status_event(unit,label):
	combat_event("status",{"x":unit.x,"y":unit.y,"label":label,"target":unit.id})

func sync_protection():
	var v = heroes.vikki
	var count = 0
	if v.slot != null:
		for h in active():
			if h.id != "vikki" and h.negative.values().any(func(t):return t>elapsed):
				count += 1
	var multiplier = 1.0+0.01*v.level*count
	var old = v.hp_max
	var new_hp = pyround(D.HEROES.vikki.hp*multiplier)
	v.protection_multiplier = multiplier
	if old != new_hp:
		if v.hp > 0:
			v.hp = max(1,min(new_hp,pyround(v.hp*new_hp/float(old))))
		v.hp_max = new_hp

func passive_note(h):
	var l = h.level
	return {"headshot":"+%d pp crítico · +%d%% dano crítico" % [l,2*l],"selfcontrol":"%d%%/s por estado mental" % l,"protection":"+%d%% atributos" % pyround((h.protection_multiplier-1)*100),"premonition":"%d%% contra golpe fatal" % (2*l),"cube":"+%d%% dano · 1%% PV por manual ofensiva" % (2*l),"teleport":"%d%% esquiva" % (2*l),"fanatic":"+%d%% contra Místicos" % h.fanatic_bonus,"heroic":"+%d%% contra níveis superiores" % l}[h.passive]

func add_status(h,status_name,duration):
	if h.slot != null and h.hp > 0:
		h.negative[status_name] = max(h.negative.get(status_name,0),elapsed+duration)
		status_event(h,status_name)
		sync_protection()

func disabled(h):
	for k in ["Paralisia","Confusão","Medo","Pânico"]:
		if h.negative.get(k,0)>elapsed:
			return true
	return false

func attack_damage(a,d,s,rank=1,spread=false):
	var m = rank_skill(s,rank)
	var modifier = 1.0
	var passive = a.get("passive")
	var critical_chance = 1.0/24.0+m.get("crit_bonus",0)/100.0
	var crit_boost = 1.0
	if passive == "headshot":
		critical_chance += 0.01*a.level
		crit_boost += 0.02*a.level
	if passive == "cube":
		modifier *= 1+0.02*a.level
	if passive == "fanatic" and d.type == D.MYSTIC:
		modifier *= 1+a.fanatic_bonus/100.0
	if passive == "heroic" and d.level > a.level:
		modifier *= 1+0.01*a.level
	if a.get("weaken_until",0)>elapsed:
		modifier *= 1-a.weaken/100.0
	var critical = rng.random()<critical_chance
	var roll = rng.randint(85,100)
	var buff = a.get("buff",0) if m.category == D.IMPACT and elapsed < a.get("buff_until",0) else 0
	return [damage_value(a,d,m,1,roll,critical,spread,buff,modifier,crit_boost),critical]

func kill_enemy(h,e):
	total_abates += 1
	xp(h,9 if h.id=="matt" else 4)
	if h.passive=="fanatic" and e.type==D.MYSTIC:
		h.fanatic_bonus += h.level
		status_event(h,"Fanático +%d%%" % h.fanatic_bonus)

func hit(h,e,s,rank=1,spread=false,skill_id=""):
	if e.hp<=0:
		return 0
	var m = rank_skill(s,rank)
	var result = attack_damage(h,e,m,1,spread)
	var dmg = result[0]
	if e.passive=="adaptive" and elapsed>=e.passive_at:
		dmg = max(1,floori(dmg/2.0))
		e.passive_at = elapsed+8
	var before = e.hp
	e.hp = max(0,before-dmg)
	var actual = before-e.hp
	combat_event("hit",{"attacker":h.id,"target":e.id,"x":e.x,"y":e.y,"damage":actual,"effect":m.effect,"skill":h.basic_id if skill_id=="" else skill_id,"from_x":h.x,"from_y":h.y,"critical":result[1],"type":m.type,"effectiveness":effectiveness(m.type,e.type)})
	xp(h,{"krystal":2,"liz":2,"vikki":1,"yuina":1,"tenma":2,"cory":2,"matt":2,"james":1}[h.id])
	if e.hp <= 0:
		kill_enemy(h,e)
	elif m.get("bleed_chance",0)>0 and rng.random()<m.bleed_chance/100.0:
		e.merge({"bleed_until":elapsed+m.bleed_duration,"bleed_at":elapsed+1.0,"bleed":m.bleed,"bleed_owner":h.id},true)
		status_event(e,"Ferido")
	if e.hp>0 and m.get("weaken",0)>0:
		e.weaken = m.weaken
		e.weaken_until = elapsed+m.duration
	return actual

func remove_hero(h):
	var sid = h.slot
	slots[sid].hero = null
	h.slot = null
	h.respawn_at = elapsed+D.DEPLOY_DELAY
	h.negative = {}
	drago_actions.append([floori(elapsed),"remove",sid,h.id])
	event(h.name+" caiu. Retorno em 30 s.")
	for e in enemies:
		if e.blocked==h.id:
			e.blocked=null
	sync_protection()

func hurt(h,dmg,attacker=null,move=null,crit=false):
	if h.hp<=0 or h.slot==null:
		return 0
	if h.passive=="teleport" and rng.random()<0.02*h.level:
		status_event(h,"Teletransporte")
		xp(h,4)
		return 0
	var barrier = min(h.shield,dmg)
	var remaining = dmg-barrier
	var y = heroes.yuina
	if remaining>=h.hp and y.slot!=null and y.hp>0 and rng.random()<0.02*y.level:
		xp(y,8)
		for unit in ([h] if h.id==y.id else [h,y]):
			status_event(unit,"Premonição")
		event("Yuina: Premonição protegeu "+h.name+"!")
		return 0
	h.shield-=barrier
	var before=h.hp
	h.hp=max(0,before-remaining)
	var actual=before-h.hp
	combat_event("hit",{"attacker":attacker.id if attacker!=null else null,"target":h.id,"x":h.x,"y":h.y,"damage":actual,"effect":move.effect if move!=null else "impact","skill":attacker.basic_id if attacker!=null else "","from_x":attacker.x if attacker!=null else h.x,"from_y":attacker.y if attacker!=null else h.y,"critical":crit,"type":move.type if move!=null else D.PHYSICAL,"effectiveness":effectiveness(move.type,h.type) if move!=null else 1})
	if actual>0 and h.id=="vikki":
		xp(h,max(1,int(actual/3.0)))
	if h.hp<=0:
		remove_hero(h)
	elif move!=null and actual>0 and move.get("status_chance",0)>0 and rng.random()<move.status_chance/100.0:
		add_status(h,move.status_name,move.status_duration)
	return actual

func recoil(h,pct):
	if pct<=0 or h.slot==null:
		return
	var actual=min(h.hp,max(1,ceili(h.hp_max*pct/100.0)))
	h.hp-=actual
	status_event(h,"−%d PV · Recuo"%actual)
	if h.hp<=0:
		remove_hero(h)

func is_ready(h,m):
	return h.slot!=null and h.hp>0 and elapsed+0.000001>=m.ready_at and not disabled(h)

func valid_target(h,m,target):
	var s=rank_skill(D.SKILLS[m.id],m.level)
	if s.target=="self":
		return h if target==h.id else null
	if s.target=="ally":
		var a=heroes.get(target) if target is String else null
		return a if a!=null and a.slot!=null and a.hp>0 and dist(h,a)<=s.range else null
	if s.target=="enemy":
		for e in enemies:
			if e.id==target and e.hp>0 and dist(h,e)<=s.range:
				return e
		return null
	if s.target=="area" and target is Array and target.size()==2:
		if not (target[0] is float or target[0] is int) or not (target[1] is float or target[1] is int):
			return null
		var p={"x":target[0],"y":target[1]}
		if is_finite(p.x) and is_finite(p.y) and p.x>=0 and p.x<=100 and p.y>=0 and p.y<=75 and dist(h,p)<=s.range:
			return p
	return null

func cast(hid,mid,target):
	if estado!="EM_ONDA":
		return false
	var h=heroes.get(hid)
	if h==null:
		return false
	var m=null
	for entry in h.moves:
		if entry.id==mid:
			m=entry
			break
	if m==null or not is_ready(h,m):
		return false
	var s=rank_skill(D.SKILLS[mid],m.level)
	var a=valid_target(h,m,target)
	if a==null:
		return false
	var power=s.power
	var duration=s.duration
	var kind=s.kind
	var targets=[]
	if s.target=="enemy":
		targets=[a]
	elif s.target in ["area","self"]:
		targets=enemies.filter(func(e):return e.hp>0 and dist(a,e)<=s.radius)
	if kind in ["heal","shield","buff"]:
		var actual=0
		if kind=="heal":
			actual=min(power,a.hp_max-a.hp)
			a.hp+=actual
			status_event(a,"+%d PV"%actual)
		elif kind=="shield":
			actual=max(0,min(power,ceili(a.hp_max*0.6)-a.shield))
			a.shield+=actual
		else:
			actual=power
			a.buff=power
			a.buff_until=elapsed+duration
		if s.get("cleanse",false) and not a.negative.is_empty():
			a.negative={}
			sync_protection()
			status_event(a,"Purificado")
			actual=max(actual,1)
		if actual>0:
			xp(h,8+min(10,int(actual/10.0)))
	else:
		if kind=="dome":
			h.shield=min(ceili(h.hp_max*0.6),h.shield+s.barrier)
		for e in targets:
			var actual=hit(h,e,s,1,targets.size()>1,mid) if power>0 else 0
			if e.hp<=0:
				continue
			if kind in ["slow","stun","knockback","dome"]:
				xp(h,4)
				if kind=="slow":
					e.slow=max(e.slow,elapsed+duration)
				elif e.kind=="boss":
					if elapsed>=e.control_at:
						var end=elapsed+min(3,duration)
						e.stun=max(e.stun,end)
						e.control_at=end+5
				elif kind=="stun":
					e.stun=max(e.stun,elapsed+duration)
				else:
					e.p=max(0,e.p-s.knock)
					var p=point(e.route,e.p)
					e.x=p[0]
					e.y=p[1]
					e.blocked=null
					e.stun=max(e.stun,elapsed+duration)
			if kind=="drain":
				h.hp=min(h.hp_max,h.hp+floori(actual*s.drain/100.0))
		if not targets.is_empty():
			xp(h,4)
	m.ready_at=elapsed+cooldown(s.cd,effective_stat(h,"speed"))
	drago_casts.append([floori(elapsed),hid,mid,target])
	event(h.name+": "+s.name)
	combat_event("cast",{"hero":hid,"skill":mid,"x":a.x,"y":a.y,"effect":s.effect,"from_x":h.x,"from_y":h.y,"target_kind":s.target})
	if s.target in ["enemy","area","self"] and power>0 and kind not in ["heal","shield","buff"]:
		recoil(h,s.get("recoil",0)+(1 if h.passive=="cube" else 0))
	enemies=enemies.filter(func(e):return e.hp>0)
	maybe_draft()
	return true

func maybe_draft():
	if estado!="EM_ONDA":
		return
	var ready=active().filter(func(h):return h.level<D.MAX_LEVEL and h.xp>=threshold(h))
	if ready.is_empty():
		return
	ready.sort_custom(func(a,b):return a.xp>b.xp or (a.xp==b.xp and a.id<b.id))
	var h=ready[0]
	draft_hero=h.id
	var pool=[]
	var existing=[]
	for m in h.moves:
		existing.append(m.id)
		if m.level<5:
			pool.append({"kind":"melhoria","hero_id":h.id,"man_id":m.id})
	for mid in h.skills:
		if mid not in existing:
			pool.append({"kind":"nova","hero_id":h.id,"man_id":mid})
	if h.basic_level<5:
		pool.append({"kind":"melhoria","hero_id":h.id,"man_id":h.basic_id})
	draft_opcoes=rng.sample(pool,min(3,pool.size()))
	drago_offers.append({"tick":floori(elapsed),"cards":draft_opcoes.map(func(c):return [c.kind,c.hero_id,c.man_id])})
	estado="DRAFT"

func choose_draft(card_index):
	if estado!="DRAFT" or card_index<0 or card_index>=draft_opcoes.size():
		return false
	var c=draft_opcoes[card_index]
	var h=heroes[c.hero_id]
	h.xp-=threshold(h)
	h.level+=1
	sync_protection()
	var mid=c.man_id
	if c.kind=="nova":
		h.moves.append({"id":mid,"level":1,"ready_at":elapsed})
	elif mid==h.basic_id:
		h.basic_level+=1
	else:
		for m in h.moves:
			if m.id==mid:
				m.level+=1
				break
	var skill=rank_skill(D.SKILLS[h.basic_id],h.basic_level)
	h.range=skill.range
	h.interval=cooldown(skill.cd,effective_stat(h,"speed"))
	drago_choices.append({"tick":floori(elapsed),"index":card_index,"card":[c.kind,c.hero_id,mid]})
	event(h.name+" evoluiu para Nv. "+str(h.level))
	draft_opcoes=[]
	draft_hero=null
	estado="EM_ONDA"
	maybe_draft()
	return true

func count_blocked(h):
	return enemies.filter(func(e):return e.hp>0 and e.blocked==h.id).size()

# Advances by real elapsed seconds. A bounded fixed 200ms physics integration
# ensures a deterministic simulation on all devices and in headless tests.
# UI renders each frame and interpolates positions independently.
func advance(delta: float):
	if estado!="EM_ONDA":
		delta_bank=0.0
		return false
	delta_bank+=maxf(0.0,delta)
	var changed=false
	while delta_bank+0.0000001>=STEP and estado=="EM_ONDA":
		delta_bank=maxf(0.0,delta_bank-STEP)
		_integrate()
		changed=true
	if estado!="EM_ONDA":
		delta_bank=0.0
	return changed

func advance_second():
	return advance(1.0)

func _integrate():
	substeps+=1
	elapsed=substeps/float(HZ)
	var whole_second=(substeps%HZ)==0
	events=events.filter(func(e):return e.time>=elapsed-1.0)
	if next_wave_at!=null and elapsed>=next_wave_at:
		onda_idx+=1
		start_wave()
	while not pending.is_empty() and pending[0][0]<=elapsed:
		var row=pending.pop_front()
		spawn(row[2],row[1])
	for h in active():
		for key in h.negative.keys():
			if h.negative[key]<=elapsed:
				h.negative.erase(key)
		if h.passive=="selfcontrol" and whole_second:
			for key in h.negative.keys():
				if key in D.MENTAL and rng.random()<0.01*h.level:
					h.negative.erase(key)
					status_event(h,"Autocontrole")
	sync_protection()
	for e in enemies:
		if e.hp>0 and e.bleed_until>=elapsed and e.bleed_owner!=null and elapsed+0.000001>=e.bleed_at:
			e.bleed_at+=1.0
			var owner_hero=heroes[e.bleed_owner]
			var before=e.hp
			e.hp=max(0,before-e.bleed)
			combat_event("hit",{"attacker":null,"target":e.id,"x":e.x,"y":e.y,"damage":before-e.hp,"effect":"impact","critical":false,"type":D.PHYSICAL,"effectiveness":1})
			if e.hp<=0:
				kill_enemy(owner_hero,e)
	for h in active():
		var m=rank_skill(D.SKILLS[h.basic_id],h.basic_level)
		var targets=enemies.filter(func(e):return e.hp>0 and dist(h,e)<=m.range)
		if not targets.is_empty() and elapsed+0.000001>=h.basic_at and not disabled(h):
			var best=targets[0]
			for e in targets:
				if e.p/route_cache[e.route][1]>best.p/route_cache[best.route][1]:
					best=e
			hit(h,best,m)
			h.basic_at=elapsed+cooldown(m.cd,effective_stat(h,"speed"))
	enemies=enemies.filter(func(e):return e.hp>0)
	for e in enemies:
		if e.hp<=0:
			continue
		if e.passive=="repair" and elapsed>=e.passive_at:
			e.hp=min(e.hp_max,e.hp+max(1,floori(e.hp_max*0.05)))
			e.passive_at=elapsed+10
		if e.stun>elapsed:
			continue
		if e.ranged:
			var nearby=active().filter(func(h):return dist(h,e)<=D.SKILLS[e.basic_id].range)
			if not nearby.is_empty() and elapsed+0.000001>=e.attack_at:
				var h=nearby[0]
				for candidate in nearby:
					if dist(candidate,e)<dist(h,e):
						h=candidate
				var sk=D.SKILLS[e.basic_id]
				var result=attack_damage(e,h,sk)
				hurt(h,result[0],e,sk,result[1])
				e.attack_at=elapsed+cooldown(sk.cd,e.speed)
		else:
			var h=heroes.get(e.blocked)
			if h==null or h.slot==null or dist(e,h)>11:
				e.blocked=null
			if e.blocked==null:
				# Stable selection by distance, preserving insertion order on ties.
				var candidates=active().filter(func(a):return dist(a,e)<=8.5 and a.id not in e.bypass)
				while not candidates.is_empty():
					var closest=0
					for i in range(1,candidates.size()):
						if dist(candidates[i],e)<dist(candidates[closest],e):
							closest=i
					h=candidates.pop_at(closest)
					if count_blocked(h)>=D.MAX_BLOCK:
						e.bypass.append(h.id)
						continue
					e.blocked=h.id
					xp(h,5 if h.id in ["vikki","james"] else 1)
					break
			if e.blocked!=null:
				h=heroes[e.blocked]
				if elapsed+0.000001>=e.attack_at:
					var sk=D.SKILLS[e.basic_id]
					var result=attack_damage(e,h,sk)
					hurt(h,result[0],e,sk,result[1])
					e.attack_at=elapsed+cooldown(sk.cd,e.speed)
				if e.blocked!=null:
					continue
		e.p+=e.move_speed*STEP*(0.45 if e.slow>elapsed else 1.0)
		var p=point(e.route,e.p)
		e.x=p[0]
		e.y=p[1]
	enemies=enemies.filter(func(e):return e.hp>0)
	var arrived=enemies.filter(func(e):return e.p>=route_cache[e.route][1])
	for e in arrived:
		vidas=max(0,vidas-e.cost)
		total_fugas+=1
	enemies=enemies.filter(func(e):return e.p<route_cache[e.route][1])
	if vidas<=0:
		estado="DERROTA"
	elif enemies.is_empty() and pending.is_empty() and next_wave_at==null:
		if onda_idx==D.MAX_WAVES-1:
			estado="VITORIA"
		else:
			next_wave_at=elapsed+8
			event("Próxima onda em 8 s.")
	if estado=="EM_ONDA":
		maybe_draft()
	if whole_second or estado in ["VITORIA","DERROTA"]:
		# DRAGO samples spaced one second; final partial second occupies the next sample.
		tick=ceili(elapsed)
		sample()
	return true

func sample():
	if drago_trace.size()>=6000:
		drago_truncated=true
		return
	var maximum=0
	for key in committed:
		maximum+=heroes[key].hp_max
	var readiness=0.0
	for h in active():
		readiness+=max(0,h.hp)
	readiness=readiness/float(maximum) if maximum>0 else 0.0
	var threat=0.0
	for i in range(onda_idx+1,D.WAVES.size()):
		for k in D.WAVES[i]:
			threat+=D.ENEMY[k].cost
	for row in pending:
		threat+=D.ENEMY[row[2]].cost
	threat+=accurate_sum(enemies.map(func(e):return e.cost*e.hp/float(e.hp_max)))
	threat/=float(D.TOTAL_THREAT)
	if estado=="VITORIA":
		threat=0.0
	var a=(vidas/20.0)*readiness-threat
	drago_trace.append([tick,vidas,round6(readiness),round6(threat),round6(a)])

func view_skill(h,mid,level,ready_at,available=false):
	var s=rank_skill(D.SKILLS[mid],level).duplicate()
	s.merge({"id":mid,"level":level,"base_cd":s.cd,"cd":cooldown(s.cd,effective_stat(h,"speed")),"remaining":max(0,ready_at-elapsed),"available":available},true)
	return s

func ready_hero(h):
	return h.moves.any(func(m):return is_ready(h,m))

func drago():
	return {"trace":drago_trace,"waves":drago_waves,"offers":drago_offers,"choices":drago_choices,"actions":drago_actions,"casts":drago_casts,"truncated":drago_truncated}

func export_state():
	var hs=[]
	for h in heroes.values():
		var item=h.duplicate(true)
		item.moves=h.moves.map(func(m):return view_skill(h,m.id,m.level,m.ready_at,is_ready(h,m)))
		item.basic=view_skill(h,h.basic_id,h.basic_level,h.basic_at)
		item.basic.automatic=true
		item.passive_name=D.PASSIVES[h.passive][0]
		item.passive_desc=D.PASSIVES[h.passive][1]
		item.passive_remaining=0
		item.immune_remaining=0
		item.passive_status=passive_note(h)
		item.disabled=disabled(h)
		item.base_stats={}
		item.effective_stats={}
		for k in ["hp","impact","armor","power","ward","speed"]:
			item.base_stats[k]=D.HEROES[h.id][k]
			if k!="hp":
				item.effective_stats[k]=effective_stat(h,k)
		item.next=threshold(h)
		item.ready=ready_hero(h)
		item.blocked=count_blocked(h)
		item.deploy_wait=max(0,next_deploy-elapsed,h.respawn_at-elapsed)
		hs.append(item)
	return {"seed":seed_value,"tick":tick,"elapsed":elapsed,"estado":estado,"vidas":vidas,"wave":onda_idx+1,"heroes":hs,"slots":slots.values(),"enemies":enemies,"routes":D.ROUTES,"deploy_wait":max(0,next_deploy-elapsed),"draft":draft_opcoes,"draft_hero":draft_hero,"events":events,"logs":log_events,"kills":total_abates,"escapes":total_fugas,"drago":drago()}
