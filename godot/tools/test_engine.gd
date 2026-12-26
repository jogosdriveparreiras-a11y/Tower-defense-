extends SceneTree
const E=preload("res://core/engine.gd")
const D=preload("res://core/data.gd")
const RNG=preload("res://core/rng.gd")
func learn(h,mid,rank=1):
	h.moves.append({"id":mid,"level":rank,"ready_at":0})

func _initialize():
	var r=RNG.new(42)
	assert(abs(r.random()-0.6394267984578837)<1e-15)
	assert(abs(r.random()-0.025010755222666936)<1e-15)
	assert(E.round6(0.8453125)==0.845313)
	assert(E.round6(0.9734375)==0.973437)
	assert(E.cooldown(12,150)==8)
	assert(is_equal_approx(E.cooldown(12,130),1200.0/130))
	assert(E.effectiveness(D.PHYSICAL,D.MYSTIC)==1.5)
	for h in D.HEROES.values():
		assert(h.hp+h.impact+h.armor+h.power+h.ward+h.speed==500)
	var g=E.new()
	assert(g.estado=="PREP")
	for hero in g.heroes.values():assert(hero.moves.is_empty() and hero.basic_level==1)
	assert(D.ENEMY.scout.hp==1)
	assert(D.SCOUT_GROUP_SIZE==3)
	assert(g.place_hero("S1","vikki"))
	assert(g.pending.size()==18)
	assert(g.pending.filter(func(row):return row[2]=="scout").size()==15)
	assert(is_equal_approx(g.drago_trace[0][3],1.0))
	g=E.new()
	assert(g.place_hero("S1","vikki"))
	assert(g.initiative==0.0)
	assert(g.advance(0.4) and is_equal_approx(g.elapsed,0.4) and g.tick==0)
	assert(not g.advance(0.05))
	assert(not g.place_hero("S2","liz"))
	for i in range(6):
		g.spawn("guard","oeste")
		var e=g.enemies[-1]
		e.p=19
		e.x=g.heroes.vikki.x
		e.y=g.heroes.vikki.y
		e.attack_at=1000
	g.advance_second()
	assert(g.count_blocked(g.heroes.vikki)==4)
	g.initiative=20.0
	assert(g.place_hero("S3","liz"))
	var h=g.heroes.liz
	var before=h.hp_max+h.impact+h.armor+h.power+h.ward+h.speed
	h.xp=g.threshold(h)
	g.maybe_draft()
	assert(g.estado=="DRAFT")
	var old=g.elapsed
	assert(not g.advance_second() and g.elapsed==old)
	assert(g.choose_draft(0))
	assert(h.level==6 and h.hp_max+h.impact+h.armor+h.power+h.ward+h.speed==before)
	var motion=E.new(42)
	assert(motion.place_hero("S6","krystal"))
	motion.spawn("scout","norte")
	var enemy=motion.enemies[0]
	var initial=enemy.p
	motion.advance(0.2)
	assert(enemy.p>initial and is_equal_approx(enemy.p-initial,enemy.move_speed*E.STEP))
	assert(motion.tick==0 and is_equal_approx(motion.elapsed,0.2))
	motion.advance(0.8)
	assert(motion.tick==1 and motion.drago_trace.size()==2)
	var a={"type":D.PHYSICAL,"level":5,"impact":40,"power":20}
	var d={"type":D.MYSTIC,"armor":20,"ward":40}
	assert(E.damage_value(a,d,{"type":D.PHYSICAL,"power":100,"category":D.IMPACT})==33)
	assert(E.damage_value(a,d,{"type":D.PHYSICAL,"power":100,"category":D.POWER})==11)
	# Initiative, paid placement, no timer, cap, removal and permanent death.
	var t=E.new(7)
	assert(t.place_hero("S1","krystal"))
	assert(not t.place_hero("S2","liz"))
	t.initiative=100
	assert(t.place_hero("S2","liz") and t.place_hero("S3","yuina") and t.place_hero("S4","cory"))
	assert(not t.place_hero("S5","matt") and t.active().size()==4)
	var k=t.heroes.krystal
	k.hp=42
	assert(t.withdraw_hero("krystal") and t.initiative==30)
	assert(t.place_hero("S5","krystal") and k.hp==42 and t.initiative==10)
	t.remove_hero(k)
	t.initiative=100
	assert(k.fallen and not t.place_hero("S1","krystal"))
	# Windup and interruption charge initiative immediately, no automatic refund.
	var a1=t.heroes.liz
	learn(a1,"solar")
	learn(a1,"paralysis")
	t.spawn("guard","oeste")
	var e1=t.enemies[-1]
	e1.x=a1.x
	e1.y=a1.y
	e1.attack_at=1000
	assert(t.cast("liz","solar",e1.id))
	assert(is_equal_approx(t.initiative,97) and not a1.intent.is_empty())
	var hp_before=e1.hp
	t.add_status(a1,"Paralisia",2)
	assert(a1.intent.is_empty() and t.tactics.hero_interrupts==1 and e1.hp==hp_before)
	# Active barrier expires, recent damage recovery cannot heal damage twice.
	a1.negative={}
	t.protect(a1,20,0.2)
	t.advance(0.2)
	assert(a1.shield==0)
	a1.hp=45
	a1.damage_history=[[t.elapsed,15]]
	assert(t.heal_recent(a1,50)==15 and t.heal_recent(a1,50)==0)
	# Trap and enemy intent can be interrupted by a situational control skill.
	t.begin_enemy(e1,"Disparo carregado","heavy",2,a1)
	assert(t.cast("liz","paralysis",e1.id))
	t.advance(0.4)
	assert(e1.intent.is_empty() and t.tactics.enemy_interrupts>=1)
	# A paid attack won't activate while saving.
	var u=E.new(11)
	assert(u.place_hero("S2","krystal"))
	u.initiative=100
	u.spawn("guard","oeste")
	var target=u.enemies[0]
	target.x=u.heroes.krystal.x
	target.y=u.heroes.krystal.y
	target.attack_at=1000
	u.hold_basics=true
	u.advance(0.2)
	assert(u.heroes.krystal.intent.is_empty() and u.tactics.spent_basic==0)
	u.hold_basics=false
	u.advance(0.2)
	assert(not u.heroes.krystal.intent.is_empty() and u.tactics.spent_basic==1)
	# Installation and trigger use actual positions and one-shot lifetime.
	u.enemies=[]
	learn(u.heroes.krystal,"trap")
	assert(u.cast("krystal","trap",[u.heroes.krystal.x,u.heroes.krystal.y]))
	u.advance(0.8)
	assert(u.traps.size()==1)
	u.spawn("guard","oeste")
	target=u.enemies[0]
	target.x=u.heroes.krystal.x
	target.y=u.heroes.krystal.y
	u.update_traps()
	assert(u.traps.is_empty() and u.tactics.trap_triggers==1 and target.hp<target.hp_max)
	# Rescue chooses an empty slot, preserving life and charging only the technique.
	assert(u.place_hero("S1","cory"))
	u.heroes.cory.moves.append({"id":"evacuate","level":1,"ready_at":0})
	var previous_hp=u.heroes.krystal.hp
	assert(u.cast("cory","evacuate",["krystal","S8"]))
	u.advance(0.4)
	assert(u.heroes.krystal.slot=="S8" and u.heroes.krystal.hp==previous_hp)
	# All fallen ends the run even with intact base.
	for h2 in t.heroes.values():
		t.remove_hero(h2)
	t.advance(0.2)
	assert(t.estado=="DERROTA" and t.defeat_reason=="roster" and t.vidas>0)
	# All hero attacks, including shared shuriken, cost the same per rank regardless of owner.
	for hero in D.HEROES.values():
		assert(D.SKILLS[hero.basic_id].cost>=1)
	assert(D.SKILLS.shuriken.cost==E.rank_skill(D.SKILLS.shuriken,1).cost)
	var res=E.new(31)
	assert(res.place_hero("S2","krystal"))
	res.spawn("guard","oeste")
	var foe=res.enemies[0]
	foe.x=res.heroes.krystal.x
	foe.y=res.heroes.krystal.y
	foe.attack_at=1000
	res.advance(0.2)
	assert(res.heroes.krystal.intent.is_empty()) # 0.1 I: no attack
	res.initiative=100
	res.advance(0.2)
	assert(res.heroes.krystal.ammo==39)
	learn(res.heroes.krystal,"inferner")
	res.heroes.krystal.ammo=0
	res.heroes.krystal.intent={}
	res.heroes.krystal.basic_at=0
	res.advance(0.2)
	assert(res.heroes.krystal.intent.is_empty() and not res.is_ready(res.heroes.krystal,res.heroes.krystal.moves[0]))
	assert(res.withdraw_hero("krystal"))
	assert(res.place_hero("S2","krystal") and res.heroes.krystal.ammo==0)
	# Liz learns a ritual, uses Magic on other maneuvers and can accelerate channel.
	assert(res.place_hero("S3","liz"))
	var l=res.heroes.liz
	learn(l,"solar")
	learn(l,"ritual")
	l.magic=0
	assert(not res.is_ready(l,l.moves[0]))
	assert(res.cast("liz","ritual","liz"))
	res.advance(0.4)
	assert(l.channel.get("mode","")=="ritual")
	var old_magic=l.magic
	assert(res.ritual_tap() and l.magic>old_magic)
	assert(not res.ritual_tap())
	res.add_status(l,"Paralisia",2)
	assert(l.channel.is_empty())
	# Shin regens in reserve; no free cost for basics or expenditure when insufficient.
	assert(res.place_hero("S4","james"))
	var j=res.heroes.james
	j.shin=0
	assert(not res.resource_ready(j,D.SKILLS.palm,"palm"))
	res.advance(0.4)
	assert(j.shin>0)
	# Shared overload is an actual PV loss only when repeated inside the window.
	var c=res.heroes.cory
	res.apply_strain(c)
	var c_hp=c.hp
	res.apply_strain(c)
	assert(c.hp<c_hp and res.tactics.strain_damage>0)
	# Exact cost progression for every hero skill; no distinction between basic/manual.
	for hero in D.HEROES.values():
		for mid in [hero.basic_id]+hero.skills:
			for rank in range(1,6):
				assert(is_equal_approx(E.rank_skill(D.SKILLS[mid],rank).cost,D.SKILLS[mid].cost+0.5*(rank-1)))
	var stress=E.new(55)
	var cory=stress.heroes.cory
	var yuina=stress.heroes.yuina
	var pv=cory.hp
	stress.apply_strain(cory)
	assert(cory.strain_level==1 and cory.strain_until==8 and cory.hp==pv)
	stress.elapsed=7.9
	stress.apply_strain(cory)
	assert(cory.strain_level==2 and is_equal_approx(cory.strain_until,16.9) and cory.hp==pv-ceili(pv*0.02))
	stress.apply_strain(cory)
	assert(cory.strain_level==3 and is_equal_approx(cory.strain_until,17.9) and cory.hp==pv-ceili(pv*0.02)-ceili(pv*0.04))
	assert(yuina.strain_level==0)
	stress.apply_strain(yuina)
	assert(yuina.strain_level==1 and yuina.hp==yuina.hp_max)
	stress.elapsed=17.9
	var pv2=cory.hp
	stress.apply_strain(cory)
	assert(cory.strain_level==1 and cory.hp==pv2 and is_equal_approx(cory.strain_until,25.9))
	assert(stress.tactics.strain_events==2 and stress.tactics.max_stress==3)
	# Equal total Fôlego output with and without taps, separate from passive regen.
	var durations=[]
	for accelerated in [false,true]:
		var breath=E.new(15)
		assert(breath.place_hero("S4","james"))
		breath.initiative=100
		breath.pending=[]
		breath.enemies=[]
		breath.hold_basics=true
		var ja=breath.heroes.james
		learn(ja,"breath")
		ja.shin=0
		assert(ja.moves.any(func(m):return m.id=="breath"))
		assert(breath.cast("james","breath","james"))
		assert(is_equal_approx(breath.initiative,99))
		breath.advance(0.4)
		assert(ja.channel.get("mode","")=="breath")
		var start=breath.elapsed
		var guard=0
		while not ja.channel.is_empty() and guard<40:
			if accelerated:
				assert(breath.breath_tap())
				if not ja.channel.is_empty():
					assert(not breath.breath_tap())
			if not ja.channel.is_empty():
				breath.advance(0.4 if accelerated else 0.2)
			guard+=1
		assert(ja.channel.is_empty() and is_equal_approx(breath.tactics.breath_shin,12.0))
		durations.append(breath.elapsed-start)
	assert(durations[0]>=5.99 and durations[1]<durations[0])
	# A higher-rank manual maneuver rejects an insufficient fractional balance.
	var paid=E.new(52)
	assert(paid.place_hero("S2","liz"))
	paid.heroes.liz.magic=0
	learn(paid.heroes.liz,"ritual",2)
	paid.initiative=1.0
	assert(not paid.cast("liz","ritual","liz"))
	paid.initiative=1.5
	assert(paid.cast("liz","ritual","liz") and is_equal_approx(paid.initiative,0.0))
	# Shield layer attribution: Tenma pays overflow even while his protection is on an ally.
	var ten=res.heroes.tenma
	var t_hp=ten.hp
	res.protect(j,10,5,ten)
	res.hurt(j,25)
	assert(ten.hp==t_hp-15 and res.tactics.feedback_damage==15)
	# Matt loses most recently used sword on a damaging critical and walks out/back.
	var mtest=E.new(12)
	assert(mtest.place_hero("S2","matt"))
	var m=mtest.heroes.matt
	mtest.initiative=100
	m.last_sword="slash"
	mtest.hurt(m,5,null,null,true)
	assert(m.dropped_swords.has("slash") and not mtest.resource_ready(m,D.SKILLS.slash,"slash"))
	var x0=m.x
	var y0=m.y
	assert(mtest.retrieve_sword("slash"))
	mtest.advance(0.4)
	assert(m.x!=x0 or m.y!=y0)
	assert(not mtest.action_ready(m,D.SKILLS.katana,"katana"))
	while not m.retrieval.is_empty():
		mtest.advance(0.2)
	assert(is_equal_approx(m.x,x0) and is_equal_approx(m.y,y0) and not m.dropped_swords.has("slash"))
	# Fear doesn't block a basic; paralysis and panic do. Confusion reduces instead of disabling.
	mtest.add_status(m,"Medo",2)
	assert(mtest.action_ready(m,D.SKILLS.slash,"slash",true) and not mtest.action_ready(m,D.SKILLS.katana,"katana"))
	mtest.add_status(m,"Confusão",2)
	assert(not mtest.disabled(m))
	mtest.add_status(m,"Pânico",2)
	assert(mtest.disabled(m))
	assert(mtest.initiative_trace.size()==mtest.drago_trace.size())
	# Defense reactions: distinct checks, shared one-second fatigue, full secondary effects.
	var df=E.new(42)
	assert(df.place_hero("S1","yuina"))
	var y=df.heroes.yuina
	df.spawn("guard","oeste")
	var bee=df.enemies[-1]
	bee.dodge=100
	bee.block=100
	var ven=E.rank_skill(D.SKILLS.venom,1)
	var prev=bee.hp
	assert(not df.hit(y,bee,ven,1,false,"venom").connected and bee.hp==prev and not df.has_status(bee,"Veneno"))
	assert(df.defense_chance(bee,"dodge")==50 and df.defense_chance(bee,"block")==50)
	df.register_defense(bee,"block")
	assert(df.defense_chance(bee,"dodge")==25 and df.tactics.max_defense_chain==2)
	df.elapsed=1.01
	assert(df.defense_chance(bee,"dodge")==100)
	bee.dodge=0
	assert(df.hit(y,bee,ven,1,false,"venom").connected and df.has_status(bee,"Veneno"))
	assert(df.tactics.enemy_blocks==2 and df.tactics.enemy_block_prevented>0)
	assert(df.defend(bee,{"ignore_dodge":true,"ignore_block":true})=="")
	bee.hp_max=100
	bee.hp=100
	df.elapsed+=1
	df.update_dots(bee)
	assert(is_equal_approx(bee.hp,99))
	df.elapsed+=1
	df.update_dots(bee)
	assert(is_equal_approx(bee.hp,97.5))
	assert(not df.apply_dot(bee,"Veneno",0,y))
	df.elapsed+=1
	df.update_dots(bee)
	assert(is_equal_approx(bee.hp,95.5))
	assert(df.cleanse_dots(bee) and not df.has_status(bee,"Veneno"))
	var raw=E.effective_stat(bee,"impact")
	df.apply_dot(bee,"Queimadura",2,y)
	assert(absi(E.effective_stat(bee,"impact")-roundi(raw*0.75))<=1)
	df.elapsed+=1
	df.update_dots(bee)
	assert(is_equal_approx(bee.hp,90.5))
	df.elapsed+=1
	df.update_dots(bee)
	assert(is_equal_approx(bee.hp,85.5) and not df.has_status(bee,"Queimadura"))
	assert(E.effective_stat(bee,"impact")==raw)
	y.dodge=0
	y.block=100
	var whip=E.rank_skill(D.SKILLS.enemy_whip,1).duplicate(true)
	whip.merge({"status_chance":100,"status_name":"Confusão","status_duration":3},true)
	assert(is_equal_approx(df.hurt(y,30,bee,whip),10))
	assert(df.has_status(y,"Confusão") and df.tactics.hero_blocks==1)
	assert(is_equal_approx(y.negative["Confusão"]-df.elapsed,3))
	df.elapsed+=1.01
	df.protect(y,7,5)
	assert(is_equal_approx(df.hurt(y,30,bee,whip),3) and y.shield==0)
	print("ENGINE_TEST_OK")
	quit()
