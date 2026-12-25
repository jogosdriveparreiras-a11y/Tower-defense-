extends SceneTree
## Políticas fixas para economia por estrela, Fôlego e estresse cumulativo (v6).
const E = preload("res://core/engine.gd")
const D = preload("res://core/data.gd")
const RNG = preload("res://core/rng.gd")
const AGENTS = {
"baseline":["Só básicos, implantação imediata",["vikki","krystal","liz","matt","tenma","james","cory","yuina"]],
"random":["Aleatório oportunista",null],
"burst":["Gasto imediato / dano",["james","liz","vikki","tenma","krystal","cory","yuina","matt"]],
"sustain":["Proteção reativa",["vikki","james","tenma","yuina","krystal","matt","liz","cory"]],
"control":["Interrupção e fluxo",["tenma","vikki","yuina","cory","liz","james","krystal","matt"]],
"mobile":["Rotação e resgate",["cory","yuina","tenma","krystal","matt","james","vikki","liz"]],
"heuristic":["Reserva de Iniciativa",["james","liz","vikki","tenma","krystal","matt","cory","yuina"]],
"lookahead":["Antecipação e economia",["james","liz","vikki","tenma","krystal","cory","yuina","matt"]]}
const PREF=["S1","S3","S2","S7","S4","S8","S5","S6"]
const DRAFT_WEIGHTS={"burst":{"damage":14,"drain":12},"sustain":{"heal":17,"shield":15,"dome":12},"control":{"stun":18,"slow":16,"knockback":15},"mobile":{"knockback":18,"heal":13},"heuristic":{"damage":10,"heal":12,"stun":12,"shield":10},"lookahead":{"damage":13,"slow":14,"shield":12}}
const ACTION_WEIGHTS={"burst":{"damage":1.8,"drain":1.7},"sustain":{"heal":2.3,"shield":2.2,"dome":2},"control":{"stun":2.4,"slow":2,"knockback":2.5},"mobile":{"knockback":2.2,"heal":1.7},"heuristic":{"damage":1.2,"heal":1.2,"stun":1.2,"slow":1.2,"shield":1.2},"lookahead":{"knockback":1.7,"slow":1.5,"heal":1.6,"damage":1.3}}

func _initialize():
	var args=OS.get_cmdline_user_args()
	if args.size()<3:
		printerr("usage: godot --headless --path godot --script res://tools/benchmark.gd -- VERSION COUNT /absolute/out")
		quit(2)
		return
	var release=args[0]
	var count=int(args[1])
	var out=FileAccess.open(args[2],FileAccess.WRITE)
	if out==null:
		printerr("cannot open output")
		quit(2)
		return
	var chosen=AGENTS.keys() if args.size()<4 else [args[3]]
	for agent in chosen:
		for seed_number in range(1,count+1):
			var row=run_game(agent,seed_number,release)
			out.store_line(JSON.stringify(row,"",false,true))
	out.close()
	print("%s: %d partidas Godot"%[release,count*chosen.size()])
	quit()

func reserve_exists(g):
	return g.heroes.values().any(func(h):return not h.fallen and h.slot==null)

func threat_to(g,h):
	var value=0.0
	for e in g.enemies:
		if not e.intent.is_empty() and e.intent.target==h.id:
			value+=3.0 if e.intent.mode in ["heavy","charge","interrupt"] else 1.0
	return value

