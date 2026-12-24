"""Deterministic FrostGuard benchmark. Runs the exact shipped Python engine.
No changes to the engine, no human identities; paired seeds and fixed policies.
"""
import argparse, copy, hashlib, json, pathlib, random, sys, uuid

SUITE = "frost-bench-v1"
SEEDS = list(range(1, 101))
AGENTS = {
    "baseline": ("Padrão (3 heróis)", ["liria","bastiao","kael"]),
    "random": ("Aleatório", None),
    "full": ("Elenco completo (prioridades padrão)", ["liria","bastiao","kael","ignis","thorin","nyx"]),
    "burst": ("Dano concentrado", ["kael","ignis","thorin","nyx"]),
    "sustain": ("Sustentação", ["liria","bastiao","kael","nyx"]),
    "control": ("Controle", ["bastiao","ignis","nyx","thorin","liria"]),
    "heuristic": ("Heurístico", ["liria","bastiao","kael","ignis","thorin","nyx"]),
    "lookahead": ("Antecipação de cartas (teto)", ["liria","bastiao","kael","ignis","thorin","nyx"]),
}
HERO_IDS = ["bastiao","liria","kael","ignis","nyx","thorin"]
TERMINAL = {"VITORIA":"success","DERROTA":"failure"}
MAX_TICKS = 2500  # computational censoring, not an in-game timeout

def engine_from(path, expected):
    html=pathlib.Path(path).read_text(encoding="utf-8")
    engine=html.split('<script type="text/python" id="game-engine">',1)[1].split("</script>",1)[0]
    digest=hashlib.sha256(engine.encode()).hexdigest()
    if digest!=expected: raise ValueError("engine hash differs from release manifest")
    ns={}
    exec(compile(engine,str(path)+":engine","exec"),ns)
    return ns

def rank_maneuver(m, agent):
    dmg=m.get("dano",0)
    # Use original template values; shield/heal weights are intentionally distinct.
    heal=m.get("cura",0)+m.get("escudo",0)*.65
    aoe=1+min(2,m.get("aoe",0)/12)
    st=m.get("status") or {}
    control=(12 if st.get("tipo") in ("LENTIDAO","ATORDOADO") else 0) + 10*bool(m.get("provocar_turnos"))
    scale=1+.18*(m.get("nivel",1)-1)
    weights={"burst":(1.6,.2,.2),"sustain":(.6,2.4,.7),"control":(.7,.65,3),"heuristic":(1,1.1,1.1),"lookahead":(1,1.1,1.1)}
    wd,wh,wc=weights.get(agent,(1,1,1))
    # Priority of powerful/costly skills before free basics prevents starvation.
    return scale*(wd*dmg*aoe+wh*heal+wc*control)/(1+.15*m.get("cd_max",0)) + .1*m.get("custo_recurso",0)

def arrange(g, actors, agent, ns, rng, initial=False):
    if initial:
        for sid in list(g.slots):g.remove_hero(sid)
    # Initial formation follows deterministic policy; reposition surviving or respawned
    # heroes in preferred slots only when empty; manual placement is valid at any tick.
    for ix,hid in enumerate(actors):
        if not g.heroes[hid]["vivo"] or g.heroes[hid]["slot_id"] is not None: continue
        slot="S"+str(ix+1)
        if g.slots[slot]["hero_id"] is None:g.place_hero(slot,hid,silent=True)
        else:
            empty=next((s for s in g.slots if g.slots[s]["hero_id"] is None),None)
            if empty:g.place_hero(empty,hid,silent=True)
    if g.estado!="PREP":return
    if agent in ("baseline","full"):return
    for hid in actors:
        h=g.heroes[hid]
        if agent=="random":
            rng.shuffle(h["manobras"])
            for m in h["manobras"]:
                rules=ns["TARGET_RULES_ENEMY"] if m["alvo_tipo"]=="inimigo" else ns["TARGET_RULES_ALLY"]
                m["regra_alvo"]=rng.choice(rules)[0]
        else:
            h["manobras"].sort(key=lambda m:rank_maneuver(m,agent),reverse=True)
            for m in h["manobras"]:
                if m["alvo_tipo"]=="inimigo":
                    m["regra_alvo"]="MAIS_AVANCADO" if agent in ("control","heuristic","lookahead") else ("MAIOR_HP" if agent=="burst" else "MAIS_PERTO_HEROI")
                elif m["tipo"]=="cura":m["regra_alvo"]="ALIADO_MENOR_HP_PCT"

