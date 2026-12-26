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
var initiative: float
var initiative_trace: Array
var hold_basics: bool
var traps: Array
var tactics: Dictionary
var defeat_reason: String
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
	var burn=D.BURN_IMPACT_MULT if key=="impact" and actor.get("negative",{}).has("Queimadura") else 1.0
	return max(1,pyround(actor[key]*actor.get("protection_multiplier",1)*burn))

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
		h.merge({"id":hid,"hp_max":h.hp,"xp":0,"level":D.START_LEVEL,"slot":null,"fallen":false,"shield":0,"shield_until":0,"shield_owner":null,"shield_layers":[],"ammo":D.AMMO_MAX if hid=="krystal" else 0,"shin":D.SHIN_MAX if hid in ["vikki","james"] else 0.0,"magic":D.MAGIC_MAX if hid=="liz" else 0.0,"strain_at":-999.0,"strain_until":0.0,"strain_level":0,"last_sword":"","dropped_swords":{},"retrieval":{},"intent":{},"channel":{},"damage_history":[],"buff":0,"buff_until":0,"basic_at":0,"passive_at":0,"immune_until":0,"basic_level":1,"negative":{},"dots":{},"defense_chain":0,"defense_until":0.0,"fanatic_bonus":0,"protection_multiplier":1.0,"moves":[]},true)
		for s in h.skills.slice(0,D.INITIAL_MANUAL_MOVES):
			h.moves.append({"id":s,"level":1,"ready_at":0})
		heroes[hid] = h
	enemies = []
	pending = []
	initiative = 20.0
	initiative_trace = []
	hold_basics = false
	traps = []
	defeat_reason = ""
	tactics = {"generated":0.0,"posture":0.0,"spent_basic":0,"spent_manual":0,"spent_deploy":0,"spent_withdraw":0,"hero_interrupts":0,"enemy_interrupts":0,"fizzles":0,"deaths":0,"withdrawals":0,"trap_triggers":0,"ammo_spent":0,"shin_spent":0,"magic_spent":0,"magic_restored":0.0,"ritual_taps":0,"breath_taps":0,"breath_shin":0.0,"strain_damage":0,"strain_events":0,"max_stress":0,"feedback_damage":0,"swords_lost":0,"swords_recovered":0,"status_applied":0,"initiative_wasted":0.0,"hero_dodges":0,"hero_blocks":0,"enemy_dodges":0,"enemy_blocks":0,"hero_block_prevented":0.0,"enemy_block_prevented":0.0,"max_defense_chain":0,"burn_applications":0,"poison_applications":0,"burn_damage_hero":0.0,"burn_damage_enemy":0.0,"poison_damage_hero":0.0,"poison_damage_enemy":0.0}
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

func gain_initiative(amount,from_posture=false):
	var gained=minf(D.INITIATIVE_MAX-initiative,amount)
	initiative+=gained
	tactics.generated+=gained
	tactics.initiative_wasted+=amount-gained
	if from_posture:
		tactics.posture+=gained

func posture(h,trigger):
	if h.slot==null or h.hp<=0:
		return
	var bonus=D.POSTURE_BONUS.get(h.id,{}).get(trigger,0.0)
	if bonus>0:
		var before=initiative
		gain_initiative(bonus,true)
		if initiative-before>=1.0:
			status_event(h,"Postura +%.1f I"%(initiative-before))

func spend(cost,category):
	if initiative+0.000001<cost:
		return false
	initiative=maxf(0.0,initiative-cost)
	tactics[category]+=cost
	return true

func can_deploy(hid,sid):
	var h = heroes.get(hid)
	var s = slots.get(sid)
	return h != null and s != null and h.slot == null and not h.fallen and s.hero == null and active().size()<D.MAX_ACTIVE and initiative+0.000001>=D.DEPLOY_COST and estado in ["PREP","EM_ONDA"]

func place_hero(sid,hid):
	if not can_deploy(hid,sid):
		return false
	var h = heroes[hid]
	var s = slots[sid]
	spend(D.DEPLOY_COST,"spent_deploy")
	h.merge({"slot":sid,"x":s.x,"y":s.y,"basic_at":maxf(elapsed,h.basic_at)},true)
	s.hero = hid
	sync_protection()
	committed[hid] = true
	drago_actions.append([floori(elapsed),"place",sid,hid])
	event(h.name+" entrou em combate.")
	if estado == "PREP":
		estado = "EM_ONDA"
		start_wave()
		sample()
	return true

func withdraw_hero(hid):
	var h=heroes.get(hid)
	if estado!="EM_ONDA" or h==null or h.slot==null or not spend(D.WITHDRAW_COST,"spent_withdraw"):
		return false
	tactics.withdrawals+=1
	detach_hero(h)
	event(h.name+" retirado (PV e recargas preservados).")
	return true

func relocate_hero(h,sid):
	if h.slot==null or not slots.has(sid) or slots[sid].hero!=null:
		return false
	var old=h.slot
	h.retrieval={}
	slots[old].hero=null
	for e in enemies:
		if e.blocked==h.id:
			e.blocked=null
	h.slot=sid
	h.x=slots[sid].x
	h.y=slots[sid].y
	slots[sid].hero=h.id
	drago_actions.append([floori(elapsed),"remove",old,h.id])
	drago_actions.append([floori(elapsed),"place",sid,h.id])
	status_event(h,"Resgatado")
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
	var expanded = []
	for row in pending:
		var count = D.SCOUT_GROUP_SIZE if row[2]=="scout" else 1
		for n in range(count):
			expanded.append([row[0]+n*D.SCOUT_GROUP_GAP,row[1],row[2]])
	pending = expanded
	pending.sort_custom(func(a,b):return a[0]<b[0])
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
	d.merge({"id":serial,"kind":kind,"hp_max":d.hp,"route":route,"p":0.0,"x":p[0],"y":p[1],"blocked":null,"bypass":[],"posture_blocked":[],"stun":0,"slow":0,"attack_at":elapsed+1,"control_at":0,"bleed_until":0,"bleed_at":0,"bleed":0,"bleed_owner":null,"weaken":0,"weaken_until":0,"passive_at":elapsed+5,"intent":{},"special_at":elapsed+4,"armor_until":0.0,"rush_until":0.0,"grapple_owner":null,"negative":{},"dots":{},"defense_chain":0,"defense_until":0.0},true)
	enemies.append(d)
	for h in active():
		if h.id == "yuina":
			xp(h,2)
			posture(h,"spawn")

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
			v.hp = minf(new_hp,v.hp*new_hp/float(old))
		v.hp_max = new_hp

