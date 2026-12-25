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
	assert(E.effectiveness(D.PHYSICAL,D.MYSTIC)==1.5)
	for h in D.HEROES.values():
		assert(h.hp+h.impact+h.armor+h.power+h.ward+h.speed==500)
	var g=E.new()
	assert(g.estado=="PREP")
	assert(g.place_hero("S1","vikki"))
	assert(g.next_deploy==30)
	assert(not g.place_hero("S2","liz"))
	for i in range(6):
		g.spawn("guard","oeste")
		var e=g.enemies[-1]
		e.p=19
		e.x=g.heroes.vikki.x
		e.y=g.heroes.vikki.y
		e.attack_at=1000
	g.step_tick()
	assert(g.count_blocked(g.heroes.vikki)==4)
	g.tick=30
	assert(g.place_hero("S3","liz"))
	var h=g.heroes.liz
	var before=h.hp_max+h.impact+h.armor+h.power+h.ward+h.speed
	h.xp=g.threshold(h)
	g.maybe_draft()
	assert(g.estado=="DRAFT")
	var old=g.tick
	assert(not g.step_tick() and g.tick==old)
	assert(g.choose_draft(0))
	assert(h.level==6 and h.hp_max+h.impact+h.armor+h.power+h.ward+h.speed==before)
	var a={"type":D.PHYSICAL,"level":5,"impact":40,"power":20}
	var d={"type":D.MYSTIC,"armor":20,"ward":40}
	assert(E.damage_value(a,d,{"type":D.PHYSICAL,"power":100,"category":D.IMPACT})==33)
	assert(E.damage_value(a,d,{"type":D.PHYSICAL,"power":100,"category":D.POWER})==11)
	print("ENGINE_TEST_OK")
	quit()