func deploy(g,policy,order,rng):
	if policy in ["mobile","lookahead"] and g.initiative>=30 and reserve_exists(g):
		for h in g.active():
			if ((h.hp<h.hp_max*0.30 and threat_to(g,h)>0) or (h.id=="krystal" and h.ammo==0)) and h.intent.is_empty():
				g.withdraw_hero(h.id)
				break
	if g.active().size()>=D.MAX_ACTIVE:
		return
	# Tactical policies sometimes leave a reserve for an incoming route rather than
	# instantly consuming the last available initiative with no threat.
	if policy in ["heuristic","lookahead"] and not g.active().is_empty() and g.initiative<24:
		if g.enemies.is_empty() or not g.enemies.any(func(e):return not g.active().any(func(h):return E.dist(h,e)<h.range+5)):
			return
	var slots=g.slots.values().filter(func(s):return s.hero==null)
	var eligible=[]
	for hid in order:
		if slots.any(func(s):return g.can_deploy(hid,s.id)):
			eligible.append(hid)
	if slots.is_empty() or eligible.is_empty():
		return
	var hid=eligible[0]
	if policy in ["mobile","lookahead","heuristic"]:
		for candidate in eligible:
			if g.heroes[candidate].hp>=g.heroes[candidate].hp_max*0.5 and (candidate!="krystal" or g.heroes[candidate].ammo>0):
				hid=candidate
				break
	if policy=="random":
		g.place_hero(rng.choice(slots).id,rng.choice(eligible))
		return
	var slot=slots[0]
	if g.elapsed==0:
		slot=g.slots["S3" if policy=="control" else "S2"]
	else:
		var best_score=-INF
		var best_secondary=-INF
		for s in slots:
			var priority=-PREF.find(s.id)
			var secondary=priority
			if policy=="lookahead":
				priority=E.accurate_sum(g.enemies.map(func(e):return max(0.0,30-E.dist(s,e))*(1+e.p/100.0)))+(8 if s.id in ["S2","S3","S7"] else 0)-PREF.find(s.id)
			elif policy=="sustain":
				var allies=g.active()
				priority=0.0 if allies.is_empty() else -INF
				for a in allies:
					priority=max(priority,-E.dist(s,a))
			if priority>best_score or (policy=="sustain" and priority==best_score and secondary>best_secondary):
				best_score=priority
				best_secondary=secondary
				slot=s
	g.place_hero(slot.id,hid)

func choose(g,agent,rng):
	if agent in ["baseline","random"]:
		return rng.randrange(g.draft_opcoes.size())
	var best_index=0
	var best_score=-INF
	for i in range(g.draft_opcoes.size()):
		var c=g.draft_opcoes[i]
		var mid=c.man_id
		var score=0
		if mid=="vitality":
			score=9 if agent=="sustain" else 3
		elif mid=="power":
			score=8 if agent=="burst" else 5
		else:
			score=DRAFT_WEIGHTS[agent].get(D.SKILLS[mid].kind,7)+(3 if c.kind=="nova" else 0)
			if agent in ["heuristic","lookahead"] and c.kind!="nova":
				# Consider the extra recurring cost of improving a frequently used attack.
				score-=3 if mid==g.heroes[c.hero_id].basic_id else 1
		if score>best_score:
			best_index=i
			best_score=score
	return best_index

