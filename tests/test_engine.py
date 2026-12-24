import pathlib, json, unittest
source = pathlib.Path("index.html").read_text().split('<script type="text/python" id="game-engine">')[1].split("</script>")[0]
ns={}
exec(source,ns)
GameEngine=ns["GameEngine"]

class DragoEngineTest(unittest.TestCase):
    def play(self, allheroes=False):
        game=GameEngine(42)
        game.pause_on_respawn=False
        if allheroes:
            for slot,h in [('S4','ignis'),('S5','thorin'),('S6','nyx')]:
                game.place_hero(slot,h,silent=True)
        for _ in range(2500):
            if game.estado in ("VITORIA","DERROTA"): break
            if game.estado=="PREP":game.start_wave()
            elif game.estado=="DRAFT":game.choose_draft(0)
            else:game.step_tick()
        return game
    def test_no_rules_changed(self):
        for allheroes, expected in [(False,(243,3,42,3)),(True,(263,20,45,0))]:
            g=self.play(allheroes)
            self.assertEqual(g.estado,"VITORIA")
            self.assertEqual((g.tick,g.vidas,g.total_abates,g.total_fugas),expected)
            self.assertEqual(len(g.drago_trace),g.tick+1)
            self.assertEqual([r[0] for r in g.drago_trace],list(range(g.tick+1)))
            self.assertTrue(all(-1<=p[4]<=1 for p in g.drago_trace))
            self.assertEqual(len(g.drago_waves),5)
            self.assertTrue(g.drago_offers and g.drago_choices)
    def test_fast_forward_ticks(self):
        g=GameEngine(42);g.start_wave();g.finish_wave()
        self.assertEqual(len(g.drago_trace),g.tick+1)
        g.reset(42);self.assertEqual(g.drago_trace,[])
    def test_duplicate_html(self):
        self.assertEqual(pathlib.Path("index.html").read_bytes(),pathlib.Path("frost.html").read_bytes())

if __name__=="__main__": unittest.main()
