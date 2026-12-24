import math, random, json
from copy import deepcopy

# Gakko Chikara TD — one combat tick = one second, deterministic engine.
DEPLOY_DELAY = 30
MAX_BLOCK = 4
MAX_WAVES = 5
SLOTS = [(19.5,32.3),(34.5,34.5),(36,49.9),(62.5,26.6),(85.5,38.3),(82.5,25.1),(48,39),(62,62)]
ROUTES = {
 "oeste": [(0,40.5),(9,36.8),(18,38.5),(27.5,38.3),(27.5,30.8),(35.5,27.8),(44,29.3),(49.5,21.8),(62.5,19.5),(73,24.8),(76.5,36),(77,44.6),(88,45),(100,44.6)],
 "norte": [(48,75),(43.5,65.5),(38,58.5),(44,51),(48,48),(53.5,53.3),(62.5,54),(72,51),(77,44.6),(88,45),(100,44.6)]
}
def make_route(points):
    seg=[]; length=0
    for a,b in zip(points,points[1:]):
        d=math.dist(a,b);seg.append((length,length+d,a,b));length+=d
    return seg,length
ROUTE_CACHE={k:make_route(v) for k,v in ROUTES.items()}
def point(route,p):
    seg,length=ROUTE_CACHE[route]
    for lo,hi,a,b in seg:
        if p<=hi:
            t=max(0,(p-lo)/(hi-lo));return (a[0]+t*(b[0]-a[0]),a[1]+t*(b[1]-a[1]))
    return seg[-1][3]
def dist(a,b):return math.hypot(a["x"]-b["x"],a["y"]-b["y"])
def skill(name,icon,target,cd,power,kind,desc,rng=20,radius=0,duration=0):
    return dict(name=name,icon=icon,target=target,cd=cd,power=power,kind=kind,desc=desc,range=rng,radius=radius,duration=duration)