func passive_note(h):
	var l = h.level
	return {"headshot":"+%d pp crítico · +%d%% dano crítico" % [l,2*l],"selfcontrol":"%d%%/s por estado mental" % l,"protection":"+%d%% atributos" % pyround((h.protection_multiplier-1)*100),"premonition":"%d%% contra golpe fatal" % (2*l),"cube":"+%d%% dano · 1%% PV por manual ofensiva" % (2*l),"teleport":"+%d pp Esquiva por Teletransporte" % (2*l),"fanatic":"+%d%% contra Místicos" % h.fanatic_bonus,"heroic":"+%d%% contra níveis superiores" % l}[h.passive]

func offensive(s):
	return s.kind not in ["heal","shield","buff","ritual","breath"]

func has_status(h,name):
	return h.negative.get(name,0)>elapsed

func add_status(h,status_name,duration):
	if h.slot != null and h.hp > 0:
		var before=h.negative.get(status_name,0)
		h.negative[status_name] = maxf(before,elapsed+duration)
		if before<=elapsed:
			tactics.status_applied+=1
		if disabled(h) or (status_name=="Medo" and ((not h.intent.is_empty() and not h.intent.basic and offensive(D.SKILLS[h.intent.skill])) or h.channel.get("mode","")=="grapple")):
			interrupt(h,true)
		status_event(h,status_name)
		sync_protection()

# The common reaction window is per defender, not per incoming enemy.
func defense_chance(unit,kind,base=false):
	var chance=float(unit.get(kind,0))
	if kind=="dodge" and unit.get("passive")=="teleport":
		chance+=2.0*unit.level
	if not base and unit.get("defense_until",0)>elapsed:
		chance*=pow(0.5,unit.get("defense_chain",0))
	return clampf(chance,0,100)

func register_defense(unit,kind):
	unit.defense_chain=(unit.defense_chain+1) if unit.defense_until>elapsed else 1
	unit.defense_until=elapsed+D.DEFENSE_WINDOW
	tactics.max_defense_chain=maxi(tactics.max_defense_chain,unit.defense_chain)
	var prefix="hero_" if unit.has("slot") else "enemy_"
	tactics[prefix+("dodges" if kind=="dodge" else "blocks")]+=1

# One roll for dodge, then a distinct conditional roll for block.
# Pure non-damaging techniques have nothing to block but may be dodged.
func defend(unit,move,can_block=true):
	var dodge=defense_chance(unit,"dodge")
	if not move.get("ignore_dodge",false) and dodge>0:
		var roll=rng.random()*100.0
		if roll<dodge:
			var teleport=unit.get("passive")=="teleport" and roll<dodge*2.0*unit.level/defense_chance(unit,"dodge",true)
			register_defense(unit,"dodge")
			if teleport:
				xp(unit,4)
				posture(unit,"evade")
				apply_strain(unit)
			return "teleport" if teleport else "dodge"
	var block=defense_chance(unit,"block")
	if can_block and not move.get("ignore_block",false) and block>0 and rng.random()*100.0<block:
		register_defense(unit,"block")
		return "block"
	return ""

func apply_block_damage(unit,dmg,result):
	if result!="block":
		return dmg
	var actual=dmg/3.0
	var key="hero_block_prevented" if unit.has("slot") else "enemy_block_prevented"
	tactics[key]+=dmg-actual
	return actual

func cleanse_dots(unit):
	var removed=false
	for name in ["Queimadura","Veneno"]:
		if unit.negative.has(name):
			unit.negative.erase(name)
			removed=true
		unit.dots.erase(name)
	return removed

func apply_dot(unit,name,duration,owner=null):
	if unit.hp<=0 or (unit.has("slot") and unit.slot==null):
		return false
	var existing=unit.dots.has(name) and has_status(unit,name)
	if name=="Veneno" and existing:
		return false
	var until=D.POISON_UNTIL_CLEANSED if name=="Veneno" else elapsed+duration
	if existing:
		unit.negative[name]=maxf(unit.negative[name],until)
	else:
		unit.negative[name]=until
		unit.dots[name]={"next":elapsed+1.0,"ticks":0,"owner":owner.id if owner!=null and owner.has("slot") else null}
		tactics.status_applied+=1
		tactics["burn_applications" if name=="Queimadura" else "poison_applications"]+=1
		status_event(unit,name)
	if unit.has("slot"):
		sync_protection()
	return not existing

func apply_dot_effects(unit,move,owner):
	if move.get("burn_chance",0)>0 and rng.random()*100<move.burn_chance:
		apply_dot(unit,"Queimadura",move.burn_duration,owner)
	if not has_status(unit,"Veneno") and move.get("poison_chance",0)>0 and rng.random()*100<move.poison_chance:
		apply_dot(unit,"Veneno",0,owner)

func dot_percent(unit,name):
	if name=="Queimadura":
		return D.BURN_PCT
	return D.POISON_START+D.POISON_STEP*unit.dots.get(name,{}).get("ticks",0)

