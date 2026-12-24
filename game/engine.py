import math, random, json
from copy import deepcopy

# Gakko Chikara TD — one combat tick = one second, deterministic engine.
DEPLOY_DELAY = 30
MAX_BLOCK = 4
MAX_WAVES = 5
SLOTS = [(18,35.5),(34.5,37.375),(39.625,49.625),(62.375,28.625),(87.875,40.25),(84.875,27.5),(45.5,43),(55.5,64)]
START_LEVEL=5
MAX_LEVEL=9
PHYSICAL="Físico"; ENERGY="Energia"; MYSTIC="Místico"
BEATS={PHYSICAL:MYSTIC,MYSTIC:ENERGY,ENERGY:PHYSICAL}
def effectiveness(move_type,target_type):
    return 1.5 if BEATS[move_type]==target_type else .5 if BEATS[target_type]==move_type else 1.0
def cooldown(base,speed):
    return max(1,math.ceil(base*100/max(1,speed)))
def damage_value(attacker,defender,move,rank=1,roll=100,critical=False,spread=False,buff=0,modifier=1):
    typ=move["type"];atk=attacker["impact"] if typ==PHYSICAL else attacker["power"];defense=defender["armor"] if typ==PHYSICAL else defender["ward"]
    power=round(move["power"]*(1+.24*(rank-1)));base=((2*attacker["level"]//5+2)*power*(atk+buff)//max(1,defense))//50+2
    stab=1.25 if typ==attacker["type"] else 1
    return max(1,math.floor(base*(.75 if spread else 1)*(1.5 if critical else 1)*roll/100*stab*effectiveness(typ,defender["type"])*modifier))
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
# Every move is a shared definition. Assignment as basic or manual belongs to the character.
SKILLS.update({
 "pistol":skill("Disparo de pistola","⊙","enemy",2,65,"damage","Disparo automático da pistola tecnológica.",28),
 "arrow":skill("Flecha solar","☀","enemy",3,75,"damage","Flecha de energia ritualística do arco solar.",34),
 "wrestle":skill("Soco de luta livre","✊","enemy",2,65,"damage","Soco corpo a corpo.",12),
 "shuriken":skill("Arremessar Shuriken","✦","enemy",3,65,"damage","Projétil físico ninja de longo alcance.",30),
 "push":skill("Impulso telecinético","✧","enemy",2,60,"damage","Impacto de energia telecinética.",25),
 "kick":skill("Chute Taekwondo","⚡","enemy",2,70,"damage","Chute rápido, golpe físico.",13),
 "slash":skill("Corte de espada","刀","enemy",2,80,"damage","Corte físico com katana.",13),
 "palm":skill("Palma do vento","≋","enemy",2,65,"damage","Golpe de kung fu imbuído de vento.",17),
 "enemy_baton":skill("Bastão do Zangão","✦","enemy",3,50,"damage","Ataque de bastão.",11),
 "enemy_whip":skill("Chicote elétrico","⚡","enemy",3,65,"damage","Chicote energizado.",11),
 "enemy_shot":skill("Disparo do Zangão","⊙","enemy",4,65,"damage","Fogo tecnológico.",19),
 "enemy_blade":skill("Lâmina de elite","刀","enemy",3,90,"damage","Espada tecnológica.",11),
 "enemy_cannon":skill("Canhão do suit","✴","enemy",3,85,"damage","Disparo de energia.",20),
 "retaliation":skill("Calor residual","♨","enemy",1,30,"damage","Retaliação de fogo.",11)
})
# Types apply to every maneuver, including the shared shuriken.
TYPES={
 "pistol":PHYSICAL,"inferner":PHYSICAL,"trap":PHYSICAL,"rescue":PHYSICAL,
 "arrow":MYSTIC,"solar":MYSTIC,"paralysis":MYSTIC,"hercules":MYSTIC,
 "wrestle":PHYSICAL,"swing":PHYSICAL,"dome":ENERGY,"deathlock":PHYSICAL,
 "shuriken":PHYSICAL,"vision":ENERGY,"premonition":ENERGY,"rewind":ENERGY,
 "push":ENERGY,"telekinesis":ENERGY,"forcefield":ENERGY,"crush":ENERGY,
 "kick":PHYSICAL,"fuzilar":ENERGY,"remote":ENERGY,"evacuate":ENERGY,
 "slash":PHYSICAL,"katana":PHYSICAL,"repulsion":MYSTIC,"life":MYSTIC,
 "palm":ENERGY,"shear":ENERGY,"yin":ENERGY,"hurricane":ENERGY,
 "enemy_baton":PHYSICAL,"enemy_whip":ENERGY,"enemy_shot":PHYSICAL,"enemy_blade":PHYSICAL,"enemy_cannon":ENERGY,"retaliation":ENERGY
}
for key,s in SKILLS.items():
    s["type"]=TYPES[key]
    s["effect"]="slash" if key in ("slash","katana","life","repulsion","enemy_blade","shuriken") else "impact" if TYPES[key]==PHYSICAL else "energy" if TYPES[key]==ENERGY else "mystic"
# Base power is not damage. Utility values are explicit PV/attribute deltas.
for key,value in {"rescue":18,"hercules":8,"vision":17,"rewind":24,"forcefield":25,"evacuate":20,"yin":24,"dome":65,"hurricane":70}.items(): SKILLS[key]["power"]=value
SKILLS["dome"]["desc"]="Causa dano energético em área, repele inimigos e concede barreira de 15 PV."
SKILLS["hurricane"]["desc"]="Causa dano energético em área, repele inimigos e concede barreira de 15 PV."
SKILLS["hercules"]["desc"]="Aumenta Impacto e Poder do aliado em 8 durante 12 s."
SKILLS["life"]["desc"]="Corte místico que restaura 35% do dano efetivamente causado."
SKILLS["vision"]["desc"]="Prevê o ataque e concede uma barreira de 17 PV."
PASSIVES={
 "precision":("Mira assistida","Sempre ativa: +15% de dano de manobras físicas."),
 "solar_focus":("Ressonância solar","Sempre ativa: +10% de dano de manobras místicas."),
 "flame":("Corpo em chamas","Ao receber um golpe corpo a corpo, retalia com Calor residual (Energia, potência 30), se sobreviver."),
 "premonition":("Premonição","Evita o golpe fatal, mantém 1 PV; invulnerável por 4 s, sem atacar nem usar manobras. Recarga de 18 s desde o gatilho."),
 "reactive":("Barreira reativa","Reduz o próximo dano recebido em 40%. Recarga de 14 s."),
 "teleport":("Teleporte reflexo","Evita completamente um ataque recebido. Recarga de 12 s."),
 "hunter":("Instinto de caçador","Sempre ativo: +20% de dano contra inimigos com menos de 35% de PV."),
 "flow":("Fluxo de Shin","A cada 10 s, recupera 6% dos PV máximos do próprio James e do aliado ferido mais próximo em até 22 unidades."),
 "adaptive":("Blindagem adaptativa","Reduz o primeiro dano recebido em 50%; recarga de 8 s."),
 "repair":("Suit autorreparável","Recupera 5% dos PV máximos a cada 10 s. Imune a recuo; atordoamento limitado a 3 s com 5 s de imunidade depois.")
}
def hero(name,role,typ,hp,impact,armor,power,ward,speed,basic,posture,posture_desc,skills,passive,color):
    return dict(name=name,role=role,type=typ,hp=hp,impact=impact,armor=armor,power=power,ward=ward,speed=speed,basic_id=basic,range=SKILLS[basic]["range"],interval=cooldown(SKILLS[basic]["cd"],speed),posture=posture,posture_desc=posture_desc,skills=skills,passive=passive,color=color)
HEROES={
 "krystal":hero("Krystal","Justiceira tecnológica",PHYSICAL,66,33,25,18,22,110,"pistol","Precisão","EXP por acertos e dispositivos.",["inferner","trap","rescue"],"precision","#37c9cd"),
 "liz":hero("Liz","Arqueira ritualista",MYSTIC,54,15,18,42,32,90,"arrow","Ritual","EXP por acertos e rituais.",["solar","paralysis","hercules"],"solar_focus","#d6a2ff"),
 "vikki":hero("Vikki","Shura do fogo · wrestler",ENERGY,94,40,38,35,30,85,"wrestle","Proteção","EXP por dano recebido e inimigos contidos.",["swing","dome","deathlock"],"flame","#ff8060"),
 "yuina":hero("Yuina","Ninja vidente",ENERGY,58,24,20,29,32,125,"shuriken","Presságio","EXP por previsão de entradas, prevenção e retardamento.",["vision","premonition","rewind"],"premonition","#a29cf9"),
 "tenma":hero("Tenma","Ninja telecinético",ENERGY,70,26,28,40,35,100,"push","Controle","EXP por dano e controle do avanço.",["shuriken","forcefield","telekinesis","crush"],"reactive","#87a9ff"),
 "cory":hero("Cory","Teletransportador · Taekwondo",ENERGY,68,34,25,33,26,145,"kick","Mobilidade","EXP por chutes, deslocamentos e resgates.",["fuzilar","remote","evacuate"],"teleport","#55d7b0"),
 "matt":hero("Matt","Caçador de demônios",PHYSICAL,80,46,33,31,25,100,"slash","Disciplina","EXP por acertos e bônus por abates.",["katana","repulsion","life"],"hunter","#f2d2a2"),
 "james":hero("James","Shura do ar · Kung Fu",ENERGY,88,37,34,37,33,105,"palm","Heroísmo","EXP por bloqueio, dano e recuperação.",["shear","yin","hurricane"],"flow","#b5e97f")
}
def mob(name,typ,level,hp,impact,armor,power,ward,speed,move_speed,cost,ranged,basic,sprite,passive=None):
    return dict(name=name,type=typ,level=level,hp=hp,impact=impact,armor=armor,power=power,ward=ward,speed=speed,move_speed=move_speed,cost=cost,ranged=ranged,basic_id=basic,sprite=sprite,passive=passive)
ENEMY={
 "scout":mob("Zangão batedor",PHYSICAL,2,22,20,18,14,17,120,2.7,1,False,"enemy_baton",0),
 "guard":mob("Zangão de combate",PHYSICAL,3,32,28,27,18,21,95,2.0,2,False,"enemy_baton",1),
 "whip":mob("Zangão de Chicote",ENERGY,3,31,24,20,31,24,105,2.25,2,False,"enemy_whip",2),
 "sniper":mob("Zangão atirador",PHYSICAL,3,25,30,19,20,23,105,2.1,2,True,"enemy_shot",3),
 "construct":mob("Zangão pesado",PHYSICAL,4,59,38,38,26,30,75,1.4,3,False,"enemy_baton",4),
 "drone":mob("Zangão a jato",ENERGY,4,38,25,23,36,25,130,2.8,2,True,"enemy_cannon",5),
 "elite":mob("Zangão de elite",PHYSICAL,5,78,44,44,32,36,100,1.7,4,False,"enemy_blade",6,"adaptive"),
 "boss":mob("Zangão Chefe",ENERGY,7,150,55,48,55,48,95,1.3,5,True,"enemy_cannon",7,"repair")
}
WAVES=[
 ["scout","scout","guard","scout","guard","scout","scout","guard"],
 ["guard","scout","sniper","whip","scout","sniper","guard","whip","sniper","guard"],
 ["construct","drone","guard","whip","drone","construct","guard","sniper","drone","whip","scout"],
 ["construct","sniper","drone","elite","whip","sniper","scout","guard","drone","construct","sniper","elite"],
 ["construct","drone","sniper","boss","elite","drone","whip","sniper","construct","elite","drone","guard"]
]
TOTAL_THREAT=sum(ENEMY[e]["cost"] for w in WAVES for e in w)
class GameEngine:
 def __init__(self,seed=42):
    self.reset(seed)
 def reset(self,seed=42):
    self.seed=int(seed);self.rng=random.Random(seed);self.tick=0;self.estado="PREP";self.vidas=20;self.onda_idx=0
    self.slots={f"S{i+1}":dict(id=f"S{i+1}",x=x,y=y,hero=None) for i,(x,y) in enumerate(SLOTS)}
    self.heroes={}
    for id,d in HEROES.items():
        h=deepcopy(d);h.update(id=id,hp=d["hp"],hp_max=d["hp"],xp=0,level=START_LEVEL,slot=None,respawn_at=0,shield=0,buff=0,buff_until=0,basic_at=0,passive_at=0,immune_until=0,
                              basic_level=1,
                              moves=[dict(id=s,level=1,ready_at=0) for s in d["skills"][:2]])
        self.heroes[id]=h
    self.enemies=[];self.pending=[];self.next_deploy=0;self.next_wave_at=None;self.serial=0;self.total_abates=0;self.total_fugas=0;self.log=[]
    self.draft_opcoes=[];self.draft_hero=None;self.drago_trace=[];self.drago_waves=[];self.drago_offers=[];self.drago_choices=[];self.drago_actions=[];self.drago_casts=[];self.drago_truncated=False;self.committed=set();self.events=[];self.event_serial=0;self.wave_start=0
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
    h.update(slot=sid,x=s["x"],y=s["y"],hp=h["hp_max"],shield=0,buff=0,buff_until=0,basic_at=self.tick,immune_until=0)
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
    d=deepcopy(ENEMY[kind]);self.serial+=1;x,y=point(route,0)
    d.update(id=self.serial,kind=kind,hp_max=d["hp"],route=route,p=0,x=x,y=y,blocked=None,bypass=[],stun=0,slow=0,attack_at=self.tick+1,control_at=0,passive_at=self.tick if d["passive"]=="adaptive" else self.tick+10)
    self.enemies.append(d)
    for h in self.active():
        if h["id"]=="yuina":self.xp(h,2)
 def xp(self,h,n):
    if h["slot"] is not None and h["hp"]>0 and h["level"]<MAX_LEVEL:h["xp"]+=n
 def threshold(self,h):return 32+18*(h["level"]-START_LEVEL)
 def emit(self,kind,**event):
    self.event_serial+=1;self.events.append(dict(id=self.event_serial,kind=kind,tick=self.tick,**event))
 def attack_damage(self,a,d,s,rank=1,spread=False):
    modifier=1
    if a.get("passive")=="precision" and s["type"]==PHYSICAL:modifier*=1.15
    if a.get("passive")=="solar_focus" and s["type"]==MYSTIC:modifier*=1.1
    if a.get("passive")=="hunter" and d["hp"]/d["hp_max"]<.35:modifier*=1.2
    critical=self.rng.randrange(24)==0
    roll=self.rng.randint(85,100)
    return damage_value(a,d,s,rank,roll,critical,spread,a.get("buff",0) if self.tick<a.get("buff_until",0) else 0,modifier),critical
 def hit(self,h,e,s,rank=1,spread=False):
    if e["hp"]<=0:return 0
    dmg,crit=self.attack_damage(h,e,s,rank,spread)
    if e["passive"]=="adaptive" and self.tick>=e["passive_at"]:
        dmg=max(1,dmg//2);e["passive_at"]=self.tick+8
    before=e["hp"];e["hp"]=max(0,before-dmg);actual=before-e["hp"]
    self.emit("hit",attacker=h["id"],target=e["id"],x=e["x"],y=e["y"],damage=actual,effect=s["effect"],critical=crit,type=s["type"],effectiveness=effectiveness(s["type"],e["type"]))
    gain={"krystal":2,"liz":2,"vikki":1,"yuina":1,"tenma":2,"cory":2,"matt":2,"james":1}[h["id"]];self.xp(h,gain)
    if e["hp"]<=0:self.total_abates+=1;self.xp(h,9 if h["id"]=="matt" else 4)
    return actual
 def hurt(self,h,dmg,attacker=None,move=None,crit=False):
    if h["hp"]<=0 or h["slot"] is None:return 0
    if self.tick<h["immune_until"]:
        self.emit("status",x=h["x"],y=h["y"],label="Imune",target=h["id"]);return 0
    if h["passive"]=="teleport" and self.tick>=h["passive_at"]:
        h["passive_at"]=self.tick+12;self.emit("status",x=h["x"],y=h["y"],label="Esquiva",target=h["id"]);return 0
    if h["passive"]=="reactive" and self.tick>=h["passive_at"]:
        dmg=max(1,math.floor(dmg*.6));h["passive_at"]=self.tick+14
    barrier=min(h["shield"],dmg);h["shield"]-=barrier;remaining=dmg-barrier
    if h["passive"]=="premonition" and remaining>=h["hp"] and self.tick>=h["passive_at"]:
        actual=max(0,h["hp"]-1);h["hp"]=1;h["immune_until"]=self.tick+4;h["passive_at"]=self.tick+18;self.xp(h,8)
        self.emit("status",x=h["x"],y=h["y"],label="Premonição",target=h["id"]);self.event("Yuina: Premonição!")
        return actual
    before=h["hp"];h["hp"]=max(0,before-remaining);actual=before-h["hp"]
    self.emit("hit",attacker=attacker["id"] if attacker else None,target=h["id"],x=h["x"],y=h["y"],damage=actual,effect=move["effect"] if move else "impact",critical=crit,type=move["type"] if move else PHYSICAL,effectiveness=effectiveness(move["type"],h["type"]) if move else 1)
    if actual and h["id"]=="vikki":self.xp(h,max(1,int(actual/3)))
    if h["hp"]<=0:
        sid=h["slot"];self.slots[sid]["hero"]=None;h["slot"]=None;h["respawn_at"]=self.tick+DEPLOY_DELAY
        self.drago_actions.append([self.tick,"remove",sid,h["id"]]);self.event(h["name"]+" caiu. Retorno em 30 s.")
        for e in self.enemies:
            if e["blocked"]==h["id"]:e["blocked"]=None
    elif attacker and not attacker["ranged"] and h["passive"]=="flame":
        self.hit(h,attacker,SKILLS["retaliation"])
    return actual
 def is_ready(self,h,m):return h["slot"] is not None and h["hp"]>0 and self.tick>=m["ready_at"] and self.tick>=h["immune_until"]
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
        if kind=="heal": actual=min(power,a["hp_max"]-a["hp"]);a["hp"]+=actual;self.emit("status",x=a["x"],y=a["y"],label="+"+str(actual)+" PV",target=a["id"])
        elif kind=="shield":actual=max(0,min(power,35-a["shield"]));a["shield"]+=actual
        else:actual=power;a["buff"]=power;a["buff_until"]=self.tick+duration
        if actual>0:self.xp(h,8+min(10,int(actual/10)))
    else:
        if kind=="dome":h["shield"]=min(35,h["shield"]+15)
        for e in targets:
            actual=self.hit(h,e,s,level,len(targets)>1) if power else 0
            if e["hp"]<=0:continue
            if kind in ("slow","stun","knockback","dome"):
                self.xp(h,4)
                if kind=="slow":e["slow"]=max(e["slow"],self.tick+duration)
                elif e["kind"]=="boss":
                    # A heavy suit cannot be held forever at a spawn point.
                    if self.tick>=e["control_at"]:
                        end=self.tick+min(3,duration);e["stun"]=max(e["stun"],end);e["control_at"]=end+5
                elif kind=="stun":e["stun"]=max(e["stun"],self.tick+duration)
                else:
                    e["p"]=max(0,e["p"]-(14 if mid=="remote" else 8));e["x"],e["y"]=point(e["route"],e["p"]);e["blocked"]=None;e["stun"]=max(e["stun"],self.tick+duration)
            if kind=="drain":h["hp"]=min(h["hp_max"],h["hp"]+math.floor(actual*.35))
        if targets:self.xp(h,4)
    m["ready_at"]=self.tick+cooldown(s["cd"],h["speed"]);self.drago_casts.append([self.tick,hid,mid,target]);self.event(h["name"]+": "+s["name"])
    self.emit("cast",hero=hid,skill=mid,x=a["x"],y=a["y"],effect=s["effect"])
    self.enemies=[e for e in self.enemies if e["hp"]>0];self.maybe_draft();return True
 def maybe_draft(self):
    if self.estado!="EM_ONDA":return
    ready=[h for h in self.active() if h["level"]<MAX_LEVEL and h["xp"]>=self.threshold(h)]
    if not ready:return
    h=sorted(ready,key=lambda h:(-h["xp"],h["id"]))[0];self.draft_hero=h["id"]
    pool=[dict(kind="melhoria",hero_id=h["id"],man_id=m["id"]) for m in h["moves"] if m["level"]<5]
    pool += [dict(kind="nova",hero_id=h["id"],man_id=id) for id in h["skills"] if id not in [m["id"] for m in h["moves"]]]
    if h["basic_level"]<5:pool.append(dict(kind="melhoria",hero_id=h["id"],man_id=h["basic_id"]))
    pool += [dict(kind="melhoria",hero_id=h["id"],man_id="vitality"),dict(kind="melhoria",hero_id=h["id"],man_id="power")]
    self.draft_opcoes=self.rng.sample(pool,min(3,len(pool)));self.drago_offers.append(dict(tick=self.tick,cards=[[c["kind"],c["hero_id"],c["man_id"]] for c in self.draft_opcoes]));self.estado="DRAFT"
 def choose_draft(self,index):
    if self.estado!="DRAFT" or not isinstance(index,int) or not 0<=index<len(self.draft_opcoes):return False
    c=self.draft_opcoes[index];h=self.heroes[c["hero_id"]];h["xp"]-=self.threshold(h);h["level"]+=1;h["hp_max"]+=5;h["hp"]=min(h["hp_max"],h["hp"]+5);h["impact"]+=2;h["power"]+=2;h["armor"]+=1;h["ward"]+=1;h["speed"]+=3;h["interval"]=cooldown(SKILLS[h["basic_id"]]["cd"],h["speed"])
    mid=c["man_id"]
    if c["kind"]=="nova":h["moves"].append(dict(id=mid,level=1,ready_at=self.tick))
    elif mid=="vitality":h["hp_max"]+=12;h["hp"]+=12;h["armor"]+=2;h["ward"]+=2
    elif mid=="power":h["impact"]+=5;h["power"]+=5
    elif mid==h["basic_id"]:h["basic_level"]+=1
    else:next(m for m in h["moves"] if m["id"]==mid)["level"]+=1
    self.drago_choices.append(dict(tick=self.tick,index=index,card=[c["kind"],c["hero_id"],mid]));self.event(h["name"]+" evoluiu para Nv. "+str(h["level"]));self.draft_opcoes=[];self.draft_hero=None;self.estado="EM_ONDA";self.maybe_draft();return True
 def step_tick(self):
    if self.estado!="EM_ONDA":return False
    self.tick+=1;self.events=[e for e in self.events if e["tick"]>=self.tick-1]
    if self.next_wave_at is not None and self.tick>=self.next_wave_at:
        self.onda_idx+=1;self.start_wave()
    while self.pending and self.pending[0][0]<=self.tick:
        _,route,kind=self.pending.pop(0);self.spawn(kind,route)
    # Only basic moves are automatic. Passives are a separate trigger system.
    for h in self.active():
        if h["passive"]=="flow" and self.tick>=h["passive_at"]:
            h["passive_at"]=self.tick+10
            allies=[a for a in self.active() if a["id"]!=h["id"] and a["hp"]<a["hp_max"] and dist(h,a)<=22]
            for a in [h]+([min(allies,key=lambda a:dist(h,a))] if allies else []):
                n=min(a["hp_max"]-a["hp"],max(1,math.floor(a["hp_max"]*.06)));a["hp"]+=n
                if n:self.xp(h,2);self.emit("status",x=a["x"],y=a["y"],label="+"+str(n)+" PV",target=a["id"])
        targets=[e for e in self.enemies if e["hp"]>0 and dist(h,e)<=h["range"]]
        if targets and self.tick>=h["basic_at"] and self.tick>=h["immune_until"]:
            e=max(targets,key=lambda e:e["p"]/ROUTE_CACHE[e["route"]][1]);self.hit(h,e,SKILLS[h["basic_id"]],h["basic_level"]);h["basic_at"]=self.tick+cooldown(SKILLS[h["basic_id"]]["cd"],h["speed"])
    self.enemies=[e for e in self.enemies if e["hp"]>0]
    for e in self.enemies:
        if e["hp"]<=0:continue
        if e["passive"]=="repair" and self.tick>=e["passive_at"]:e["hp"]=min(e["hp_max"],e["hp"]+max(1,math.floor(e["hp_max"]*.05)));e["passive_at"]=self.tick+10
        if e["stun"]>self.tick:continue
        if e["ranged"]:
            nearby=[h for h in self.active() if dist(h,e)<=SKILLS[e["basic_id"]]["range"]]
            if nearby and self.tick>=e["attack_at"]:
                h=min(nearby,key=lambda h:dist(h,e));sk=SKILLS[e["basic_id"]];n,crit=self.attack_damage(e,h,sk);self.hurt(h,n,e,sk,crit);e["attack_at"]=self.tick+cooldown(sk["cd"],e["speed"])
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
                if self.tick>=e["attack_at"]:
                    sk=SKILLS[e["basic_id"]];n,crit=self.attack_damage(e,h,sk);self.hurt(h,n,e,sk,crit);e["attack_at"]=self.tick+cooldown(sk["cd"],e["speed"])
                if e["blocked"]:continue
        e["p"]+=e["move_speed"]*(.45 if e["slow"]>self.tick else 1);e["x"],e["y"]=point(e["route"],e["p"])
    self.enemies=[e for e in self.enemies if e["hp"]>0]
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
    threat=(sum(ENEMY[k]["cost"] for w in WAVES[self.onda_idx+1:] for k in w)+sum(ENEMY[k]["cost"] for _,_,k in self.pending)+sum(e["cost"]*e["hp"]/e["hp_max"] for e in self.enemies))/TOTAL_THREAT
    if self.estado=="VITORIA":threat=0
    a=(self.vidas/20)*readiness-threat
    self.drago_trace.append([self.tick,self.vidas,round(readiness,6),round(threat,6),round(a,6)])
 def export_state(self):
    hs=[]
    for h in self.heroes.values():
        item={k:v for k,v in h.items() if k!="moves"};item["moves"]=[{**SKILLS[m["id"]],**m,"cd":cooldown(SKILLS[m["id"]]["cd"],h["speed"]),"remaining":max(0,m["ready_at"]-self.tick),"available":self.is_ready(h,m)} for m in h["moves"]]
        item["basic"]={**SKILLS[h["basic_id"]],"id":h["basic_id"],"level":h["basic_level"],"cd":cooldown(SKILLS[h["basic_id"]]["cd"],h["speed"]),"remaining":max(0,h["basic_at"]-self.tick),"automatic":True}
        item["passive_name"],item["passive_desc"]=PASSIVES[h["passive"]];item["passive_remaining"]=max(0,h["passive_at"]-self.tick);item["immune_remaining"]=max(0,h["immune_until"]-self.tick)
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
