"""Gakko benchmark v2: fixed manual deployment, target and draft policies. No bypass of game rules."""
import argparse, hashlib, json, pathlib, random, uuid, math, copy
SUITE="gakko-bench-v2"
AGENTS={
 "baseline":("Somente ataques básicos",["vikki","krystal","liz","matt","tenma","james","cory","yuina"]),
 "random":("Aleatório",None),
 "burst":("Dano direto",["liz","krystal","matt","cory","james","tenma","vikki","yuina"]),
 "sustain":("Proteção e recuperação",["vikki","james","tenma","yuina","krystal","matt","liz","cory"]),
 "control":("Controle de fluxo",["tenma","vikki","yuina","cory","liz","james","krystal","matt"]),
 "mobile":("Mobilidade",["cory","yuina","tenma","krystal","matt","james","vikki","liz"]),
 "heuristic":("Equilíbrio tático",["james","liz","vikki","tenma","krystal","matt","cory","yuina"]),
 "lookahead":("Antecipação de ameaças",["matt","tenma","james","vikki","liz","krystal","yuina","cory"])
}
def load_engine(expected):
    html=pathlib.Path("index.html").read_text()
    engine=html.split('<script type="text/python" id="game-engine">',1)[1].split("</script>",1)[0]
    if hashlib.sha256(engine.encode()).hexdigest()!=expected:raise ValueError("engine hash mismatch")
    ns={};exec(compile(engine,"shipped-engine","exec"),ns);return ns
def distance(a,b):return math.hypot(a["x"]-b["x"],a["y"]-b["y"])
def deploy(g,policy,order,rng):
    slots=[s for s in g.slots.values() if s["hero"] is None]
    eligible=[h for h in order if any(g.can_deploy(h,s["id"]) for s in slots)]
    if not slots or not eligible:return
    h=eligible[0]
    if policy=="random":g.place_hero(rng.choice(slots)["id"],rng.choice(eligible));return
    if g.tick==0:slot=next(s for s in slots if s["id"]==("S3" if policy in ("burst","control") else "S2"))
    else:
        preferred=["S1","S3","S2","S7","S4","S8","S5","S6"]
        if policy=="lookahead":
            # Anticipatory agent sees current pressure and next route in the schedule.
            enemies=g.enemies
            def priority(s):return sum(max(0,30-distance(s,e))*(1+e["p"]/100) for e in enemies)+8*(s["id"] in ["S2","S3","S7"])-preferred.index(s["id"])
            slot=max(slots,key=priority)
        elif policy=="sustain":
            slot=min(slots,key=lambda s: (min([distance(s,a) for a in g.active()] or [0]),preferred.index(s["id"])))
        else:slot=min(slots,key=lambda s:preferred.index(s["id"]))
    g.place_hero(slot["id"],h)
def choose(g,agent,ns,rng):
    if agent in ("baseline","random"):return rng.randrange(len(g.draft_opcoes))
    def score(c):
        mid=c["man_id"]
        if mid=="vitality":return 9 if agent=="sustain" else 3
        if mid=="power":return 8 if agent=="burst" else 5
        skill=ns["SKILLS"][mid];kind=skill["kind"]
        wt={"burst":{"damage":14,"drain":12},"sustain":{"heal":17,"shield":15,"dome":12},"control":{"stun":18,"slow":16,"knockback":15},"mobile":{"knockback":18,"heal":13},"heuristic":{"damage":10,"heal":12,"stun":12,"shield":10},"lookahead":{"damage":13,"slow":14,"shield":12}}[agent]
        return wt.get(kind,7)+(3 if c["kind"]=="nova" else 0)
    return max(range(len(g.draft_opcoes)),key=lambda i:score(g.draft_opcoes[i]))
