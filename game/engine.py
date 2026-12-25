import math, random, json
from copy import deepcopy

# Gakko Chikara TD — one combat tick = one second, deterministic engine.
DEPLOY_DELAY = 30
MAX_BLOCK = 4
MAX_WAVES = 5
SLOTS = [(18,35.5),(34.5,37.375),(39.625,49.625),(62.375,28.625),(87.875,40.25),(84.875,27.5),(45.5,43),(55.5,64)]
START_LEVEL=5
MAX_LEVEL=12
PHYSICAL="Físico"; ENERGY="Energia"; MYSTIC="Místico"
BEATS={PHYSICAL:MYSTIC,MYSTIC:ENERGY,ENERGY:PHYSICAL}
def effectiveness(move_type,target_type):
    return 1.5 if BEATS[move_type]==target_type else .5 if BEATS[target_type]==move_type else 1.0
def cooldown(base,speed):
    return max(1,math.ceil(base*100/max(1,speed)))
IMPACT="Impacto"; POWER="Poder"
MENTAL={"Confusão","Medo","Pânico"}
def rank_skill(move,rank=1):
    return move["ranks"][max(1,min(5,rank))-1] if "ranks" in move else move
def effective_stat(actor,key):
    return max(1,round(actor[key]*actor.get("protection_multiplier",1)))
