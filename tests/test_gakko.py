import unittest,sys,pathlib
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]))
from game.engine import GameEngine, HEROES, SKILLS, MAX_BLOCK, DEPLOY_DELAY, point, cooldown, damage_value, effectiveness, PHYSICAL, ENERGY, MYSTIC, START_LEVEL, MAX_LEVEL, IMPACT, POWER, rank_skill
class GakkoTest(unittest.TestCase):
 def test_deployment_and_return(self):
    g=GameEngine();self.assertEqual(g.estado,"PREP");self.assertFalse(g.active());self.assertTrue(g.place_hero("S2","vikki"))
    self.assertEqual(g.estado,"EM_ONDA");self.assertEqual(g.next_deploy,30);self.assertFalse(g.place_hero("S3","liz"));self.assertEqual(len(g.drago_trace),1)
    for i in range(29):g.step_tick()
    self.assertFalse(g.place_hero("S3","liz"));g.step_tick();self.assertTrue(g.place_hero("S3","liz"))
    h=g.heroes["vikki"];g.hurt(h,10000);self.assertIsNone(h["slot"]);self.assertEqual(h["respawn_at"],60);self.assertFalse(g.place_hero("S2","vikki"))
    g.tick=60;self.assertTrue(g.place_hero("S2","vikki"));self.assertEqual(h["hp"],h["hp_max"])
 def test_max_four_and_bypass(self):
    g=GameEngine();g.place_hero("S1","vikki");h=g.heroes["vikki"]
    for i in range(6):
        g.spawn("guard","oeste");e=g.enemies[-1];e["p"]=19;e["x"],e["y"]=h["x"],h["y"];e["attack_at"]=1000
    g.step_tick()
    self.assertEqual(sum(e["blocked"]=="vikki" for e in g.enemies),MAX_BLOCK)
    passed=[e for e in g.enemies if e["blocked"]!="vikki"]
    self.assertEqual(len(passed),2);self.assertTrue(all(e["p"]>19 and "vikki" in e["bypass"] for e in passed))
 def test_no_automatic_maneuvers_and_manual_target(self):
    g=GameEngine();g.place_hero("S1","liz")
    for _ in range(4):g.step_tick()
    self.assertEqual(g.drago_casts,[]);h=g.heroes["liz"];e=g.enemies[0]
    self.assertFalse(g.cast("liz","solar",9999));self.assertTrue(g.cast("liz","solar",e["id"]))
    self.assertGreater(h["moves"][0]["ready_at"],g.tick);self.assertFalse(g.cast("liz","solar",e["id"]))
 def test_draft_pauses_and_advances(self):
    g=GameEngine();g.place_hero("S1","yuina");h=g.heroes["yuina"];h["xp"]=g.threshold(h);g.maybe_draft()
    self.assertEqual(g.estado,"DRAFT");before=g.tick;g.step_tick();self.assertEqual(g.tick,before)
    self.assertTrue(g.choose_draft(0));self.assertEqual(h["level"],6);self.assertEqual(g.estado,"EM_ONDA")
 def test_trace(self):
    g=GameEngine();g.place_hero("S2","james")
    for _ in range(60):
        if g.estado=="DRAFT":g.choose_draft(0)
        else:g.step_tick()
    self.assertEqual(len(g.drago_trace),g.tick+1)
    self.assertTrue(all(-1<=p[4]<=1 for p in g.drago_trace))
    self.assertEqual(len(g.drago_waves[0]["formation"]),8)
    self.assertEqual(len(HEROES),8)
 def test_type_matrix_and_damage_formula(self):
    self.assertEqual(effectiveness(PHYSICAL,MYSTIC),1.5)
    self.assertEqual(effectiveness(MYSTIC,ENERGY),1.5)
    self.assertEqual(effectiveness(ENERGY,PHYSICAL),1.5)
    for a,b in [(PHYSICAL,ENERGY),(ENERGY,MYSTIC),(MYSTIC,PHYSICAL)]:self.assertEqual(effectiveness(a,b),.5)
    self.assertEqual(effectiveness(ENERGY,ENERGY),1)
    a=dict(type=PHYSICAL,level=5,impact=40,power=20);d=dict(type=MYSTIC,armor=20,ward=40)
    physical=dict(type=PHYSICAL,power=100,category=IMPACT);magical=dict(type=MYSTIC,power=100,category=POWER)
    firearm=dict(type=PHYSICAL,power=100,category=POWER);self.assertEqual(damage_value(a,d,firearm),11)
    # floor(floor((4*100*40/20)/50)+2) = 18; STAB 1.25 and favorable 1.5 = 33.
    self.assertEqual(damage_value(a,d,physical),33)
    self.assertEqual(damage_value(a,d,magical),6)
    self.assertEqual(cooldown(12,150),8)
    self.assertEqual(cooldown(12,80),15)
 def test_basic_assignment_and_passive(self):
    g=GameEngine();g.place_hero("S1","yuina");h=g.heroes["yuina"]
    self.assertEqual(h["basic_id"],"shuriken");self.assertIn("shuriken",g.heroes["tenma"]["skills"])
    self.assertFalse(g.cast("yuina","shuriken",1))
    g.tick=30;self.assertTrue(g.place_hero("S2","matt"));ally=g.heroes["matt"];hp=ally["hp"]
    g.rng.random=lambda:0
    self.assertEqual(g.hurt(ally,1000),0);self.assertEqual(ally["hp"],hp)
    targets=[e["target"] for e in g.events if e.get("label")=="Premonição"]
    self.assertEqual(set(targets),{"yuina","matt"})
    g.rng.random=lambda:.99;g.hurt(ally,1000);self.assertIsNone(ally["slot"])
 def test_base_stats_and_stars(self):
    for h in HEROES.values():
        self.assertEqual(sum(h[k] for k in ("hp","impact","armor","power","ward","speed")),500)
    for m in SKILLS.values():
        self.assertEqual(len(m["ranks"]),5)
        for r in m["ranks"]:
            self.assertIn(r["type"],(PHYSICAL,ENERGY,MYSTIC));self.assertIn(r["category"],(IMPACT,POWER))
            self.assertTrue(all(k in r for k in ("power","cd","range","desc")))
    self.assertEqual(SKILLS["pistol"]["category"],POWER);self.assertEqual(SKILLS["pistol"]["type"],PHYSICAL)
    self.assertEqual(SKILLS["repulsion"]["category"],IMPACT);self.assertEqual(SKILLS["repulsion"]["type"],MYSTIC)
    g=GameEngine();g.place_hero("S1","krystal");h=g.heroes["krystal"];before=[h[k] for k in ("hp_max","impact","armor","power","ward","speed")]
    for _ in range(MAX_LEVEL-START_LEVEL):
        h["xp"]=g.threshold(h);g.maybe_draft();self.assertTrue(g.draft_opcoes);g.choose_draft(0)
        self.assertEqual([h[k] for k in ("hp_max","impact","armor","power","ward","speed")],before)
    self.assertEqual(h["level"],MAX_LEVEL);self.assertTrue(all(1<=m["level"]<=5 for m in h["moves"]))
    self.assertEqual(rank_skill(SKILLS["shuriken"],5)["bleed_chance"],50)
    self.assertEqual(rank_skill(SKILLS["rewind"],3)["cleanse"],True)
 def test_new_passives(self):
    g=GameEngine();g.place_hero("S1","vikki");v=g.heroes["vikki"]
    g.tick=30;g.place_hero("S2","liz");l=g.heroes["liz"]
    g.add_status(l,"Confusão",5);self.assertAlmostEqual(v["protection_multiplier"],1.05);self.assertTrue(g.disabled(l))
    g.rng.random=lambda:0;g.step_tick();self.assertNotIn("Confusão",l["negative"]);self.assertEqual(v["protection_multiplier"],1)
    g.tick=60;g.place_hero("S3","cory");c=g.heroes["cory"];self.assertEqual(g.hurt(c,30),0)
    g.tick=90;g.place_hero("S4","tenma");t=g.heroes["tenma"]
    g.spawn("guard","oeste");e=g.enemies[-1];e["x"],e["y"]=t["x"],t["y"]
    hp=t["hp"];self.assertTrue(g.cast("tenma","shuriken",e["id"]));self.assertEqual(t["hp"],hp-1)
    g.tick=120;g.place_hero("S5","matt");m=g.heroes["matt"];e["type"]=MYSTIC;g.kill(m,e);self.assertEqual(m["fanatic_bonus"],m["level"])
    g.tick=150;g.place_hero("S6","james");j=g.heroes["james"]
    g.rng.randint=lambda a,b:100;g.rng.random=lambda:.99;e["level"]=12
    d1,_=g.attack_damage(j,e,SKILLS["palm"]);j["passive"]=None;d2,_=g.attack_damage(j,e,SKILLS["palm"]);self.assertGreaterEqual(d1,d2)
    g.tick=180;g.place_hero("S7","krystal");k=g.heroes["krystal"];g.rng.random=lambda:.08
    _,crit=g.attack_damage(k,e,SKILLS["pistol"]);self.assertTrue(crit)
 def test_cooldown_and_basic_hit_fx(self):
    g=GameEngine();g.place_hero("S1","yuina");h=g.heroes["yuina"];g.spawn("scout","oeste");e=g.enemies[-1];e["x"]=h["x"];e["y"]=h["y"]
    g.step_tick()
    self.assertTrue(any(e["kind"]=="hit" and e["attacker"]=="yuina" for e in g.events))
    self.assertEqual(g.drago_casts,[]);self.assertEqual(h["basic_at"],g.tick+cooldown(SKILLS["shuriken"]["cd"],h["speed"]))
 def test_boss_control_resistance(self):
    g=GameEngine();g.place_hero("S1","liz");h=g.heroes["liz"];g.spawn("boss","oeste");e=g.enemies[-1];e["x"]=h["x"];e["y"]=h["y"]
    self.assertTrue(g.cast("liz","paralysis",e["id"]));self.assertEqual(e["stun"],3);self.assertEqual(e["control_at"],8)
    h["moves"][1]["ready_at"]=0;g.tick=1;self.assertTrue(g.cast("liz","paralysis",e["id"]));self.assertEqual(e["stun"],3)
if __name__=="__main__":unittest.main()