SKILLS={
 "inferner":skill("Inferner","✦","enemy",13,75,"damage","Disparo concentrado da arma tecnológica; dano perfurante.",30),
 "trap":skill("Armadilha tática","⌖","area",22,38,"slow","Dispositivo de contenção; dano em área e lentidão por 6 s.",30,12,6),
 "rescue":skill("Cobertura de emergência","⛨","ally",24,80,"shield","Protege um aliado com equipamento de contingência.",30),
 "solar":skill("Disparo Solar","☀","enemy",11,100,"damage","Ritual Humanis que permite disparar o Arco Solar.",37),
 "paralysis":skill("Paralisia","◈","enemy",18,0,"stun","Paralisa o alvo por 6 s.",35,0,6),
 "hercules":skill("Força de Hércules","✚","ally",24,16,"buff","Eleva o dano básico do aliado durante 12 s.",32,0,12),
 "swing":skill("Giant Swing","⟳","enemy",14,60,"knockback","Atordoa e recua um inimigo em sua rota.",13,0,4),
 "dome":skill("Cúpula de Fogo","♨","self",24,48,"dome","Cria proteção pessoal e afasta inimigos próximos.",0,12,5),
 "deathlock":skill("Scorpion Deathlock","✕","enemy",20,85,"stun","Imobiliza e causa dano ao adversário.",13,0,8),
 "vision":skill("Sentido de Perigo","◎","ally",15,65,"shield","Prevê o ataque e permite evitar o próximo dano.",33),
 "premonition":skill("Precognição","◷","area",24,0,"slow","Avisa sobre o futuro; inimigos na área avançam mais devagar.",34,15,8),
 "rewind":skill("Retorno Temporal","↶","ally",32,100,"heal","Adaptação: recupera parte do estado anterior de um aliado.",34),
 "telekinesis":skill("Telecinese","✧","enemy",12,70,"knockback","Arremessa o inimigo para trás na rota.",30,0,3),
 "forcefield":skill("Campo de Força","⬡","ally",20,100,"shield","Barreira telecinética contra o dano.",28),
 "crush":skill("Colapso Telecinético","✴","area",24,80,"damage","Comprime todos os inimigos na região escolhida.",30,12),
 "fuzilar":skill("Fuzilar","⚡","enemy",11,90,"damage","Teletransporte ofensivo associado a um ataque rápido.",23),
 "remote":skill("Teletransporte Remoto","↔","enemy",19,15,"knockback","Desloca o inimigo para trás na rota.",24,0,3),
 "evacuate":skill("Resgate por Teletransporte","✚","ally",25,85,"heal","Protege e recupera um companheiro em risco.",25),
 "katana":skill("Katana do Tio","刀","enemy",12,115,"damage","Corte mágico contra o inimigo escolhido.",14),
 "repulsion":skill("Aniquiladora de Trevas","✺","area",18,62,"slow","Repulsão da espada; dano e lentidão.",18,11,5),
 "life":skill("Devoradora de Vida","✦","enemy",23,105,"drain","Corte que devolve parte da vida ao espadachim.",14),
 "shear":skill("Cisalhamento do Ar","≋","area",15,80,"damage","Lâminas de ar atravessam a área escolhida.",30,12),
 "yin":skill("Cura Yin-Yang","✚","ally",21,100,"heal","Canaliza Shin para recuperar um aliado.",29),
 "hurricane":skill("Aura Furacão","◉","self",25,58,"dome","Vórtice de ar protege James e repele inimigos próximos.",0,15,5)
}
# Proposed TD stats, not literal tabletop values. 2 initial maneuvers, 1 unlock.
HEROES={
 "krystal":dict(name="Krystal",role="Justiceira tecnológica",hp=190,atk=15,defense=4,range=26,interval=2,posture="Precisão",posture_desc="Ganha EXP ao acertar inimigos com ataques e dispositivos.",skills=["inferner","trap","rescue"],color="#37c9cd"),
 "liz":dict(name="Liz",role="Arqueira ritualista",hp=145,atk=21,defense=2,range=32,interval=3,posture="Ritual",posture_desc="Ganha EXP ao acertar inimigos e usar seus rituais.",skills=["solar","paralysis","hercules"],color="#d6a2ff"),
 "vikki":dict(name="Vikki",role="Shura do fogo · wrestler",hp=325,atk=25,defense=9,range=12,interval=2,posture="Proteção",posture_desc="Ganha EXP por dano recebido e por conter inimigos.",skills=["swing","dome","deathlock"],color="#ff8060"),
 "yuina":dict(name="Yuina",role="Ninja vidente",hp=165,atk=11,defense=3,range=19,interval=2,posture="Presságio",posture_desc="Ganha EXP ao prevenir dano e retardar inimigos; prever uma entrada de inimigo também conta.",skills=["vision","premonition","rewind"],color="#a29cf9"),
 "tenma":dict(name="Tenma",role="Ninja telecinético",hp=210,atk=17,defense=5,range=25,interval=2,posture="Controle",posture_desc="Ganha EXP ao causar dano ou controlar o avanço inimigo.",skills=["telekinesis","forcefield","crush"],color="#87a9ff"),
 "cory":dict(name="Cory",role="Teletransportador · Taekwondo",hp=205,atk=19,defense=5,range=13,interval=1,posture="Mobilidade",posture_desc="Ganha EXP ao acertar chutes e deslocar ou resgatar alvos.",skills=["fuzilar","remote","evacuate"],color="#55d7b0"),
 "matt":dict(name="Matt",role="Caçador de demônios",hp=245,atk=32,defense=6,range=13,interval=2,posture="Disciplina",posture_desc="Ganha EXP por acertos e bônus ao abater um inimigo.",skills=["katana","repulsion","life"],color="#f2d2a2"),
 "james":dict(name="James",role="Shura do ar · Kung Fu",hp=275,atk=23,defense=7,range=17,interval=2,posture="Heroísmo",posture_desc="Ganha EXP ao bloquear inimigos, causar dano e recuperar aliados.",skills=["shear","yin","hurricane"],color="#b5e97f")
}
ENEMY={
 "scout":("Zangão batedor",70,2.4,12,0,1,False),
 "guard":("Zangão de combate",125,1.9,18,2,2,False),
 "sniper":("Zangão de suporte",90,2.0,11,1,2,True),
 "construct":("Constructo",250,1.3,26,5,3,False),
 "drone":("Drone arcano",120,2.05,14,2,2,True),
 "boss":("Dragão mecânico",650,1.1,36,7,5,False)
}
WAVES=[
 ["scout","scout","guard","scout","guard","scout","scout","guard"],
 ["guard","scout","sniper","guard","scout","sniper","guard","scout","sniper","guard"],
 ["construct","drone","guard","scout","drone","construct","guard","sniper","drone","guard","scout"],
 ["construct","sniper","drone","construct","guard","sniper","scout","guard","drone","construct","sniper","guard"],
 ["construct","drone","sniper","boss","construct","drone","guard","sniper","construct","guard","drone","guard"]
]
TOTAL_THREAT=sum(ENEMY[e][5] for w in WAVES for e in w)
class GameEngine:
 def __init__(self,seed=42):
    self.reset(seed)
 def reset(self,seed=42):
    self.seed=int(seed);self.rng=random.Random(seed);self.tick=0;self.estado="PREP";self.vidas=20;self.onda_idx=0
    self.slots={f"S{i+1}":dict(id=f"S{i+1}",x=x,y=y,hero=None) for i,(x,y) in enumerate(SLOTS)}
    self.heroes={}
    for id,d in HEROES.items():
        h=deepcopy(d);h.update(id=id,hp=d["hp"],hp_max=d["hp"],xp=0,level=1,slot=None,respawn_at=0,shield=0,buff=0,buff_until=0,basic_at=0,
                              moves=[dict(id=s,level=1,ready_at=0) for s in d["skills"][:2]])
        self.heroes[id]=h
    self.enemies=[];self.pending=[];self.next_deploy=0;self.next_wave_at=None;self.serial=0;self.total_abates=0;self.total_fugas=0;self.log=[]
    self.draft_opcoes=[];self.draft_hero=None;self.drago_trace=[];self.drago_waves=[];self.drago_offers=[];self.drago_choices=[];self.drago_actions=[];self.drago_casts=[];self.drago_truncated=False;self.committed=set();self.events=[];self.wave_start=0
 def event(self,text):
    self.log.append(f"T{self.tick} · {text}");self.log=self.log[-100:]
 def active(self):
    return [h for h in self.heroes.values() if h["slot"] is not None and h["hp"]>0]
 def can_deploy(self,hid,sid):
    h=self.heroes.get(hid);s=self.slots.get(sid)
    return bool(h and s and h["slot"] is None and s["hero"] is None and self.tick>=max(self.next_deploy,h["respawn_at"]) and self.estado in ("PREP","EM_ONDA"))
 def place_hero(self,sid,hid):
    if not self.can_deploy(hid,sid):return False
    h=self.heroes[hid];s=self.slots[sid]
    h.update(slot=sid,x=s["x"],y=s["y"],hp=h["hp_max"],shield=0,buff=0,buff_until=0,basic_at=self.tick)
    for m in h["moves"]:m["ready_at"]=max(self.tick,m["ready_at"])
    s["hero"]=hid;self.next_deploy=self.tick+DEPLOY_DELAY;self.committed.add(hid)
    self.drago_actions.append([self.tick,"place",sid,hid]);self.event(h["name"]+" entrou em combate.")
    if self.estado=="PREP":
        self.estado="EM_ONDA";self.start_wave();self.sample()
    return True
 def start_wave(self):
    self.wave_start=self.tick;self.next_wave_at=None
    self.pending=[(self.tick+2+i*4,self.rng.choice(list(ROUTES)),kind) for i,kind in enumerate(WAVES[self.onda_idx])]
    # Ensure both routes occur; deployment policy can plan against both.
    if len(self.pending)>1:
        a,_,k=self.pending[0];self.pending[0]=(a,"oeste",k)
        a,_,k=self.pending[1];self.pending[1]=(a,"norte",k)
    self.drago_waves.append(dict(wave=self.onda_idx+1,tick=self.tick,formation=[dict(slot=s["id"],hero=s["hero"]) for s in self.slots.values()],policies={h["id"]:[[m["id"],m["level"],SKILLS[m["id"]]["target"]] for m in h["moves"]] for h in self.active()}))
    self.event("Onda "+str(self.onda_idx+1)+" começou.")
 def spawn(self,kind,route):
    name,hp,speed,atk,armor,cost,ranged=ENEMY[kind];self.serial+=1;x,y=point(route,0)
    self.enemies.append(dict(id=self.serial,kind=kind,name=name,hp=hp,hp_max=hp,speed=speed,atk=atk,armor=armor,cost=cost,ranged=ranged,route=route,p=0,x=x,y=y,blocked=None,bypass=[],stun=0,slow=0,attack_at=self.tick+1))
    for h in self.active():
        if h["id"]=="yuina":self.xp(h,2)
 def xp(self,h,n):
    if h["slot"] is not None and h["hp"]>0 and h["level"]<5:h["xp"]+=n
 def threshold(self,h):return 32+18*(h["level"]-1)
 def hit(self,h,e,amount):
    if e["hp"]<=0:return 0
    before=e["hp"];e["hp"]=max(0,before-max(1,amount-e["armor"]));actual=before-e["hp"]
    gain={"krystal":2,"liz":2,"vikki":1,"yuina":1,"tenma":2,"cory":2,"matt":2,"james":1}[h["id"]];self.xp(h,gain)
    if e["hp"]<=0:
        self.total_abates+=1;self.xp(h,9 if h["id"]=="matt" else 4)
    return actual
 def hurt(self,h,dmg):
    remaining=max(1,dmg-h["defense"]);shield=min(h["shield"],remaining);h["shield"]-=shield;remaining-=shield
    if remaining:
        h["hp"]=max(0,h["hp"]-remaining)
        if h["id"]=="vikki":self.xp(h,max(1,int(remaining/8)))
    if h["hp"]<=0:
        sid=h["slot"];self.slots[sid]["hero"]=None;h["slot"]=None;h["respawn_at"]=self.tick+DEPLOY_DELAY
        self.drago_actions.append([self.tick,"remove",sid,h["id"]]);self.event(h["name"]+" caiu. Retorno em 30 s.")
        for e in self.enemies:
            if e["blocked"]==h["id"]:e["blocked"]=None
 def is_ready(self,h,m):return h["slot"] is not None and h["hp"]>0 and self.tick>=m["ready_at"]
 def valid_target(self,h,m,target):
    s=SKILLS[m["id"]];kind=s["target"]
    if kind=="self":return h if target==h["id"] else None
    if kind=="ally":
        a=self.heroes.get(target) if isinstance(target,str) else None
        return a if a and a["slot"] and a["hp"]>0 and dist(h,a)<=s["range"] else None
    if kind=="enemy":
        e=next((e for e in self.enemies if e["id"]==target and e["hp"]>0),None)
        return e if e and dist(h,e)<=s["range"] else None
    if kind=="area" and isinstance(target,list) and len(target)==2 and all(isinstance(v,(int,float)) and math.isfinite(v) for v in target):
        p=dict(x=target[0],y=target[1])
        return p if 0<=p["x"]<=100 and 0<=p["y"]<=75 and dist(h,p)<=s["range"] else None
    return None
 def cast(self,hid,mid,target):
    if self.estado!="EM_ONDA":return False
    h=self.heroes.get(hid)
    if not h:return False
    m=next((m for m in h["moves"] if m["id"]==mid),None)
    if not m or not self.is_ready(h,m):return False
    s=SKILLS[mid];a=self.valid_target(h,m,target)
    if a is None:return False
    level=m["level"];power=round(s["power"]*(1+.24*(level-1)));duration=s["duration"]+level-1
    targets=([a] if s["target"]=="enemy" else [e for e in self.enemies if e["hp"]>0 and dist(a,e)<=s["radius"]]) if s["target"] in ("enemy","area","self") else []
    kind=s["kind"]
    if kind in ("heal","shield","buff"):
        if kind=="heal": actual=min(power,a["hp_max"]-a["hp"]);a["hp"]+=actual
        elif kind=="shield":actual=max(0,min(power,100-a["shield"]));a["shield"]+=actual
        else:actual=power;a["buff"]=power;a["buff_until"]=self.tick+duration
        if actual>0:self.xp(h,8+min(10,int(actual/10)))
    else:
        if kind=="dome":h["shield"]=min(120,h["shield"]+power)
        for e in targets:
            if power:self.hit(h,e,power)
            if e["hp"]<=0:continue
            if kind in ("slow","stun","knockback","dome"):
                self.xp(h,4)
                if kind=="slow":e["slow"]=max(e["slow"],self.tick+duration)
                elif kind=="stun":e["stun"]=max(e["stun"],self.tick+duration)
                else:
                    e["p"]=max(0,e["p"]-(14 if mid=="remote" else 8));e["x"],e["y"]=point(e["route"],e["p"]);e["blocked"]=None;e["stun"]=max(e["stun"],self.tick+duration)
            if kind=="drain":h["hp"]=min(h["hp_max"],h["hp"]+power*.35)
        if targets:self.xp(h,4)
    m["ready_at"]=self.tick+s["cd"];self.drago_casts.append([self.tick,hid,mid,target]);self.event(h["name"]+": "+s["name"])
    self.events.append(dict(kind="cast",hero=hid,skill=mid,x=a["x"],y=a["y"],tick=self.tick))
    self.enemies=[e for e in self.enemies if e["hp"]>0];self.maybe_draft();return True
 def maybe_draft(self):
    if self.estado!="EM_ONDA":return
    ready=[h for h in self.active() if h["level"]<5 and h["xp"]>=self.threshold(h)]
    if not ready:return
    h=sorted(ready,key=lambda h:(-h["xp"],h["id"]))[0];self.draft_hero=h["id"]
    pool=[dict(kind="melhoria",hero_id=h["id"],man_id=m["id"]) for m in h["moves"] if m["level"]<5]
    pool += [dict(kind="nova",hero_id=h["id"],man_id=id) for id in h["skills"] if id not in [m["id"] for m in h["moves"]]]
    pool += [dict(kind="melhoria",hero_id=h["id"],man_id="vitality"),dict(kind="melhoria",hero_id=h["id"],man_id="power")]
    self.draft_opcoes=self.rng.sample(pool,min(3,len(pool)));self.drago_offers.append(dict(tick=self.tick,cards=[[c["kind"],c["hero_id"],c["man_id"]] for c in self.draft_opcoes]));self.estado="DRAFT"
 def choose_draft(self,index):
    if self.estado!="DRAFT" or not isinstance(index,int) or not 0<=index<len(self.draft_opcoes):return False
    c=self.draft_opcoes[index];h=self.heroes[c["hero_id"]];h["xp"]-=self.threshold(h);h["level"]+=1;h["hp_max"]+=12;h["hp"]=min(h["hp_max"],h["hp"]+12);h["atk"]+=2
    mid=c["man_id"]
    if c["kind"]=="nova":h["moves"].append(dict(id=mid,level=1,ready_at=self.tick))
    elif mid=="vitality":h["hp_max"]+=35;h["hp"]+=35;h["defense"]+=1
    elif mid=="power":h["atk"]+=6
    else:next(m for m in h["moves"] if m["id"]==mid)["level"]+=1
    self.drago_choices.append(dict(tick=self.tick,index=index,card=[c["kind"],c["hero_id"],mid]));self.event(h["name"]+" evoluiu para Nv. "+str(h["level"]));self.draft_opcoes=[];self.draft_hero=None;self.estado="EM_ONDA";self.maybe_draft();return True
 def step_tick(self):
    if self.estado!="EM_ONDA":return False
    self.tick+=1;self.events=[e for e in self.events if e["tick"]>=self.tick-1]
    if self.next_wave_at is not None and self.tick>=self.next_wave_at:
        self.onda_idx+=1;self.start_wave()
    while self.pending and self.pending[0][0]<=self.tick:
        _,route,kind=self.pending.pop(0);self.spawn(kind,route)
    # Ordinary attacks only; no active maneuver is ever invoked here.
    for h in self.active():
        targets=[e for e in self.enemies if e["hp"]>0 and dist(h,e)<=h["range"]]
        if targets and self.tick>=h["basic_at"]:
            e=max(targets,key=lambda e:e["p"]/ROUTE_CACHE[e["route"]][1]);self.hit(h,e,h["atk"]+(h["buff"] if self.tick<h["buff_until"] else 0));h["basic_at"]=self.tick+h["interval"]
    self.enemies=[e for e in self.enemies if e["hp"]>0]
    for e in self.enemies:
        if e["stun"]>self.tick:continue
        if e["ranged"]:
            nearby=[h for h in self.active() if dist(h,e)<=17]
            if nearby and self.tick>=e["attack_at"]:
                self.hurt(min(nearby,key=lambda h:dist(h,e)),e["atk"]);e["attack_at"]=self.tick+4
        else:
            h=self.heroes.get(e["blocked"])
            if h is None or h["slot"] is None or dist(e,h)>11:e["blocked"]=None
            if not e["blocked"]:
                candidates=sorted([h for h in self.active() if dist(h,e)<=8.5 and h["id"] not in e["bypass"]],key=lambda h:dist(h,e))
                for h in candidates:
                    if sum(1 for o in self.enemies if o["hp"]>0 and o["blocked"]==h["id"])>=MAX_BLOCK:
                        e["bypass"].append(h["id"]);continue
                    e["blocked"]=h["id"];self.xp(h,5 if h["id"] in ("vikki","james") else 1);break
            if e["blocked"]:
                h=self.heroes[e["blocked"]]
                if self.tick>=e["attack_at"]:self.hurt(h,e["atk"]);e["attack_at"]=self.tick+3
                if e["blocked"]:continue
        e["p"]+=e["speed"]*(.45 if e["slow"]>self.tick else 1);e["x"],e["y"]=point(e["route"],e["p"])
    arrived=[e for e in self.enemies if e["p"]>=ROUTE_CACHE[e["route"]][1]]
    for e in arrived:self.vidas=max(0,self.vidas-e["cost"]);self.total_fugas+=1
    self.enemies=[e for e in self.enemies if e not in arrived]
    if self.vidas<=0:self.estado="DERROTA"
    elif not self.enemies and not self.pending and self.next_wave_at is None:
        if self.onda_idx==MAX_WAVES-1:self.estado="VITORIA"
        else:self.next_wave_at=self.tick+8;self.event("Próxima onda em 8 s.")
    if self.estado=="EM_ONDA":self.maybe_draft()
    self.sample();return True
 def sample(self):
    if len(self.drago_trace)>=6000:self.drago_truncated=True;return
    committed=[self.heroes[k] for k in self.committed]
    maximum=sum(h["hp_max"] for h in committed)
    readiness=sum(max(0,h["hp"]) for h in self.active())/maximum if maximum else 0
    threat=(sum(ENEMY[k][5] for w in WAVES[self.onda_idx+1:] for k in w)+sum(ENEMY[k][5] for _,_,k in self.pending)+sum(e["cost"]*e["hp"]/e["hp_max"] for e in self.enemies))/TOTAL_THREAT
    if self.estado=="VITORIA":threat=0
    a=(self.vidas/20)*readiness-threat
    self.drago_trace.append([self.tick,self.vidas,round(readiness,6),round(threat,6),round(a,6)])
 def export_state(self):
    hs=[]
    for h in self.heroes.values():
        item={k:v for k,v in h.items() if k!="moves"};item["moves"]=[{**SKILLS[m["id"]],**m,"remaining":max(0,m["ready_at"]-self.tick),"available":self.is_ready(h,m)} for m in h["moves"]]
        item["next"]=self.threshold(h);item["ready"]=any(m["available"] for m in item["moves"]);item["blocked"]=sum(e["blocked"]==h["id"] for e in self.enemies);item["deploy_wait"]=max(0,self.next_deploy-self.tick,h["respawn_at"]-self.tick);hs.append(item)
    return dict(seed=self.seed,tick=self.tick,estado=self.estado,vidas=self.vidas,wave=self.onda_idx+1,heroes=hs,slots=list(self.slots.values()),enemies=self.enemies,routes=ROUTES,deploy_wait=max(0,self.next_deploy-self.tick),draft=self.draft_opcoes,draft_hero=self.draft_hero,skills=SKILLS,events=self.events,logs=self.log,kills=self.total_abates,escapes=self.total_fugas,drago=dict(trace=self.drago_trace,waves=self.drago_waves,offers=self.drago_offers,choices=self.drago_choices,actions=self.drago_actions,casts=self.drago_casts,truncated=self.drago_truncated))
game=GameEngine()
def api_state():return json.dumps(game.export_state(),ensure_ascii=False)
def api_reset(seed=42):
    game.reset(seed);return api_state()
def api_deploy(hid,sid):
    game.place_hero(sid,hid);return api_state()
def api_tick():
    game.step_tick();return api_state()
def api_cast(hid,mid,target):
    game.cast(hid,mid,target);return api_state()
def api_choose(index):
    game.choose_draft(index);return api_state()