func update_dots(unit):
	if unit.hp<=0:
		return
	var hero=unit.has("slot")
	for name in unit.dots.keys():
		if not unit.negative.has(name):
			unit.dots.erase(name)
			continue
		var dot=unit.dots[name]
		var until=unit.negative[name]
		if dot.next<=elapsed+0.000001 and dot.next<=until+0.000001:
			var damage=unit.hp_max*dot_percent(unit,name)/100.0
			dot.ticks+=1
			dot.next+=1.0
			var key=("burn_" if name=="Queimadura" else "poison_")+"damage_"+("hero" if hero else "enemy")
			if hero:
				direct_damage(unit,damage,name,key)
			else:
				var before=unit.hp
				unit.hp=maxf(0,before-damage)
				var actual=before-unit.hp
				tactics[key]+=actual
				status_event(unit,"−%.2f PV · %s"%[actual,name])
				if unit.hp<=0:
					if dot.owner!=null:
						kill_enemy(heroes[dot.owner],unit)
					else:
						total_abates+=1
			if unit.hp<=0:
				break
		if until<=elapsed:
			unit.negative.erase(name)
			unit.dots.erase(name)

func disabled(h):
	return has_status(h,"Paralisia") or has_status(h,"Pânico")

func personal_cost(h,s):
	var resource=s.get("resource","")
	return s.get("resource_cost",0) if resource!="" and h.has(resource) else 0

func resource_ready(h,s,mid):
	if h.id=="matt" and h.dropped_swords.has(mid):
		return false
	var resource=s.get("resource","")
	return resource=="" or h.get(resource,0)+0.000001>=personal_cost(h,s)

func pay_personal(h,s,mid):
	var resource=s.get("resource","")
	if not resource_ready(h,s,mid):
		return false
	if resource!="":
		var amount=personal_cost(h,s)
		h[resource]=maxf(0,h[resource]-amount)
		tactics[resource+"_spent"]+=amount
	return true

func action_ready(h,s,mid,basic=false):
	return h.slot!=null and h.hp>0 and not (s.kind=="ritual" and h.magic>=D.MAGIC_MAX) and not (s.kind=="breath" and h.shin>=D.SHIN_MAX) and not disabled(h) and h.retrieval.is_empty() and h.channel.is_empty() and (basic or not has_status(h,"Medo") or not offensive(s)) and initiative+0.000001>=s.cost and resource_ready(h,s,mid)

func action_block_reason(h,s,mid,basic=false):
	if s.kind=="ritual" and h.magic>=D.MAGIC_MAX:
		return "Magia cheia"
	if s.kind=="breath" and h.shin>=D.SHIN_MAX:
		return "Shin cheio"
	if not resource_ready(h,s,mid):
		if h.id=="matt" and h.dropped_swords.has(mid):
			return "Espada caída"
		return {"ammo":"Sem balas","shin":"Sem Shin","magic":"Sem Magia"}.get(s.get("resource",""),"Indisponível")
	if initiative+0.000001<s.cost:
		return "Sem Ini"
	if not h.retrieval.is_empty():
		return "Buscando espada"
	if disabled(h) or (not basic and has_status(h,"Medo") and offensive(s)):
		return "Impedida"
	if not h.channel.is_empty():
		return "Canalizando"
	return ""

func direct_damage(h,amount,label,stat=""):
	if amount<=0 or h.fallen or h.hp<=0:
		return 0
	var actual=min(h.hp,amount)
	h.hp-=actual
	h.damage_history.append([elapsed,actual])
	if stat!="":
		tactics[stat]+=actual
	if h.slot!=null:
		status_event(h,"−%.2f PV · %s"%[actual,label])
	if h.hp<=0:
		remove_hero(h)
	return actual

func next_strain_percent(h):
	return D.STRAIN_PERCENT*pow(2.0,maxi(0,h.strain_level-1)) if h.strain_until>elapsed else 0.0

func apply_strain(h):
	if h.fallen:
		return
	var damage_pct=next_strain_percent(h)
	h.strain_level=h.strain_level+1 if damage_pct>0 else 1
	h.strain_at=elapsed
	h.strain_until=elapsed+D.STRAIN_WINDOW+(h.strain_level-1)*D.STRAIN_STEP
	tactics.max_stress=maxi(tactics.max_stress,h.strain_level)
	if damage_pct>0:
		tactics.strain_events+=1
		direct_damage(h,max(1,ceili(h.hp_max*minf(100.0,damage_pct)/100.0)),"Estresse %d"%h.strain_level,"strain_damage")

func drop_sword(h):
	var mid=h.last_sword
	if mid=="" or not mid in D.SWORD_IDS or h.dropped_swords.has(mid):
		return
	var n=h.dropped_swords.size()
	var angle=(n*1.65+0.6)
	h.dropped_swords[mid]={"x":clampf(h.x+6.5*cos(angle),1,99),"y":clampf(h.y+6.5*sin(angle),1,74)}
	h.last_sword=""
	if not h.intent.is_empty() and h.intent.skill==mid:
		interrupt(h,true)
	tactics.swords_lost+=1
	status_event(h,"Espada caiu: "+D.SKILLS[mid].name)

func retrieve_sword(mid):
	var h=heroes.matt
	if estado!="EM_ONDA" or h.slot==null or h.fallen or disabled(h) or not h.dropped_swords.has(mid) or not h.retrieval.is_empty() or not h.channel.is_empty() or (not h.intent.is_empty() and not h.intent.basic):
		return false
	interrupt(h,true,false)
	var dest=h.dropped_swords[mid]
	var home=slots[h.slot]
	var duration=maxf(1.0,dist(home,dest)/maxf(3.0,h.speed/16.0))
	h.retrieval={"mid":mid,"from_x":home.x,"from_y":home.y,"x":dest.x,"y":dest.y,"half":duration,"progress":0.0,"start":elapsed,"end":elapsed+2*duration,"label":"Recuperar espada"}
	for e in enemies:
		if e.blocked==h.id:
			e.blocked=null
	status_event(h,"Buscando "+D.SKILLS[mid].name)
	return true