def greedy_draft(g,agent,ns):
    def score(c):
        m=ns["MANEUVER_TEMPLATES"][c["man_id"]]
        return rank_maneuver(m,agent)*(1.22 if c["kind"]=="nova" else .85)
    return max(range(len(g.draft_opcoes)),key=lambda ix:score(g.draft_opcoes[ix]))

def choose(g,agent,ns,rng):
    if agent=="baseline":return 0
    if agent in ("random","full"):return rng.randrange(len(g.draft_opcoes))
    if agent!="lookahead":return greedy_draft(g,agent,ns)
    # Same idea as Unbalanced's lookahead ceiling: compare short branches through
    # the actual engine. This agent has access to future simulated outcomes.
    best_i=0;best=None
    for i in range(len(g.draft_opcoes)):
        # Avoid copying trace/log history on every trial; the branch only scores gameplay.
        clone=copy.deepcopy(g)
        clone.choose_draft(i)
        for _ in range(18):
            if clone.estado=="DRAFT":clone.choose_draft(greedy_draft(clone,"heuristic",ns))
            elif clone.estado=="EM_ONDA":clone.step_tick()
            else:break
        scored=( int(clone.estado=="VITORIA")-int(clone.estado=="DERROTA"),
                 clone.vidas, clone.total_abates, -sum(max(0,e["hp"]) for e in clone.enemies),
                 sum(h["hp"] for h in clone.heroes.values() if h["vivo"] and h["slot_id"]),
                 rank_maneuver(ns["MANEUVER_TEMPLATES"][g.draft_opcoes[i]["man_id"]],"heuristic"))
        if best is None or scored>best:best= scored; best_i=i
    return best_i

def run(ns, agent, seed, release):
    g=ns["GameEngine"](seed)
    g.pause_on_respawn=False
    rng=random.Random(seed*1009+list(AGENTS).index(agent)*17)
    actors=AGENTS[agent][1]
    if actors is None:
        actors=rng.sample(HERO_IDS,rng.randint(2,len(HERO_IDS)))
    if agent!="baseline":arrange(g,actors,agent,ns,rng,True)
    actions=0
    while g.estado not in TERMINAL and g.tick<MAX_TICKS:
        actions+=1
        if actions>MAX_TICKS*5:break
        if g.estado=="PREP":
            if agent not in ("baseline","full"):arrange(g,actors,agent,ns,rng)
            g.start_wave()
        elif g.estado=="DRAFT":g.choose_draft(choose(g,agent,ns,rng))
        elif g.estado=="EM_ONDA":
            g.step_tick()
            if agent in ("sustain","control","heuristic","lookahead","random") and g.respawn_alerta:
                arrange(g,actors,agent,ns,rng)
        else:raise RuntimeError("unexpected engine state "+g.estado)
    outcome=TERMINAL.get(g.estado,"incomplete")
    d=g.export_state()["drago"]
    return dict(id=str(uuid.uuid5(uuid.NAMESPACE_URL,"frostguard/"+SUITE+"/"+release+"/"+agent+"/"+str(seed))),revision=1,source="synthetic",
                version=release,protocol="drago-frost-1",outcome=outcome,tick=g.tick,seed=seed,agent=agent,
                agentLabel=AGENTS[agent][0],combat=dict(lives=g.vidas,kills=g.total_abates,escapes=g.total_fugas,wavesCleared=g.onda_idx),**d)

def main():
    p=argparse.ArgumentParser()
    p.add_argument("--html",default="index.html")
    p.add_argument("--version",required=True)
    p.add_argument("--hash",required=True)
    p.add_argument("--out",required=True)
    p.add_argument("--count",type=int,default=100)
    args=p.parse_args()
    assert 1<=args.count<=len(SEEDS)
    ns=engine_from(args.html,args.hash)
    with open(args.out,"w",encoding="utf-8") as dest:
        for seed in SEEDS[:args.count]:
            for agent in AGENTS:
                dest.write(json.dumps(run(ns,agent,seed,args.version),ensure_ascii=False,separators=(",",":"))+"\n")
    print(f"{args.version}: {args.count*len(AGENTS)} partidas; suite {SUITE}; sementes 1..{args.count}",file=sys.stderr)

if __name__=="__main__":main()
