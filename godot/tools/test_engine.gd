extends SceneTree
const E=preload("res://core/engine.gd")
const D=preload("res://core/data.gd")
const RNG=preload("res://core/rng.gd")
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
	# A paid attack won't activate while saving; a free basic still acts.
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
	print("ENGINE_TEST_OK")
	quit()