func update_retrieval(h):
	var q=h.retrieval
	if disabled(h):
		q.end+=STEP
		return
	q.progress=minf(q.half*2,q.progress+STEP)
	var t=q.progress/q.half
	var f=1.0-absf(1.0-t)
	h.x=lerpf(q.from_x,q.x,f)
	h.y=lerpf(q.from_y,q.y,f)
	if q.progress>=q.half*2:
		h.dropped_swords.erase(q.mid)
		h.retrieval={}
		tactics.swords_recovered+=1
		status_event(h,"Espada recuperada")

func restore_magic(h,amount):
	var restored=minf(D.MAGIC_MAX-h.magic,amount)
	h.magic+=restored
	tactics.magic_restored+=restored
	return restored

func ritual_tap():
	var h=heroes.liz
	if estado!="EM_ONDA" or h.slot==null or h.channel.get("mode","")!="ritual" or disabled(h) or elapsed+0.000001<h.channel.tap_at or h.magic>=D.MAGIC_MAX:
		return false
	h.channel.tap_at=elapsed+0.4
	var actual=restore_magic(h,h.channel.tap_magic)
	h.channel.restored+=actual
	tactics.ritual_taps+=1
	status_event(h,"+%.1f Magia"%actual)
	return true

# Fôlego pays out a fixed amount per unit of channel progress; taps only move progress.
func advance_breath(h,seconds):
	var q=h.channel
	var step=minf(seconds,q.duration-q.progress)
	var restored=minf(D.SHIN_MAX-h.shin,step*q.rate)
	h.shin+=restored
	q.restored+=restored
	tactics.breath_shin+=restored
	q.progress+=step
	q.start=elapsed-q.progress
	q.end=elapsed+q.duration-q.progress
	if q.progress>=q.duration-0.000001 or h.shin>=D.SHIN_MAX-0.000001:
		end_channel(h)
	return restored

func breath_tap():
	var h=heroes.james
	if estado!="EM_ONDA" or h.slot==null or h.channel.get("mode","")!="breath" or disabled(h) or elapsed+0.000001<h.channel.tap_at:
		return false
	h.channel.tap_at=elapsed+D.CHANNEL_TAP_INTERVAL
	tactics.breath_taps+=1
	var restored=advance_breath(h,D.BREATH_TAP_SECONDS)
	status_event(h,"+%.1f Shin"%restored)
	return true

func attack_damage(a,d,s,rank=1,spread=false):
	var m = rank_skill(s,rank)
	var modifier = 1.0
	if a.has("negative") and has_status(a,"Confusão"):
		modifier*=0.65
	if d.has("negative") and has_status(d,"Pânico"):
		modifier*=1.25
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
	posture(h,"kill")
	if h.passive=="fanatic" and e.type==D.MYSTIC:
		h.fanatic_bonus += h.level
		status_event(h,"Fanático +%d%%" % h.fanatic_bonus)

func hit(h,e,s,rank=1,spread=false,skill_id=""):
	if e.hp<=0:
		return {"damage":0,"connected":false}
	var m = rank_skill(s,rank)
	var defense=defend(e,m)
	var dodged=defense in ["dodge","teleport"]
	var result=attack_damage(h,e,m,1,spread) if not dodged else [0,false]
	var dmg=result[0]
	if e.armor_until>elapsed and not dodged:
		dmg=max(1,floori(dmg/2.0))
	dmg=apply_block_damage(e,dmg,defense)
	var before=e.hp
	e.hp=maxf(0,before-dmg)
	var actual=before-e.hp
	combat_event("hit",{"attacker":h.id,"target":e.id,"x":e.x,"y":e.y,"damage":actual,"defense":defense,"effect":m.effect,"skill":h.basic_id if skill_id=="" else skill_id,"from_x":h.x,"from_y":h.y,"critical":result[1],"type":m.type,"effectiveness":effectiveness(m.type,e.type)})
	if dodged:
		return {"damage":0,"connected":false}
	xp(h,{"krystal":2,"liz":2,"vikki":1,"yuina":1,"tenma":2,"cory":2,"matt":2,"james":1}[h.id])
	posture(h,"hit")
	if e.hp<=0:
		kill_enemy(h,e)
	else:
		if m.get("bleed_chance",0)>0 and rng.random()<m.bleed_chance/100.0:
			e.merge({"bleed_until":elapsed+m.bleed_duration,"bleed_at":elapsed+1.0,"bleed":m.bleed,"bleed_owner":h.id},true)
			status_event(e,"Ferido")
		if m.get("weaken",0)>0:
			e.weaken=m.weaken
			e.weaken_until=elapsed+m.duration
		apply_dot_effects(e,m,h)
	return {"damage":actual,"connected":true}

func interrupt(unit,is_hero,record=true):
	if unit.intent.is_empty() and (not is_hero or unit.channel.is_empty()):
		return false
	unit.intent={}
	if is_hero:
		end_channel(unit)
		if record:
			tactics.hero_interrupts+=1
	elif record:
		tactics.enemy_interrupts+=1
	if record:
		status_event(unit,"Interrompido!")
	return true

func end_channel(h):
	if not h.channel.is_empty():
		if h.channel.get("mode","")=="ritual" and h.channel.restored>=4:
			posture(h,"ritual")
			xp(h,6)
		for e in enemies:
			if e.grapple_owner==h.id:
				e.grapple_owner=null
		h.channel={}

func detach_hero(h):
	var sid=h.slot
	if sid==null:
		return
	interrupt(h,true,false)
	h.retrieval={}
	slots[sid].hero=null
	h.slot=null
	drago_actions.append([floori(elapsed),"remove",sid,h.id])
	for e in enemies:
		if e.blocked==h.id:
			e.blocked=null
	sync_protection()

func remove_hero(h):
	if h.fallen:
		return
	h.fallen=true
	h.hp=0
	tactics.deaths+=1
	detach_hero(h)
	event(h.name+" caiu definitivamente.")

func sync_shield(h):
	h.shield_layers=h.shield_layers.filter(func(layer):return layer.until>elapsed and layer.amount>0)
	h.shield=0
	h.shield_until=0.0
	for layer in h.shield_layers:
		h.shield+=layer.amount
		h.shield_until=maxf(h.shield_until,layer.until)