def actions(g,policy,ns,rng):
    if policy=="baseline":return
    actions=[]
    for h in g.active():
        for m in h["moves"]:
            if not g.is_ready(h,m):continue
            sk=ns["SKILLS"][m["id"]];kind=sk["kind"]
            if sk["target"]=="enemy":
                for e in g.enemies:
                    if g.valid_target(h,m,e["id"]) is None:continue
                    score=min(e["hp"],sk["power"])*(1+e["p"]/100)/12+ (8 if kind in ("stun","knockback") and not e["blocked"] else 0)
                    actions.append((score,h["id"],m["id"],e["id"],kind))
            elif sk["target"]=="area":
                for e in g.enemies:
                    target=[e["x"],e["y"]]
                    if g.valid_target(h,m,target) is None:continue
                    affected=[a for a in g.enemies if distance(e,a)<=sk["radius"]]
                    score=sum(min(a["hp"],sk["power"])/12+(5 if kind in ("stun","slow","knockback") else 0) for a in affected)
                    actions.append((score,h["id"],m["id"],target,kind))
            else:
                for a in ([h] if sk["target"]=="self" else g.active()):
                    if g.valid_target(h,m,a["id"]) is None:continue
                    if kind=="heal":score=min(a["hp_max"]-a["hp"],sk["power"])/7
                    elif kind=="shield":score=(1-a["hp"]/a["hp_max"])*11+min(4,sum(e["blocked"]==a["id"] for e in g.enemies))*3-a["shield"]/30
                    elif kind=="buff":score=6 if a["buff_until"]<=g.tick and any(distance(e,a)<=a["range"] for e in g.enemies) else 0
                    else:score=sum(8 for e in g.enemies if distance(e,a)<=sk["radius"])+4*(1-a["hp"]/a["hp_max"])
                    actions.append((score,h["id"],m["id"],a["id"],kind))
    if not actions:return
    if policy=="random":
        if rng.random()<.45:
            _,hid,mid,t,_=rng.choice(actions);g.cast(hid,mid,t)
        return
    weights={"burst":{"damage":1.8,"drain":1.7},"sustain":{"heal":2.3,"shield":2.2,"dome":2},"control":{"stun":2.4,"slow":2,"knockback":2.5},"mobile":{"knockback":2.2,"heal":1.7},"heuristic":{"damage":1.2,"heal":1.2,"stun":1.2,"slow":1.2,"shield":1.2},"lookahead":{"knockback":1.7,"slow":1.5,"heal":1.6,"damage":1.3}}[policy]
    score,hid,mid,t,kind=max(actions,key=lambda a:a[0]*weights.get(a[4],1))
    if score>=2:g.cast(hid,mid,t)
def run(ns,agent,seed,release):
    g=ns["GameEngine"](seed);rng=random.Random(seed*1009+list(AGENTS).index(agent)*17)
    order=AGENTS[agent][1] or rng.sample(list(ns["HEROES"]),8)
    deploy(g,agent,order,rng)
    while g.estado not in ("VITORIA","DERROTA") and g.tick<2500:
        if g.estado=="DRAFT":
            g.choose_draft(choose(g,agent,ns,rng));continue
        deploy(g,agent,order,rng);actions(g,agent,ns,rng)
        if g.estado=="EM_ONDA":g.step_tick()
    d=g.export_state()["drago"]
    return dict(id=str(uuid.uuid5(uuid.NAMESPACE_URL,"gakko/"+SUITE+"/"+release+"/"+agent+"/"+str(seed))),revision=1,source="synthetic",
       version=release,protocol="drago-gakko-2",outcome={"VITORIA":"success","DERROTA":"failure"}.get(g.estado,"incomplete"),tick=g.tick,seed=seed,agent=agent,
       agentLabel=AGENTS[agent][0],combat=dict(lives=g.vidas,kills=g.total_abates,escapes=g.total_fugas,wavesCleared=g.onda_idx),**d)
if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("--version",required=True);p.add_argument("--hash",required=True);p.add_argument("--count",type=int,default=100);p.add_argument("--out",required=True);a=p.parse_args();ns=load_engine(a.hash)
    with open(a.out,"w",encoding="utf-8") as f:
        for agent in AGENTS:
            for seed in range(1,a.count+1):f.write(json.dumps(run(ns,agent,seed,a.version),ensure_ascii=False,separators=(",",":"))+"\n")
    print(f"{a.version}: {a.count*len(AGENTS)} partidas; {SUITE}; sementes 1..{a.count}")
