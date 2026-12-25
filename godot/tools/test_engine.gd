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
	assert(g.next_deploy==30.0)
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
	g.substeps=30*E.HZ
	g.elapsed=30.0
	g.tick=30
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
	print("ENGINE_TEST_OK")
	quit()