def damage_value(attacker,defender,move,rank=1,roll=100,critical=False,spread=False,buff=0,modifier=1,critical_boost=1):
    m=rank_skill(move,rank);typ=m["type"];category=m["category"]
    atk=effective_stat(attacker,"impact" if category==IMPACT else "power")
    defense=effective_stat(defender,"armor" if category==IMPACT else "ward")
    defense=max(1,math.floor(defense*(1-m.get("pierce",0)/100)))
    power=m["power"];base=((2*attacker["level"]//5+2)*power*(atk+buff)//defense)//50+2
    stab=1.25 if typ==attacker["type"] else 1
    return max(1,math.floor(base*(.75 if spread else 1)*(1.5*critical_boost if critical else 1)*roll/100*stab*effectiveness(typ,defender["type"])*modifier))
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
# Five individually specified ranks: power, base cooldown, reach, duration,
# radius, and optional special parameters. Support potency is its PV/stat effect.
# Design references: Ideias PCs, character sheets, Manobras Vikki, Espadas do Matt2,
# Heroes of the Nightmare MZ/GODOT; balance values are original TD adaptations.
def skill(name,icon,target,typ,category,kind,powers,cds,ranges,desc,*,durations=(0,)*5,radii=(0,)*5,extras=None,effect=None):
    ranks=[]
    for i in range(5):
        row=dict(name=name,icon=icon,target=target,type=typ,category=category,kind=kind,power=powers[i],cd=cds[i],range=ranges[i],duration=durations[i],radius=radii[i],effect=effect or ("impact" if typ==PHYSICAL else "energy" if typ==ENERGY else "mystic"))
        row.update({k:v[i] for k,v in (extras or {}).items()})
        row["desc"]=desc(row)
        ranks.append(row)
    return {**ranks[0],"ranks":ranks}
def five(n):return (n,)*5
def direct(r):return "Causa dano ao inimigo."
def shield(r):return f"Concede barreira de {r['power']} PV."
def heal(r):return f"Recupera {r['power']} PV."
def knock(r):return f"Dano, recuo de {r['knock']} unidades e atordoamento por {r['duration']} s."
def slow(r):return f"{'Dano e ' if r['power'] else ''}lentidão por {r['duration']} s."
def stun(r):return f"{'Dano e ' if r['power'] else ''}atordoamento por {r['duration']} s."
def area(r):return f"Dano em área (raio {r['radius']})."
def piercing(r):return f"Dano; ignora {r['pierce']}% da defesa da categoria."
def dome(r):return f"Dano em área, recuo {r['knock']}, atordoamento {r['duration']} s e barreira de {r['barrier']} PV."
SKILLS={
 "pistol":skill("Disparo de pistola","⊙","enemy",PHYSICAL,POWER,"damage",[55,65,75,85,100],[3,3,3,2,2],[28,28,30,30,32],direct),
 "inferner":skill("Inferner","✦","enemy",PHYSICAL,POWER,"damage",[85,100,115,130,150],[15,15,14,14,13],[30,31,32,33,35],piercing,extras={"pierce":[0,10,15,20,30]}),
 "trap":skill("Armadilha tática","⌖","area",PHYSICAL,POWER,"slow",[35,45,55,65,80],[22,22,20,20,18],[30,30,32,32,34],slow,durations=[4,5,5,6,7],radii=[10,11,12,13,14]),
 "rescue":skill("Preparo","⛨","ally",PHYSICAL,POWER,"shield",[24,32,40,50,65],[24,23,22,21,20],five(30),shield),
 "arrow":skill("Flecha do Arco Solar","☀","enemy",PHYSICAL,POWER,"damage",[55,65,80,95,110],[3,3,3,3,2],[34,34,35,36,38],direct),
 "solar":skill("Disparo Solar","☀","enemy",PHYSICAL,POWER,"damage",[105,125,145,165,190],[14,14,13,12,11],[37,37,38,40,42],piercing,extras={"pierce":[0,0,10,15,25]},effect="mystic"),
 "paralysis":skill("Paralisia","◈","enemy",MYSTIC,POWER,"stun",[0,0,0,0,0],[22,21,20,19,18],five(35),stun,durations=[4,5,6,7,8]),
 "hercules":skill("Força de Hércules","✚","ally",MYSTIC,POWER,"buff",[10,14,18,22,28],[24,24,23,22,21],five(32),lambda r:f"+{r['power']} Impacto temporário por {r['duration']} s.",durations=[10,11,12,13,15]),
 "voodoo":skill("Boneco Voodoo","✴","enemy",MYSTIC,POWER,"damage",[70,85,100,115,130],[18,18,17,16,15],[32,32,34,34,36],lambda r:f"Dano místico; fragiliza o ataque do alvo em {r['weaken']}% por {r['duration']} s.",durations=[4,5,6,7,8],extras={"weaken":[10,15,20,25,30]}),
 "wrestle":skill("Soco de wrestling","✊","enemy",PHYSICAL,IMPACT,"damage",[65,75,90,105,120],[3,3,3,2,2],five(12),direct),
 "swing":skill("Giant Swing","⟳","enemy",PHYSICAL,IMPACT,"knockback",[65,80,95,110,125],[17,16,16,15,14],five(13),knock,durations=[2,3,3,4,4],extras={"knock":[5,6,8,10,12]}),
 "dome":skill("Cúpula de Fogo","♨","self",ENERGY,POWER,"dome",[55,65,75,90,105],[28,27,26,25,24],five(0),dome,durations=[2,2,3,3,4],radii=[10,11,12,13,14],extras={"knock":[4,5,6,7,8],"barrier":[18,24,30,36,45]}),
 "deathlock":skill("Scorpion Deathlock","✕","enemy",PHYSICAL,IMPACT,"stun",[75,90,105,120,140],[22,22,21,20,18],five(13),stun,durations=[5,6,7,8,9]),
 "cannon":skill("Vikki's Cannon","✴","enemy",ENERGY,POWER,"damage",[95,115,135,155,180],[28,27,26,25,24],[17,18,19,20,22],lambda r:f"Dano de fogo concentrado; consome {r['recoil']}% dos PV máximos.",extras={"recoil":[2,2,2,2,2]}),
 "shuriken":skill("Arremessar Shuriken","✦","enemy",PHYSICAL,IMPACT,"damage",[50,60,70,85,100],[3,3,3,3,2],[30,30,31,32,34],lambda r:"Projétil ninja."+(f" {r['bleed_chance']}% de chance de Ferido ({r['bleed']} PV/s por {r['bleed_duration']} s)." if r['bleed_chance'] else ""),extras={"bleed_chance":[0,15,25,35,50],"bleed":[0,1,2,2,3],"bleed_duration":[0,3,3,4,4]},effect="slash"),
 "vision":skill("Sentido de Perigo","◎","ally",ENERGY,POWER,"shield",[25,32,40,50,65],[16,16,15,14,13],five(33),shield),
 "premonition":skill("Precognição","◷","area",ENERGY,POWER,"slow",five(0),[25,24,23,22,20],five(34),slow,durations=[5,6,7,8,9],radii=[12,13,14,15,16]),
 "rewind":skill("Retorno Temporal","↶","ally",ENERGY,POWER,"heal",[24,32,40,50,65],[32,30,28,26,24],five(34),lambda r:heal(r)+(" Remove estados negativos." if r['cleanse'] else ""),extras={"cleanse":[False,False,True,True,True]}),
 "push":skill("Impulso telecinético","✧","enemy",ENERGY,POWER,"damage",[55,65,75,90,105],[3,3,3,2,2],[25,25,26,27,28],direct),
 "forcefield":skill("Campo de Força","⬡","ally",ENERGY,POWER,"shield",[35,45,55,65,80],[22,21,20,19,18],five(28),shield),
 "telekinesis":skill("Telecinese","✧","enemy",ENERGY,POWER,"knockback",[70,85,100,115,135],[17,16,15,14,13],five(30),knock,durations=[2,2,3,3,4],extras={"knock":[5,6,8,10,12]}),
 "crush":skill("Rajada de Impacto","✴","area",ENERGY,IMPACT,"damage",[80,95,110,130,150],[25,24,23,22,21],five(30),area,radii=[9,10,11,12,14]),
 "kick":skill("Chute Taekwondo","⚡","enemy",PHYSICAL,IMPACT,"damage",[60,70,85,100,115],[3,3,3,2,2],five(13),direct),
 "fuzilar":skill("Fuzilar","⚡","enemy",ENERGY,IMPACT,"damage",[85,100,115,135,155],[12,12,11,10,9],[23,23,24,25,27],direct),
 "remote":skill("Teletransporte Remoto","↔","enemy",ENERGY,POWER,"knockback",[0,0,10,20,30],[22,21,20,19,18],five(24),lambda r:f"{'Dano e ' if r['power'] else ''}recuo {r['knock']} e atordoamento por {r['duration']} s.",durations=[1,2,2,3,3],extras={"knock":[9,11,13,15,18]}),
 "evacuate":skill("Resgate por Teletransporte","✚","ally",ENERGY,POWER,"shield",[20,28,36,44,55],[25,24,23,22,20],five(25),lambda r:shield(r)+(" Remove estados negativos." if r['cleanse'] else ""),extras={"cleanse":[False,True,True,True,True]}),
 "slash":skill("Corte de espada","刀","enemy",PHYSICAL,IMPACT,"damage",[65,75,90,105,120],[3,3,3,2,2],five(13),direct,effect="slash"),
 "katana":skill("Katana do Tio","刀","enemy",PHYSICAL,IMPACT,"damage",[100,115,130,150,175],[15,14,14,13,12],five(14),lambda r:f"Corte preciso; +{r['crit_bonus']} pontos percentuais de chance crítica.",extras={"crit_bonus":[5,8,10,12,15]},effect="slash"),
 "repulsion":skill("Aniquiladora de Trevas","✺","area",MYSTIC,IMPACT,"slow",[55,65,80,95,110],[24,23,22,21,20],five(18),lambda r:slow(r)+f" Reduz o dano do alvo em {r['weaken']}%.",durations=[3,4,5,6,7],radii=[8,9,10,11,12],extras={"weaken":[10,15,20,25,30]},effect="slash"),
 "life":skill("Devoradora de Vida","✦","enemy",MYSTIC,IMPACT,"drain",[90,105,120,140,160],[25,24,23,22,20],five(14),lambda r:f"Cura {r['drain']}% do dano efetivamente causado.",extras={"drain":[25,30,35,40,50]},effect="slash"),
 "drake":skill("Katana do Drake","刀","enemy",MYSTIC,IMPACT,"damage",[90,105,120,140,165],[22,21,20,19,18],five(14),piercing,extras={"pierce":[15,20,25,30,40]},effect="slash"),
 "palm":skill("Palma do vento","≋","enemy",ENERGY,IMPACT,"damage",[60,70,80,95,110],[3,3,3,2,2],[17,17,18,19,20],direct),
 "shear":skill("Cisalhamento do Ar","≋","area",ENERGY,POWER,"damage",[75,90,105,125,145],[19,18,17,16,15],five(30),area,radii=[9,10,11,12,14]),
 "yin":skill("Cura Yin-Yang","✚","ally",ENERGY,POWER,"heal",[26,34,42,52,65],[24,23,22,21,20],five(29),heal),
 "hurricane":skill("Aura Furacão","◉","self",ENERGY,POWER,"dome",[60,70,80,95,110],[28,27,26,25,24],five(0),dome,durations=[2,2,3,3,4],radii=[12,13,14,15,17],extras={"knock":[4,5,6,7,8],"barrier":[20,26,32,40,50]}),
 "enemy_baton":skill("Bastão do Zangão","✦","enemy",PHYSICAL,IMPACT,"damage",five(65),five(3),five(11),direct),
 "enemy_whip":skill("Chicote elétrico","⚡","enemy",ENERGY,IMPACT,"damage",five(75),five(3),five(11),lambda r:"Dano e chance de Paralisia.",extras={"status_chance":five(30),"status_name":five("Paralisia"),"status_duration":five(3)}),
 "enemy_shot":skill("Disparo do Zangão","⊙","enemy",PHYSICAL,POWER,"damage",five(75),five(4),five(19),direct),
 "enemy_blade":skill("Lâmina de elite","刀","enemy",PHYSICAL,IMPACT,"damage",five(95),five(3),five(11),direct,effect="slash"),
 "enemy_cannon":skill("Canhão do suit","✴","enemy",ENERGY,POWER,"damage",five(90),five(3),five(20),lambda r:"Dano e chance de Confusão.",extras={"status_chance":five(25),"status_name":five("Confusão"),"status_duration":five(5)})
}
PASSIVES={
 "headshot":("Headshot","+1 ponto percentual de chance crítica e +2% de dano crítico por nível."),
 "selfcontrol":("Autocontrole","A cada segundo, 1% de chance por nível de remover cada status mental."),
 "protection":("Proteção","+1% de PV máximos, Impacto, Armadura, Poder, Escudo e Velocidade por nível, para cada outro aliado em campo com status negativo."),
 "premonition":("Premonição","2% de chance por nível de Yuina em campo de qualquer herói evitar completamente um golpe que o mataria."),
 "cube":("O Cubo","+2% de dano por nível; cada manobra manual ofensiva consome 1% dos PV máximos."),
 "teleport":("Teletransporte","2% de chance por nível de evitar completamente um ataque recebido."),
 "fanatic":("Fanático","Cada Místico abatido por Matt concede +1% de dano contra Místicos por nível de Matt no momento do abate, até o fim da partida."),
 "heroic":("Herói","+1% de dano por nível contra inimigos de nível superior ao próprio."),
 "adaptive":("Blindagem adaptativa","Reduz o primeiro dano recebido em 50%; recarga de 8 s."),
 "repair":("Suit autorreparável","Recupera 5% dos PV máximos a cada 10 s. Imune a recuo; atordoamento limitado a 3 s com 5 s de imunidade depois.")
}
def hero(name,role,typ,hp,impact,armor,power,ward,speed,basic,posture,posture_desc,skills,passive,color):
    return dict(name=name,role=role,type=typ,hp=hp,impact=impact,armor=armor,power=power,ward=ward,speed=speed,basic_id=basic,range=SKILLS[basic]["range"],interval=cooldown(SKILLS[basic]["cd"],speed),posture=posture,posture_desc=posture_desc,skills=skills,passive=passive,color=color)
HEROES={
 "krystal":hero("Krystal","Justiceira tecnológica",PHYSICAL,110,45,55,115,65,110,"pistol","Precisão","EXP por acertos e dispositivos.",["inferner","trap","rescue"],"headshot","#37c9cd"),
 "liz":hero("Liz","Arqueira ritualista",MYSTIC,85,35,45,150,95,90,"arrow","Ritual","EXP por acertos e rituais.",["solar","paralysis","hercules","voodoo"],"selfcontrol","#d6a2ff"),
 "vikki":hero("Vikki","Shura do fogo · wrestler",ENERGY,145,95,75,65,45,75,"wrestle","Proteção","EXP por dano recebido e inimigos contidos.",["swing","dome","deathlock","cannon"],"protection","#ff8060"),
 "yuina":hero("Yuina","Ninja vidente",ENERGY,90,65,55,65,85,140,"shuriken","Presságio","EXP por previsão de entradas, prevenção e retardamento.",["vision","premonition","rewind"],"premonition","#a29cf9"),
 "tenma":hero("Tenma","Ninja telecinético",ENERGY,100,65,60,105,70,100,"push","Controle","EXP por dano e controle do avanço.",["shuriken","forcefield","telekinesis","crush"],"cube","#87a9ff"),
 "cory":hero("Cory","Teletransportador · Taekwondo",ENERGY,95,100,45,75,40,145,"kick","Mobilidade","EXP por chutes, deslocamentos e resgates.",["fuzilar","remote","evacuate"],"teleport","#55d7b0"),
 "matt":hero("Matt","Caçador de demônios",PHYSICAL,120,135,75,40,45,85,"slash","Disciplina","EXP por acertos e bônus por abates.",["katana","repulsion","life","drake"],"fanatic","#f2d2a2"),
 "james":hero("James","Shura do ar · Kung Fu",ENERGY,125,80,65,80,55,95,"palm","Heroísmo","EXP por bloqueio, dano e recuperação.",["shear","yin","hurricane"],"heroic","#b5e97f")
}
def mob(name,typ,level,hp,impact,armor,power,ward,speed,move_speed,cost,ranged,basic,sprite,passive=None):
    return dict(name=name,type=typ,level=level,hp=hp,impact=impact,armor=armor,power=power,ward=ward,speed=speed,move_speed=move_speed,cost=cost,ranged=ranged,basic_id=basic,sprite=sprite,passive=passive)
ENEMY={
 "scout":mob("Zangão batedor",PHYSICAL,2,35,40,35,30,35,120,2.7,1,False,"enemy_baton",0),
 "guard":mob("Zangão de combate",PHYSICAL,3,55,58,50,40,45,95,2.0,2,False,"enemy_baton",1),
 "whip":mob("Zangão de Chicote",ENERGY,4,55,65,43,55,48,105,2.25,2,False,"enemy_whip",2),
 "sniper":mob("Zangão atirador",PHYSICAL,4,43,40,40,78,45,105,2.1,2,True,"enemy_shot",3),
 "construct":mob("Zangão pesado",PHYSICAL,6,110,82,83,55,65,75,1.4,3,False,"enemy_baton",4),
 "drone":mob("Zangão a jato",ENERGY,6,72,50,50,82,57,130,2.8,2,True,"enemy_cannon",5),
 "elite":mob("Zangão de elite",PHYSICAL,8,145,100,90,66,78,100,1.7,4,False,"enemy_blade",6,"adaptive"),
 "boss":mob("Zangão Chefe",ENERGY,12,270,100,95,120,95,95,1.3,5,True,"enemy_cannon",7,"repair")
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
                              basic_level=1,negative={},fanatic_bonus=0,protection_multiplier=1,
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
    h.update(slot=sid,x=s["x"],y=s["y"],hp=h["hp_max"],shield=0,buff=0,buff_until=0,basic_at=self.tick,immune_until=0,negative={})
    for m in h["moves"]:m["ready_at"]=max(self.tick,m["ready_at"])
    s["hero"]=hid;self.sync_protection();self.next_deploy=self.tick+DEPLOY_DELAY;self.committed.add(hid)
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
    d.update(id=self.serial,kind=kind,hp_max=d["hp"],route=route,p=0,x=x,y=y,blocked=None,bypass=[],stun=0,slow=0,attack_at=self.tick+1,control_at=0,bleed_until=0,bleed=0,bleed_owner=None,weaken=0,weaken_until=0,passive_at=self.tick if d["passive"]=="adaptive" else self.tick+10)
    self.enemies.append(d)
    for h in self.active():
        if h["id"]=="yuina":self.xp(h,2)
 def xp(self,h,n):
    if h["slot"] is not None and h["hp"]>0 and h["level"]<MAX_LEVEL:h["xp"]+=n
 def threshold(self,h):return 32+18*(h["level"]-START_LEVEL)
 def emit(self,kind,**event):
    self.event_serial+=1;self.events.append(dict(id=self.event_serial,kind=kind,tick=self.tick,**event))
 def sync_protection(self):
    v=self.heroes["vikki"];count=sum(1 for h in self.active() if h["id"]!="vikki" and any(t>self.tick for t in h["negative"].values())) if v["slot"] else 0
    multiplier=1+.01*v["level"]*count;old=v["hp_max"];new=round(HEROES["vikki"]["hp"]*multiplier)
    v["protection_multiplier"]=multiplier
    if old!=new:
        if v["hp"]>0:v["hp"]=max(1,min(new,round(v["hp"]*new/old)))
        v["hp_max"]=new
 def passive_note(self,h):
    l=h["level"];p=h["passive"]
    return {"headshot":f"+{l} pp crítico · +{2*l}% dano crítico","selfcontrol":f"{l}%/s por estado mental","protection":f"+{round((h['protection_multiplier']-1)*100)}% atributos","premonition":f"{2*l}% contra golpe fatal","cube":f"+{2*l}% dano · 1% PV por manual ofensiva","teleport":f"{2*l}% esquiva","fanatic":f"+{h['fanatic_bonus']}% contra Místicos","heroic":f"+{l}% contra níveis superiores"}[p]
 def add_status(self,h,name,duration):
    if h["slot"] and h["hp"]>0:
        h["negative"][name]=max(h["negative"].get(name,0),self.tick+duration)
        self.emit("status",x=h["x"],y=h["y"],label=name,target=h["id"]);self.sync_protection()
 def disabled(self,h):return any(h["negative"].get(k,0)>self.tick for k in ("Paralisia","Confusão","Medo","Pânico"))
 def attack_damage(self,a,d,s,rank=1,spread=False):
    m=rank_skill(s,rank);modifier=1;passive=a.get("passive");critical_chance=1/24+m.get("crit_bonus",0)/100;crit_boost=1
    if passive=="headshot":critical_chance+=.01*a["level"];crit_boost+=.02*a["level"]
    if passive=="cube":modifier*=1+.02*a["level"]
    if passive=="fanatic" and d["type"]==MYSTIC:modifier*=1+a["fanatic_bonus"]/100
    if passive=="heroic" and d["level"]>a["level"]:modifier*=1+.01*a["level"]
    if a.get("weaken_until",0)>self.tick:modifier*=1-a["weaken"]/100
    critical=self.rng.random()<critical_chance;roll=self.rng.randint(85,100)
    buff=a.get("buff",0) if m["category"]==IMPACT and self.tick<a.get("buff_until",0) else 0
    return damage_value(a,d,m,1,roll,critical,spread,buff,modifier,crit_boost),critical
 def kill(self,h,e):
    self.total_abates+=1;self.xp(h,9 if h["id"]=="matt" else 4)
    if h["passive"]=="fanatic" and e["type"]==MYSTIC:
        h["fanatic_bonus"]+=h["level"];self.emit("status",x=h["x"],y=h["y"],label="Fanático +"+str(h["fanatic_bonus"])+"%",target=h["id"])
 def hit(self,h,e,s,rank=1,spread=False):
    if e["hp"]<=0:return 0
    m=rank_skill(s,rank);dmg,crit=self.attack_damage(h,e,m,1,spread)
    if e["passive"]=="adaptive" and self.tick>=e["passive_at"]:
        dmg=max(1,dmg//2);e["passive_at"]=self.tick+8
    before=e["hp"];e["hp"]=max(0,before-dmg);actual=before-e["hp"]
    self.emit("hit",attacker=h["id"],target=e["id"],x=e["x"],y=e["y"],damage=actual,effect=m["effect"],critical=crit,type=m["type"],effectiveness=effectiveness(m["type"],e["type"]))
    gain={"krystal":2,"liz":2,"vikki":1,"yuina":1,"tenma":2,"cory":2,"matt":2,"james":1}[h["id"]];self.xp(h,gain)
    if e["hp"]<=0:self.kill(h,e)
    elif m.get("bleed_chance",0) and self.rng.random()<m["bleed_chance"]/100:
        e.update(bleed_until=self.tick+m["bleed_duration"],bleed=m["bleed"],bleed_owner=h["id"])
        self.emit("status",x=e["x"],y=e["y"],label="Ferido",target=e["id"])
    if e["hp"]>0 and m.get("weaken",0):
        e["weaken"]=m["weaken"];e["weaken_until"]=self.tick+m["duration"]
    return actual
 def remove_hero(self,h):
    sid=h["slot"];self.slots[sid]["hero"]=None;h["slot"]=None;h["respawn_at"]=self.tick+DEPLOY_DELAY;h["negative"]={}
    self.drago_actions.append([self.tick,"remove",sid,h["id"]]);self.event(h["name"]+" caiu. Retorno em 30 s.")
    for e in self.enemies:
        if e["blocked"]==h["id"]:e["blocked"]=None
    self.sync_protection()
 def hurt(self,h,dmg,attacker=None,move=None,crit=False):
    if h["hp"]<=0 or h["slot"] is None:return 0
    if h["passive"]=="teleport" and self.rng.random()<.02*h["level"]:
        self.emit("status",x=h["x"],y=h["y"],label="Teletransporte",target=h["id"]);self.xp(h,4);return 0
    barrier=min(h["shield"],dmg);remaining=dmg-barrier
    y=self.heroes["yuina"]
    if remaining>=h["hp"] and y["slot"] and y["hp"]>0 and self.rng.random()<.02*y["level"]:
        self.xp(y,8)
        for unit in ([h] if h is y else [h,y]):self.emit("status",x=unit["x"],y=unit["y"],label="Premonição",target=unit["id"])
        self.event("Yuina: Premonição protegeu "+h["name"]+"!");return 0
    h["shield"]-=barrier;before=h["hp"];h["hp"]=max(0,before-remaining);actual=before-h["hp"]
    self.emit("hit",attacker=attacker["id"] if attacker else None,target=h["id"],x=h["x"],y=h["y"],damage=actual,effect=move["effect"] if move else "impact",critical=crit,type=move["type"] if move else PHYSICAL,effectiveness=effectiveness(move["type"],h["type"]) if move else 1)
    if actual and h["id"]=="vikki":self.xp(h,max(1,int(actual/3)))
    if h["hp"]<=0:self.remove_hero(h)
    elif move and actual and move.get("status_chance",0) and self.rng.random()<move["status_chance"]/100:
        self.add_status(h,move["status_name"],move["status_duration"])
    return actual
 def recoil(self,h,pct):
    if not pct or not h["slot"]:return
    actual=min(h["hp"],max(1,math.ceil(h["hp_max"]*pct/100)));h["hp"]-=actual
    self.emit("status",x=h["x"],y=h["y"],label="−"+str(actual)+" PV · Recuo",target=h["id"])
    if h["hp"]<=0:self.remove_hero(h)
 def is_ready(self,h,m):return h["slot"] is not None and h["hp"]>0 and self.tick>=m["ready_at"] and not self.disabled(h)
 def valid_target(self,h,m,target):
    s=rank_skill(SKILLS[m["id"]],m["level"]);kind=s["target"]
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
    s=rank_skill(SKILLS[mid],m["level"]);a=self.valid_target(h,m,target)
    if a is None:return False
    level=m["level"];power=s["power"];duration=s["duration"]
    targets=([a] if s["target"]=="enemy" else [e for e in self.enemies if e["hp"]>0 and dist(a,e)<=s["radius"]]) if s["target"] in ("enemy","area","self") else []
    kind=s["kind"]
    if kind in ("heal","shield","buff"):
        if kind=="heal": actual=min(power,a["hp_max"]-a["hp"]);a["hp"]+=actual;self.emit("status",x=a["x"],y=a["y"],label="+"+str(actual)+" PV",target=a["id"])
        elif kind=="shield":actual=max(0,min(power,math.ceil(a["hp_max"]*.6)-a["shield"]));a["shield"]+=actual
        else:actual=power;a["buff"]=power;a["buff_until"]=self.tick+duration
        if s.get("cleanse") and a["negative"]:a["negative"]={};self.sync_protection();self.emit("status",x=a["x"],y=a["y"],label="Purificado",target=a["id"]);actual=max(actual,1)
        if actual>0:self.xp(h,8+min(10,int(actual/10)))
    else:
        if kind=="dome":h["shield"]=min(math.ceil(h["hp_max"]*.6),h["shield"]+s["barrier"])
        for e in targets:
            actual=self.hit(h,e,s,1,len(targets)>1) if power else 0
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
                    e["p"]=max(0,e["p"]-s["knock"]);e["x"],e["y"]=point(e["route"],e["p"]);e["blocked"]=None;e["stun"]=max(e["stun"],self.tick+duration)
            if kind=="drain":h["hp"]=min(h["hp_max"],h["hp"]+math.floor(actual*s["drain"]/100))
        if targets:self.xp(h,4)
    m["ready_at"]=self.tick+cooldown(s["cd"],effective_stat(h,"speed"));self.drago_casts.append([self.tick,hid,mid,target]);self.event(h["name"]+": "+s["name"])
    self.emit("cast",hero=hid,skill=mid,x=a["x"],y=a["y"],effect=s["effect"])
    if s["target"] in ("enemy","area","self") and power>0 and kind not in ("heal","shield","buff"):
        self.recoil(h,s.get("recoil",0)+(1 if h["passive"]=="cube" else 0))
    self.enemies=[e for e in self.enemies if e["hp"]>0];self.maybe_draft();return True
 def maybe_draft(self):
    if self.estado!="EM_ONDA":return
    ready=[h for h in self.active() if h["level"]<MAX_LEVEL and h["xp"]>=self.threshold(h)]
    if not ready:return
    h=sorted(ready,key=lambda h:(-h["xp"],h["id"]))[0];self.draft_hero=h["id"]
    pool=[dict(kind="melhoria",hero_id=h["id"],man_id=m["id"]) for m in h["moves"] if m["level"]<5]
    pool += [dict(kind="nova",hero_id=h["id"],man_id=id) for id in h["skills"] if id not in [m["id"] for m in h["moves"]]]
    if h["basic_level"]<5:pool.append(dict(kind="melhoria",hero_id=h["id"],man_id=h["basic_id"]))
    self.draft_opcoes=self.rng.sample(pool,min(3,len(pool)));self.drago_offers.append(dict(tick=self.tick,cards=[[c["kind"],c["hero_id"],c["man_id"]] for c in self.draft_opcoes]));self.estado="DRAFT"
 def choose_draft(self,index):
    if self.estado!="DRAFT" or not isinstance(index,int) or not 0<=index<len(self.draft_opcoes):return False
    c=self.draft_opcoes[index];h=self.heroes[c["hero_id"]];h["xp"]-=self.threshold(h);h["level"]+=1;self.sync_protection()
    mid=c["man_id"]
    if c["kind"]=="nova":h["moves"].append(dict(id=mid,level=1,ready_at=self.tick))
    elif mid==h["basic_id"]:h["basic_level"]+=1
    else:next(m for m in h["moves"] if m["id"]==mid)["level"]+=1
    h["range"]=rank_skill(SKILLS[h["basic_id"]],h["basic_level"])["range"];h["interval"]=cooldown(rank_skill(SKILLS[h["basic_id"]],h["basic_level"])["cd"],effective_stat(h,"speed"))
    self.drago_choices.append(dict(tick=self.tick,index=index,card=[c["kind"],c["hero_id"],mid]));self.event(h["name"]+" evoluiu para Nv. "+str(h["level"]));self.draft_opcoes=[];self.draft_hero=None;self.estado="EM_ONDA";self.maybe_draft();return True
 def step_tick(self):
    if self.estado!="EM_ONDA":return False
    self.tick+=1;self.events=[e for e in self.events if e["tick"]>=self.tick-1]
    if self.next_wave_at is not None and self.tick>=self.next_wave_at:
        self.onda_idx+=1;self.start_wave()
    while self.pending and self.pending[0][0]<=self.tick:
        _,route,kind=self.pending.pop(0);self.spawn(kind,route)
    # Status durations and Autocontrole are resolved before basic moves.
    for h in self.active():
        h["negative"]={k:t for k,t in h["negative"].items() if t>self.tick}
        if h["passive"]=="selfcontrol":
            for name in list(h["negative"]):
                if name in MENTAL and self.rng.random()<.01*h["level"]:
                    del h["negative"][name];self.emit("status",x=h["x"],y=h["y"],label="Autocontrole",target=h["id"])
    self.sync_protection()
    for e in self.enemies:
        if e["hp"]>0 and e["bleed_until"]>=self.tick and e["bleed_owner"]:
            owner=self.heroes[e["bleed_owner"]];before=e["hp"];e["hp"]=max(0,before-e["bleed"])
            self.emit("hit",attacker=None,target=e["id"],x=e["x"],y=e["y"],damage=before-e["hp"],effect="impact",critical=False,type=PHYSICAL,effectiveness=1)
            if e["hp"]<=0:self.kill(owner,e)
    # Only basic moves are automatic.
    for h in self.active():
        m=rank_skill(SKILLS[h["basic_id"]],h["basic_level"])
        targets=[e for e in self.enemies if e["hp"]>0 and dist(h,e)<=m["range"]]
        if targets and self.tick>=h["basic_at"] and not self.disabled(h):
            e=max(targets,key=lambda e:e["p"]/ROUTE_CACHE[e["route"]][1]);self.hit(h,e,m);h["basic_at"]=self.tick+cooldown(m["cd"],effective_stat(h,"speed"))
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
        def view(mid,level,ready_at,available=False):
            skill=SKILLS[mid];s=rank_skill(skill,level);speed=effective_stat(h,"speed")
            return {**s,"id":mid,"level":level,"base_cd":s["cd"],"cd":cooldown(s["cd"],speed),"remaining":max(0,ready_at-self.tick),"available":available}
        item={k:v for k,v in h.items() if k!="moves"}
        item["moves"]=[view(m["id"],m["level"],m["ready_at"],self.is_ready(h,m)) for m in h["moves"]]
        item["basic"]={**view(h["basic_id"],h["basic_level"],h["basic_at"]),"automatic":True}
        item["passive_name"],item["passive_desc"]=PASSIVES[h["passive"]];item["passive_remaining"]=0;item["immune_remaining"]=0
        item["passive_status"]=self.passive_note(h);item["disabled"]=self.disabled(h)
        item["base_stats"]={k:HEROES[h["id"]][k] for k in ("hp","impact","armor","power","ward","speed")}
        item["effective_stats"]={k:effective_stat(h,k) for k in ("impact","armor","power","ward","speed")}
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