func protect(h,amount,seconds,owner=null):
	sync_shield(h)
	var actual=max(0,min(amount,ceili(h.hp_max*0.6)-h.shield))
	if actual>0:
		h.shield_layers.append({"owner":owner.id if owner!=null else h.id,"amount":actual,"until":elapsed+seconds})
		sync_shield(h)
		status_event(h,"Barreira %.0f s"%seconds)
	return actual

func heal_recent(h,limit):
	var loss=0
	for row in h.damage_history:
		if row[0]>=elapsed-4.0:
			loss+=row[1]
	var actual=min(limit,loss,h.hp_max-h.hp)
	if actual>0:
		h.hp+=actual
		# Consume the recovered loss, oldest first; do not heal the same damage twice.
		var left=actual
		for row in h.damage_history:
			if row[0]>=elapsed-4.0:
				var used=min(left,row[1])
				row[1]-=used
				left-=used
	return actual

func hurt(h,dmg,attacker=null,move=null,crit=false):
	if h.hp<=0 or h.slot==null:
		return 0
	var defense=defend(h,move) if move!=null else ""
	if defense in ["dodge","teleport"]:
		combat_event("hit",{"attacker":attacker.id if attacker!=null else null,"target":h.id,"x":h.x,"y":h.y,"damage":0,"defense":defense,"effect":move.effect,"skill":attacker.basic_id if attacker!=null else "","from_x":attacker.x if attacker!=null else h.x,"from_y":attacker.y if attacker!=null else h.y,"critical":false,"type":move.type,"effectiveness":1})
		return 0
	dmg=apply_block_damage(h,dmg,defense)
	var barrier = min(h.shield,dmg)
	var remaining = dmg-barrier
	var y = heroes.yuina
	if remaining>=h.hp and y.slot!=null and y.hp>0 and rng.random()<0.02*y.level:
		xp(y,8)
		posture(y,"prevent")
		for unit in ([h] if h.id==y.id else [h,y]):
			status_event(unit,"Premonição")
		if defense=="block":
			status_event(h,"Bloqueio")
		event("Yuina: Premonição protegeu "+h.name+"!")
		apply_strain(y)
		return 0
	var unabsorbed=dmg
	var tenma_broken=false
	for layer in h.shield_layers:
		if unabsorbed<=0:
			break
		var absorbed=min(layer.amount,unabsorbed)
		layer.amount-=absorbed
		unabsorbed-=absorbed
		if absorbed>0:
			posture(heroes[layer.owner],"protect")
			if layer.owner=="tenma" and layer.amount<=0:
				tenma_broken=true
	sync_shield(h)
	if tenma_broken and unabsorbed>0 and h.id!="tenma":
		direct_damage(heroes.tenma,unabsorbed,"Sobrecarga da barreira","feedback_damage")
	var before=h.hp
	h.hp=max(0,before-remaining)
	var actual=before-h.hp
	if tenma_broken and h.id=="tenma":
		tactics.feedback_damage+=actual
	if actual>0:
		h.damage_history.append([elapsed,actual])
	combat_event("hit",{"attacker":attacker.id if attacker!=null else null,"target":h.id,"x":h.x,"y":h.y,"damage":actual,"defense":defense,"effect":move.effect if move!=null else "impact","skill":attacker.basic_id if attacker!=null else "","from_x":attacker.x if attacker!=null else h.x,"from_y":attacker.y if attacker!=null else h.y,"critical":crit,"type":move.type if move!=null else D.PHYSICAL,"effectiveness":effectiveness(move.type,h.type) if move!=null else 1})
	if actual>0 and h.id=="vikki":
		xp(h,max(1,int(actual/3.0)))
		posture(h,"hurt")
	if h.hp<=0:
		remove_hero(h)
	elif crit and actual>0 and h.id=="matt":
		drop_sword(h)
	if h.hp>0 and move!=null and actual>0 and move.get("status_chance",0)>0 and rng.random()<move.status_chance/100.0:
		add_status(h,move.status_name,move.status_duration)
	if h.hp>0 and move!=null and actual>0:
		apply_dot_effects(h,move,attacker)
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
	return elapsed+0.000001>=m.ready_at and (h.intent.is_empty() or h.intent.basic) and action_ready(h,rank_skill(D.SKILLS[m.id],m.level),m.id)

func valid_target(h,m,target):
	var s=rank_skill(D.SKILLS[m.id],m.level)
	if s.target=="self":
		return h if target==h.id else null
	if s.target=="ally":
		var ally_id=target[0] if s.get("relocate",false) and target is Array and target.size()==2 else target
		var a=heroes.get(ally_id) if ally_id is String else null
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
	if s.get("relocate",false) and (not target is Array or target.size()!=2 or not slots.has(target[1]) or slots[target[1]].hero!=null):
		return false
	if not spend(s.cost,"spent_manual"):
		return false
	pay_personal(h,s,mid)
	m.ready_at=elapsed+s.windup+cooldown(s.cd,effective_stat(h,"speed"))
	h.intent={"skill":mid,"rank":m.level,"target":target,"start":elapsed,"end":elapsed+s.windup,"label":s.name,"basic":false,"x":a.x,"y":a.y}
	drago_casts.append([floori(elapsed),hid,mid,target[0] if s.get("relocate",false) else target])
	status_event(h,"Preparando "+s.name)
	return true

