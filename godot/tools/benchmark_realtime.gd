extends SceneTree
## Port das políticas fixas de scripts/simulate-gakko.py, preservando ordem e desempates.
const E = preload("res://core/engine.gd")
const D = preload("res://core/data.gd")
const RNG = preload("res://core/rng.gd")
const AGENTS = {
"baseline":["Somente ataques básicos",["vikki","krystal","liz","matt","tenma","james","cory","yuina"]],
"random":["Aleatório",null],
"burst":["Dano direto",["liz","krystal","matt","cory","james","tenma","vikki","yuina"]],
"sustain":["Proteção e recuperação",["vikki","james","tenma","yuina","krystal","matt","liz","cory"]],
"control":["Controle de fluxo",["tenma","vikki","yuina","cory","liz","james","krystal","matt"]],
"mobile":["Mobilidade",["cory","yuina","tenma","krystal","matt","james","vikki","liz"]],
"heuristic":["Equilíbrio tático",["james","liz","vikki","tenma","krystal","matt","cory","yuina"]],
"lookahead":["Antecipação de ameaças",["matt","tenma","james","vikki","liz","krystal","yuina","cory"]]}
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

func deploy(g,policy,order,rng):
	var slots=g.slots.values().filter(func(s):return s.hero==null)
	var eligible=[]
	for hid in order:
		if slots.any(func(s):return g.can_deploy(hid,s.id)):
			eligible.append(hid)
	if slots.is_empty() or eligible.is_empty():
		return
	var hid=eligible[0]
	if policy=="random":
		g.place_hero(rng.choice(slots).id,rng.choice(eligible))
		return
	var slot=slots[0]
	if g.elapsed==0:
		slot=g.slots["S3" if policy in ["burst","control"] else "S2"]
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
		if score>best_score:
			best_index=i
			best_score=score
	return best_index

func actions(g,policy,rng):
	if policy=="baseline":
		return
	var options=[]
	for h in g.active():
		for m in h.moves:
			if not g.is_ready(h,m):
				continue
			var sk=D.SKILLS[m.id]
			var kind=sk.kind
			if sk.target=="enemy":
				for e in g.enemies:
					if g.valid_target(h,m,e.id)==null:
						continue
					var score=min(e.hp,sk.power)*(1+e.p/100.0)/12.0+(8 if kind in ["stun","knockback"] and e.blocked==null else 0)
					options.append([score,h.id,m.id,e.id,kind])
			elif sk.target=="area":
				for e in g.enemies:
					var target=[e.x,e.y]
					if g.valid_target(h,m,target)==null:
						continue
					var contributions=[]
					for a in g.enemies:
						if E.dist(e,a)<=sk.radius:
							contributions.append(min(a.hp,sk.power)/12.0+(5 if kind in ["stun","slow","knockback"] else 0))
					var score=E.accurate_sum(contributions)
					options.append([score,h.id,m.id,target,kind])
			else:
				for a in ([h] if sk.target=="self" else g.active()):
					if g.valid_target(h,m,a.id)==null:
						continue
					var score=0.0
					if kind=="heal":
						score=min(a.hp_max-a.hp,sk.power)/7.0
					elif kind=="shield":
						score=(1-a.hp/float(a.hp_max))*11+min(4,g.enemies.filter(func(e):return e.blocked==a.id).size())*3-a.shield/30.0
					elif kind=="buff":
						score=6 if a.buff_until<=g.elapsed and g.enemies.any(func(e):return E.dist(e,a)<=a.range) else 0
					else:
						score=g.enemies.filter(func(e):return E.dist(e,a)<=sk.radius).size()*8+4*(1-a.hp/float(a.hp_max))
					options.append([score,h.id,m.id,a.id,kind])
	if options.is_empty():
		return
	if policy=="random":
		if rng.random()<0.45:
			var c=rng.choice(options)
			g.cast(c[1],c[2],c[3])
		return
	var best=options[0]
	var weights=ACTION_WEIGHTS[policy]
	for c in options:
		if c[0]*weights.get(c[4],1)>best[0]*weights.get(best[4],1):
			best=c
	if best[0]>=2:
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
		actions(g,agent,rng)
		if g.estado=="EM_ONDA":
			g.advance_second()
	var out={"revision":1,"source":"synthetic","version":release,"protocol":"drago-gakko-2","outcome":{"VITORIA":"success","DERROTA":"failure"}.get(g.estado,"incomplete"),"tick":g.tick,"elapsedSeconds":g.elapsed,"seed":seed_number,"agent":agent,"agentLabel":AGENTS[agent][0],"combat":{"lives":g.vidas,"kills":g.total_abates,"escapes":g.total_fugas,"wavesCleared":g.onda_idx}}
	out.merge(g.drago())
	return out