func actions(g,policy,rng):
	if policy=="baseline":
		return
	var tactical=policy in ["sustain","control","mobile","heuristic","lookahead"]
	var liz=g.heroes.liz
	if liz.slot!=null and liz.channel.get("mode","")=="ritual" and (tactical or policy=="burst" or rng.random()<0.5):
		g.ritual_tap()
	var james=g.heroes.james
	if james.slot!=null and james.channel.get("mode","")=="breath" and (tactical or policy=="burst" or rng.random()<0.5):
		g.breath_tap()
	var matt=g.heroes.matt
	if matt.slot!=null and not matt.dropped_swords.is_empty() and (not tactical or matt.dropped_swords.has(matt.basic_id) or matt.hp>matt.hp_max*0.45):
		var sword=matt.basic_id if matt.dropped_swords.has(matt.basic_id) else matt.dropped_swords.keys()[0]
		if not tactical or threat_to(g,matt)<2:
			g.retrieve_sword(sword)
	var options=[]
	for h in g.active():
		for m in h.moves:
			if not g.is_ready(h,m):
				continue
			var sk=E.rank_skill(D.SKILLS[m.id],m.level)
			var kind=sk.kind
			if tactical and sk.get("strain",false) and g.next_strain_percent(h)>0 and (g.next_strain_percent(h)>=8 or h.hp<h.hp_max*0.35):
				continue
			if tactical and kind=="ritual" and h.magic>12:
				continue
			if tactical and kind=="breath" and (h.shin>12 or threat_to(g,h)>2):
				continue
			if tactical and sk.has("trap_time") and g.enemies.all(func(e):return e.kind=="drone"):
				continue
			if sk.target=="enemy":
				for e in g.enemies:
					if g.valid_target(h,m,e.id)==null:
						continue
					var score=min(e.hp,sk.power)*(1+e.p/100.0)/12.0+(6 if kind in ["stun","knockback"] and e.blocked==null else 0)
					if tactical:
						var controls=kind in ["stun","knockback"]
						if controls and not e.intent.is_empty() and e.intent.end>=g.elapsed+sk.windup and e.control_at<=g.elapsed:
							score+=18 if e.intent.mode!="basic" else 5
						if controls and (e.stun>g.elapsed+sk.windup or e.control_at>g.elapsed+sk.windup):
							score*=0.2
						if m.id=="remote" and e.intent.is_empty() and e.p<g.route_cache[e.route][1]*0.8 and not g.active().any(func(ally):return E.dist(ally,e)<=ally.range and ally.id!=h.id):
							score=0.0
						if e.armor_until>g.elapsed+sk.windup and not controls:
							score*=0.35
						if sk.get("poison_chance",0)>0:
							score+=0 if g.has_status(e,"Veneno") else 12*e.hp/float(e.hp_max)*(1.0-e.p/g.route_cache[e.route][1])
						if sk.get("burn_chance",0)>0 and not g.has_status(e,"Queimadura"):
							score+=sk.burn_duration*e.hp/float(e.hp_max)
						if sk.get("ignore_dodge",false):
							score+=g.defense_chance(e,"dodge")/10.0
						if sk.get("ignore_block",false):
							score+=g.defense_chance(e,"block")/15.0
						if kind=="drain":
							score+=8*(1-h.hp/float(h.hp_max))
					options.append([score,h.id,m.id,e.id,kind,sk.cost])
			elif sk.target=="area":
				for e in g.enemies:
					var target=[e.x,e.y]
					if tactical and sk.has("trap_time"):
						var p=g.point(e.route,e.p+e.move_speed*2.5)
						target=[p[0],p[1]]
					if g.valid_target(h,m,target)==null:
						continue
					var contributions=[]
					for a in g.enemies:
						if E.dist({"x":target[0],"y":target[1]},a)<=sk.radius and (not sk.has("trap_time") or a.kind!="drone"):
							contributions.append(min(a.hp,sk.power)/12.0+(5 if kind in ["stun","slow","knockback"] else 0))
					var score=E.accurate_sum(contributions)
					if tactical and sk.has("trap_time") and g.traps.any(func(t):return E.dist(t,{"x":target[0],"y":target[1]})<sk.radius):
						score*=0.15
					options.append([score,h.id,m.id,target,kind,sk.cost])
			else:
				for a in ([h] if sk.target=="self" else g.active()):
					if g.valid_target(h,m,a.id)==null:
						continue
					var score=0.0
					var target=a.id
					if kind=="ritual":
						score=(D.MAGIC_MAX-h.magic)*0.65
					elif kind=="breath":
						score=minf(D.SHIN_MAX-h.shin,sk.duration*sk.shin_rate)*0.85
					elif kind=="heal":
						var missing=a.hp_max-a.hp
						if sk.has("rewind_window"):
							var recent=0
							for row in a.damage_history:
								recent+=row[1]
							missing=min(missing,recent)
						score=min(missing,sk.power)/5.0
					elif kind=="shield":
						if tactical:
							score=threat_to(g,a)*7-a.shield/8.0
						else:
							score=(1-a.hp/float(a.hp_max))*11+g.count_blocked(a)*3-a.shield/30.0
						if sk.get("relocate",false):
							var free=g.slots.values().filter(func(s):return s.hero==null)
							if free.is_empty():
								continue
							var safest=free[0]
							var safe=-INF
							for slot in free:
								var rating=0.0
								for e in g.enemies:
									rating+=minf(35,E.dist(e,slot))
								if rating>safe:
									safest=slot
									safe=rating
							target=[a.id,safest.id]
							score+=10*(1-a.hp/float(a.hp_max)) if tactical else 1
							if tactical and threat_to(g,a)==0:
								score*=0.25
					elif kind=="buff":
						score=8 if a.buff_until<=g.elapsed and g.enemies.any(func(e):return E.dist(e,a)<=a.range) else 0
					else:
						var near=g.enemies.filter(func(e):return E.dist(e,a)<=sk.radius)
						score=near.size()*8
						if tactical:
							for e in near:
								if not e.intent.is_empty() and e.intent.end>=g.elapsed+sk.windup:
									score+=10
					if tactical and (sk.get("cleanse",false) or sk.get("cleanse_dot",false)):
						if g.has_status(a,"Veneno"):
							score+=12+g.dot_percent(a,"Veneno")*2
						if g.has_status(a,"Queimadura"):
							score+=8
					options.append([score,h.id,m.id,target,kind,sk.cost])
	if options.is_empty():
		return
	if policy=="random":
		if rng.random()<0.45:
			var c=rng.choice(options)
			g.cast(c[1],c[2],c[3])
		return
	if policy=="burst":
		# Deliberately greedy: cast every affordable available move at first valid
		# target even when the effect is not needed. No initiative reservation.
		for c in options:
			g.cast(c[1],c[2],c[3])
		return
	var best=[]
	var best_score=-INF
	var weights=ACTION_WEIGHTS[policy]
	var saving=policy in ["heuristic","lookahead"] and g.active().size()<4 and reserve_exists(g) and g.initiative<25
	for c in options:
		var score=c[0]*weights.get(c[4],1)
		if saving and c[0]<15:
			continue
		if policy in ["heuristic","lookahead"]:
			score-=c[5]*1.8
		if score>best_score:
			best=c
			best_score=score
	if not best.is_empty() and best[0]>=3 and best_score>=2:
		g.cast(best[1],best[2],best[3])