func enemy_control(h,e,s):
	var duration=s.duration
	var kind=s.kind
	var controlled=false
	if kind=="slow":
		controlled=e.slow<=elapsed and e.blocked==null and e.grapple_owner==null
		e.slow=maxf(e.slow,elapsed+duration)
		if controlled:
			status_event(e,"Lento")
	elif elapsed>=e.control_at and e.grapple_owner==null:
		controlled=true
		var end=elapsed+(minf(3,duration) if e.kind=="boss" else duration)
		# Every nontrivial control has a brief recovery window; heavy defenders resist displacement.
		e.control_at=end+(5 if e.kind=="boss" else (3 if e.kind in ["construct","elite"] else 1.5))
		if kind!="stun":
			var knock=s.knock*(0.5 if e.kind in ["construct","elite","boss"] else 1.0)
			e.p=maxf(0,e.p-knock)
			var p=point(e.route,e.p)
			e.x=p[0]
			e.y=p[1]
			e.blocked=null
		e.stun=maxf(e.stun,end)
		status_event(e,"Atordoado")
		if interrupt(e,false):
			posture(h,"interrupt")
	elif kind!="slow":
		status_event(e,"Resistiu")
	if controlled:
		posture(h,"control")
	return controlled

func resolve_hero(h):
	var i=h.intent
	h.intent={}
	var mid=i.skill
	var s=rank_skill(D.SKILLS[mid],i.rank)
	var a=valid_target(h,{"id":mid,"level":i.rank},i.target)
	if a==null or (s.get("relocate",false) and slots[i.target[1]].hero!=null):
		tactics.fizzles+=1
		status_event(h,"Alvo perdido")
		return
	if h.id=="matt" and s.get("sword",false):
		h.last_sword=mid
	if s.get("strain",false):
		apply_strain(h)
		if h.fallen:
			return
	if i.basic:
		hit(h,a,s,1,false,mid)
		return
	var power=s.power
	var duration=s.duration
	var kind=s.kind
	var targets=[]
	if s.target=="enemy":
		targets=[a]
	elif s.target in ["area","self"]:
		targets=enemies.filter(func(e):return e.hp>0 and dist(a,e)<=s.radius)
	if kind=="ritual":
		h.channel={"mode":"ritual","start":elapsed,"end":elapsed+duration,"label":s.name,"rate":s.magic_rate,"tap_magic":s.tap_magic,"tap_at":elapsed,"restored":0.0}
	elif kind=="breath":
		h.channel={"mode":"breath","start":elapsed,"end":elapsed+duration,"duration":float(duration),"progress":0.0,"label":s.name,"rate":s.shin_rate,"tap_at":elapsed,"restored":0.0}
	elif s.has("trap_time"):
		traps.append({"x":a.x,"y":a.y,"owner":h.id,"rank":i.rank,"until":elapsed+s.trap_time,"radius":s.radius})
		status_event(h,"Armadilha instalada")
	elif kind in ["heal","shield","buff"]:
		var actual=0
		if kind=="heal":
			if s.has("rewind_window"):
				actual=heal_recent(a,power)
			else:
				actual=min(power,a.hp_max-a.hp)
				a.hp+=actual
			status_event(a,"+%d PV"%actual)
		elif kind=="shield":
			actual=protect(a,power,s.get("shield_time",5),h)
			if s.get("relocate",false):
				var threatened=count_blocked(a)>0 or enemies.any(func(e):return e.hp>0 and not e.intent.is_empty() and e.intent.target==a.id)
				if relocate_hero(a,i.target[1]):
					if threatened:
						posture(h,"rescue")
					actual=max(actual,1)
		else:
			actual=power
			a.buff=power
			a.buff_until=elapsed+duration
		var cleaned=false
		if s.get("cleanse",false) and not a.negative.is_empty():
			a.negative={}
			a.dots={}
			cleaned=true
		elif s.get("cleanse_dot",false):
			cleaned=cleanse_dots(a)
		if cleaned:
			sync_protection()
			status_event(a,"Purificado")
			actual=max(actual,1)
		if actual>0:
			xp(h,8+min(10,int(actual/10.0)))
			if kind=="heal" or (kind=="buff" and enemies.any(func(e):return e.hp>0 and dist(a,e)<=a.range)) or s.get("cleanse",false):
				posture(h,"support")
	else:
		if kind=="dome":
			protect(h,s.barrier,s.get("shield_time",4))
		for e in targets:
			var contact=hit(h,e,s,1,targets.size()>1,mid) if power>0 else {"damage":0,"connected":defend(e,s,false)!="dodge"}
			if not contact.connected:
				if power==0:
					status_event(e,"Esquiva")
				continue
			var actual=contact.damage
			if e.hp<=0:
				continue
			if kind in ["slow","stun","knockback","dome"]:
				xp(h,4)
				var controlled=enemy_control(h,e,s)
				if s.has("channel") and controlled:
					# Hold both participants; interruption releases the grapple.
					h.channel={"mode":"grapple","target":e.id,"end":elapsed+(minf(3,duration) if e.kind=="boss" else duration),"start":elapsed,"label":s.name}
					e.grapple_owner=h.id
					e.stun=elapsed
			if kind=="drain":
				h.hp=min(h.hp_max,h.hp+floori(actual*s.drain/100.0))
		if not targets.is_empty():
			xp(h,4)
	event(h.name+": "+s.name)
	combat_event("cast",{"hero":h.id,"skill":mid,"x":a.x,"y":a.y,"effect":s.effect,"from_x":h.x,"from_y":h.y,"target_kind":s.target})
	if s.target in ["enemy","area","self"] and power>0 and kind not in ["heal","shield","buff"]:
		recoil(h,s.get("recoil",0)+(1 if h.passive=="cube" else 0))

func update_traps():
	for trap in traps.duplicate():
		if trap.until<=elapsed:
			traps.erase(trap)
			continue
		var targets=enemies.filter(func(e):return e.hp>0 and e.kind!="drone" and dist(trap,e)<=trap.radius)
		if targets.is_empty():
			continue
		traps.erase(trap)
		tactics.trap_triggers+=1
		var owner=heroes[trap.owner]
		var s=rank_skill(D.SKILLS.trap,trap.rank)
		posture(owner,"trap")
		status_event(targets[0],"Armadilha!")
		for e in targets:
			var contact=hit(owner,e,s,1,targets.size()>1,"trap")
			if e.hp>0 and contact.connected:
				enemy_control(owner,e,s)

