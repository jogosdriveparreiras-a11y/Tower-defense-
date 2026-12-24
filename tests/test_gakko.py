import unittest,sys,pathlib
sys.path.insert(0,str(pathlib.Path(__file__).resolve().parents[1]))
from game.engine import GameEngine, HEROES, SKILLS, MAX_BLOCK, DEPLOY_DELAY, point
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
    self.assertTrue(g.choose_draft(0));self.assertEqual(h["level"],2);self.assertEqual(g.estado,"EM_ONDA")
 def test_trace(self):
    g=GameEngine();g.place_hero("S2","james")
    for _ in range(60):
        if g.estado=="DRAFT":g.choose_draft(0)
        else:g.step_tick()
    self.assertEqual(len(g.drago_trace),g.tick+1)
    self.assertTrue(all(-1<=p[4]<=1 for p in g.drago_trace))
    self.assertEqual(len(g.drago_waves[0]["formation"]),8)
    self.assertEqual(len(HEROES),8)
if __name__=="__main__":unittest.main()