func run_game(agent,seed_number,release):
	var g=E.new(seed_number)
	var rng=RNG.new(seed_number*1009+AGENTS.keys().find(agent)*17)
	var order=AGENTS[agent][1] if AGENTS[agent][1]!=null else rng.sample(D.HEROES.keys(),8)
	deploy(g,agent,order,rng)
	while g.estado not in ["VITORIA","DERROTA"] and g.elapsed<2500:
		if g.estado=="DRAFT":
			g.choose_draft(choose(g,agent,rng))
			continue
		deploy(g,agent,order,rng)
		# Save when early force is safe; release for frontline threats.
		g.hold_basics=agent in ["heuristic","lookahead"] and g.active().size()<4 and reserve_exists(g) and g.initiative<22 and g.active().all(func(h):return D.POSTURE_BONUS[h.id].get("hit",0)<E.rank_skill(D.SKILLS[h.basic_id],h.basic_level).cost and threat_to(g,h)==0 and g.count_blocked(h)==0)
		actions(g,agent,rng)
		if g.estado=="EM_ONDA":
			g.advance(0.4)
	var out={"revision":1,"source":"synthetic","version":release,"protocol":"drago-gakko-2","outcome":{"VITORIA":"success","DERROTA":"failure"}.get(g.estado,"incomplete"),"tick":g.tick,"elapsedSeconds":g.elapsed,"seed":seed_number,"agent":agent,"agentLabel":AGENTS[agent][0],"combat":{"lives":g.vidas,"kills":g.total_abates,"escapes":g.total_fugas,"wavesCleared":g.onda_idx}}
	out.merge(g.drago())
	return out