func enemy_target(e,nearby):
	var best=null
	var score=-INF
	for h in nearby:
		# Flexible attackers exploit windups and injured, unprotected targets.
		var value= -dist(e,h)+12*(1-h.hp/float(h.hp_max))-0.35*h.shield
		if e.kind in ["whip","sniper","drone","boss"] and (not h.intent.is_empty() or not h.channel.is_empty()):
			value+=18
		if value>score:
			best=h
			score=value
	return best

func begin_enemy(e,label,mode,seconds,target=null):
	e.intent={"label":label,"mode":mode,"start":elapsed,"end":elapsed+seconds,"target":target.id if target!=null else null,"x":target.x if target!=null else e.x,"y":target.y if target!=null else e.y}
	if mode!="basic":
		status_event(e,label)

func enemy_special(e,nearby):
	if elapsed<e.special_at:
		return false
	var h=enemy_target(e,nearby)
	if e.kind=="boss" and e.hp<e.hp_max*0.78:
		begin_enemy(e,"Autorreparo","repair",2.4)
		e.special_at=elapsed+12
	elif e.kind in ["elite","construct"] and e.hp<e.hp_max*0.85:
		begin_enemy(e,"Blindagem","armor",1.4)
		e.special_at=elapsed+12
	elif e.kind=="whip" and h!=null and (not h.intent.is_empty() or not h.channel.is_empty()):
		begin_enemy(e,"Interrupção","interrupt",0.8,h)
		e.special_at=elapsed+8
	elif e.kind in ["sniper","drone","boss"] and h!=null:
		begin_enemy(e,"Disparo carregado","heavy",2.0,h)
		e.special_at=elapsed+10
	elif e.kind in ["guard","construct","elite"] and h!=null:
		begin_enemy(e,"Investida","charge",1.4,h)
		e.special_at=elapsed+10
	elif e.kind=="scout" and enemies.filter(func(a):return a.hp>0 and dist(a,e)<=9).size()>=3:
		begin_enemy(e,"Formação de avanço","formation",1.4)
		e.special_at=elapsed+14
	else:
		return false
	return true

func resolve_enemy(e):
	var i=e.intent
	e.intent={}
	match i.mode:
		"repair":
			var actual=min(e.hp_max-e.hp,ceili(e.hp_max*(0.06 if e.bleed_until>elapsed else 0.12)))
			e.hp+=actual
			status_event(e,"+%d PV"%actual)
		"armor":
			e.armor_until=elapsed+5
			status_event(e,"Blindado")
		"formation":
			for a in enemies:
				if a.hp>0 and dist(e,a)<=10:
					a.rush_until=elapsed+4
			status_event(e,"Avançar!")
		_:
			var h=heroes.get(i.target)
			var sk=D.SKILLS[e.basic_id].duplicate()
			if h==null or h.slot==null or h.hp<=0 or dist(e,h)>sk.range+2:
				status_event(e,"Alvo perdido")
				return
			if i.mode in ["heavy","charge"]:
				sk.power=roundi(sk.power*1.5)
			if i.mode=="interrupt":
				sk.power=roundi(sk.power*0.7)
			if i.mode in ["interrupt","charge"]:
				sk.status_chance=100
				sk.status_name="Paralisia"
				sk.status_duration=1.8
				if i.mode=="charge" and e.kind=="elite":
					sk.status_name="Medo"
					sk.status_duration=3.0
			if i.mode=="heavy" and e.kind=="boss":
				sk.status_chance=45
				sk.status_name="Pânico"
				sk.status_duration=2.0
			var result=attack_damage(e,h,sk)
			hurt(h,result[0],e,sk,result[1])

func update_enemy(e):
	if e.hp<=0:
		return
	if e.grapple_owner!=null:
		var owner=heroes[e.grapple_owner]
		if owner.slot!=null and not owner.channel.is_empty() and owner.channel.end>elapsed and dist(owner,e)<=14:
			return
		e.grapple_owner=null
	if e.stun>elapsed:
		return
	if not e.intent.is_empty():
		if elapsed+0.000001>=e.intent.end:
			resolve_enemy(e)
		return
	var sk=D.SKILLS[e.basic_id]
	var nearby=[]
	if e.ranged:
		nearby=active().filter(func(h):return dist(h,e)<=sk.range)
	else:
		var h=heroes.get(e.blocked)
		if h==null or h.slot==null or dist(e,h)>11:
			e.blocked=null
		if e.blocked==null:
			var candidates=active().filter(func(a):return dist(a,e)<=8.5 and a.id not in e.bypass and a.retrieval.is_empty())
			candidates.sort_custom(func(a,b):return dist(a,e)<dist(b,e))
			for a in candidates:
				if count_blocked(a)>=D.MAX_BLOCK:
					e.bypass.append(a.id)
					continue
				e.blocked=a.id
				xp(a,5 if a.id in ["vikki","james"] else 1)
				if a.id not in e.posture_blocked:
					e.posture_blocked.append(a.id)
					posture(a,"block")
				break
		if e.blocked!=null:
			nearby=[heroes[e.blocked]]
	if enemy_special(e,nearby):
		e.attack_at=elapsed+cooldown(sk.cd,e.speed)
		return
	if not nearby.is_empty() and elapsed+0.000001>=e.attack_at:
		begin_enemy(e,sk.name,"basic",sk.windup,enemy_target(e,nearby))
		e.attack_at=elapsed+sk.windup+cooldown(sk.cd,e.speed)
		return
	if not e.ranged and e.blocked!=null:
		return
	e.p+=e.move_speed*STEP*(0.45 if e.slow>elapsed else 1.0)*(1.4 if e.rush_until>elapsed else 1.0)
	var p=point(e.route,e.p)
	e.x=p[0]
	e.y=p[1]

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
	gain_initiative(STEP*D.INITIATIVE_REGEN)
	if next_wave_at!=null and elapsed>=next_wave_at:
		onda_idx+=1
		start_wave()
	while not pending.is_empty() and pending[0][0]<=elapsed:
		var row=pending.pop_front()
		spawn(row[2],row[1])
	for h in heroes.values():
		update_dots(h)
		sync_shield(h)
		if not h.fallen and h.id in ["vikki","james"] and h.channel.get("mode","")!="breath":
			h.shin=minf(D.SHIN_MAX,h.shin+STEP*D.SHIN_REGEN)
		if h.strain_level>0 and h.strain_until<=elapsed:
			h.strain_level=0
		h.damage_history=h.damage_history.filter(func(row):return row[0]>=elapsed-4.0)
		for key in h.negative.keys():
			if h.negative[key]<=elapsed:
				h.negative.erase(key)
		if h.slot!=null and h.passive=="selfcontrol" and whole_second:
			for key in h.negative.keys():
				if key in D.MENTAL and rng.random()<0.01*h.level:
					h.negative.erase(key)
					status_event(h,"Autocontrole")
					posture(h,"support")
	sync_protection()
	for e in enemies:
		update_dots(e)
		if e.hp>0 and e.bleed_until>=elapsed and e.bleed_owner!=null and elapsed+0.000001>=e.bleed_at:
			e.bleed_at+=1.0
			var owner_hero=heroes[e.bleed_owner]
			var before=e.hp
			e.hp=max(0,before-e.bleed)
			combat_event("hit",{"attacker":null,"target":e.id,"x":e.x,"y":e.y,"damage":before-e.hp,"effect":"impact","critical":false,"type":D.PHYSICAL,"effectiveness":1})
			if e.hp<=0:
				kill_enemy(owner_hero,e)
	for h in active():
		if not h.retrieval.is_empty():
			update_retrieval(h)
			continue
		if not h.channel.is_empty():
			if h.channel.get("mode","")=="breath":
				advance_breath(h,STEP)
				continue
			if h.channel.get("mode","")=="ritual":
				h.channel.restored+=restore_magic(h,h.channel.rate*STEP)
				if h.channel.end<=elapsed or h.magic>=D.MAGIC_MAX:
					end_channel(h)
				continue
			if h.channel.end<=elapsed or not enemies.any(func(e):return e.id==h.channel.target and e.hp>0 and dist(h,e)<=14):
				end_channel(h)
			else:
				continue
		if not h.intent.is_empty():
			if elapsed+0.000001>=h.intent.end:
				resolve_hero(h)
			continue
		var m=rank_skill(D.SKILLS[h.basic_id],h.basic_level)
		var targets=enemies.filter(func(e):return e.hp>0 and dist(h,e)<=m.range)
		if not targets.is_empty() and elapsed+0.000001>=h.basic_at and not hold_basics and action_ready(h,m,h.basic_id,true) and spend(m.cost,"spent_basic"):
			pay_personal(h,m,h.basic_id)
			var best=targets[0]
			for e in targets:
				if e.p/route_cache[e.route][1]>best.p/route_cache[best.route][1]:
					best=e
			h.intent={"skill":h.basic_id,"rank":h.basic_level,"target":best.id,"start":elapsed,"end":elapsed+m.windup,"label":m.name,"basic":true,"x":best.x,"y":best.y}
			h.basic_at=elapsed+m.windup+cooldown(m.cd,effective_stat(h,"speed"))
	enemies=enemies.filter(func(e):return e.hp>0)
	update_traps()
	for e in enemies:
		update_enemy(e)
	update_traps()
	enemies=enemies.filter(func(e):return e.hp>0)

	var arrived=enemies.filter(func(e):return e.p>=route_cache[e.route][1])
	for e in arrived:
		vidas=max(0,vidas-e.cost)
		total_fugas+=1
	enemies=enemies.filter(func(e):return e.p<route_cache[e.route][1])
	if vidas<=0:
		defeat_reason="base"
		estado="DERROTA"
	elif heroes.values().all(func(h):return h.fallen):
		defeat_reason="roster"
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
			threat+=D.ENEMY[k].cost*(D.SCOUT_GROUP_SIZE if k=="scout" else 1)
	for row in pending:
		threat+=D.ENEMY[row[2]].cost
	threat+=accurate_sum(enemies.map(func(e):return e.cost*e.hp/float(e.hp_max)))
	threat/=float(D.TOTAL_THREAT)
	if estado=="VITORIA":
		threat=0.0
	var a=(vidas/20.0)*readiness-threat
	drago_trace.append([tick,vidas,round6(readiness),round6(threat),round6(a)])
	initiative_trace.append([tick,roundi(initiative*10)/10.0,active().size()])

func view_skill(h,mid,level,ready_at,available=false):
	var s=rank_skill(D.SKILLS[mid],level).duplicate()
	s.merge({"id":mid,"level":level,"base_cd":s.cd,"cd":cooldown(s.cd,effective_stat(h,"speed")),"remaining":max(0,ready_at-elapsed),"available":available},true)
	return s

func ready_hero(h):
	return h.moves.any(func(m):return is_ready(h,m))

func drago():
	return {"trace":drago_trace,"waves":drago_waves,"offers":drago_offers,"choices":drago_choices,"actions":drago_actions,"casts":drago_casts,"truncated":drago_truncated,"tactics":tactics,"initiativeTrace":initiative_trace,"defeatReason":defeat_reason}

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
		item.deploy_wait=maxf(0,D.DEPLOY_COST-initiative)
		hs.append(item)
	return {"seed":seed_value,"tick":tick,"elapsed":elapsed,"estado":estado,"vidas":vidas,"wave":onda_idx+1,"heroes":hs,"slots":slots.values(),"enemies":enemies,"routes":D.ROUTES,"initiative":initiative,"hold_basics":hold_basics,"deploy_wait":maxf(0,D.DEPLOY_COST-initiative),"draft":draft_opcoes,"draft_hero":draft_hero,"events":events,"logs":log_events,"kills":total_abates,"escapes":total_fugas,"drago":drago()}
