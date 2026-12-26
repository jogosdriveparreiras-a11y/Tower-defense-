#!/usr/bin/env python3
"""Round-trip the private Gakko balance sheet into a deterministic Godot release.
No live dependency at game time. Never execute sheet text as code.
"""
import argparse, copy, json, math, os, re, sys, urllib.parse, urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "godot/core/data.gd"
ENGINE = ROOT / "godot/core/engine.gd"
CONF = ROOT / "balance/sheet-source.json"
SNAP = ROOT / "balance/sheet-snapshot.json"
CONST = re.compile(r"^const (\w+) = (.+)$", re.M)
HERO = ["name","type","hp","impact","armor","power","ward","speed","dodge","block","basic_id","range","interval","passive","posture","posture_desc","skills","role","color"]
ENEMY = ["name","type","level","hp","impact","armor","power","ward","speed","dodge","block","move_speed","cost","ranged","basic_id","passive","sprite"]
SKILL = ["name","type","category","kind","power","cost","cd","range","radius","windup","duration","target","effect","icon","desc"]
LABEL = {
 "name":"Nome","type":"Tipo","hp":"PV","impact":"Impacto","armor":"Armadura","power":"Poder","ward":"Escudo","speed":"Velocidade",
 "dodge":"Esquiva (%)","block":"Bloqueio (%)","basic_id":"Ataque básico (ID)","range":"Alcance","interval":"Intervalo (s)",
 "passive":"Aprimoramento (ID)","posture":"Postura","posture_desc":"Descrição da postura","skills":"Manobras (IDs JSON)",
 "role":"Função","color":"Cor","level":"Nível","move_speed":"Velocidade de avanço","cost":"Custo","ranged":"Ataque à distância",
 "sprite":"Sprite (índice)","category":"Categoria","kind":"Efeito principal (ID)","cd":"Recarga (s)","radius":"Raio","windup":"Preparo (s)",
 "duration":"Duração (s)","target":"Alvo","effect":"Animação (ID)","icon":"Ícone","desc":"Descrição",
 "barrier":"Barreira (PV)","bleed":"Sangramento (PV/pulso)","bleed_chance":"Chance de sangramento (%)","bleed_duration":"Sangramento (s)",
 "burn_chance":"Chance de queimadura (%)","burn_duration":"Queimadura (s)","crit_bonus":"Bônus crítico (p.p.)",
 "drain":"Drenagem (%)","knock":"Deslocamento","magic_rate":"Magia/s","pierce":"Perfuração (%)","poison_chance":"Chance de veneno (%)",
 "recoil":"Recuo (% PV)","resource":"Recurso individual","resource_cost":"Custo individual","rewind_window":"Janela de retorno (s)",
 "shield_time":"Barreira (s)","shin_rate":"Shin/s","status_chance":"Chance de estado (%)","status_duration":"Estado (s)",
 "status_name":"Estado aplicado","tap_magic":"Magia por toque","trap_time":"Armadilha (s)","weaken":"Enfraquecimento (%)",
 "ignore_block":"Ignora bloqueio","ignore_dodge":"Ignora esquiva","cleanse":"Purifica estados","cleanse_dot":"Purifica dano contínuo",
 "strain":"Causa estresse","sword":"Usa espada","relocate":"Relocaliza aliado","ground_only":"Só terrestres","channel":"Canalização"
}
# Stable, scoped numeric selectors for parameters still inline in the engine.
# Values are read from the current engine, never guessed. If a rule's code changes,
# fail closed and update the mapping/sheet together. One value can drive multiple sites.
NUM=r"([0-9]+(?:\.[0-9]+)?)"
def p(before,after=""): return re.escape(before)+NUM+re.escape(after)
RULES = {
 "BLOCK_DIVISOR":("Defesas","Divisor do dano após bloqueio","x",3,[p("var actual=dmg/")]),
 "DEFENSE_CHAIN_MULT":("Defesas","Multiplicador da chance por defesa consecutiva","x",0.5,[p("chance*=pow(",",unit.get")]),
 "TELEPORT_DODGE_PER_LEVEL":("Aprimoramentos","Cory: bônus de esquiva por nível","p.p./nível",2,[p("chance+=","*unit.level"),p("roll<dodge*","*unit.level")]),
 "HEADSHOT_CHANCE":("Aprimoramentos","Krystal: chance crítica por nível","fração/nível",0.01,[p("critical_chance += ","*a.level")]),
 "HEADSHOT_DAMAGE":("Aprimoramentos","Krystal: bônus de dano crítico por nível","fração/nível",0.02,[p("crit_boost += ","*a.level")]),
 "SELFCONTROL_CHANCE":("Aprimoramentos","Liz: chance por segundo e por nível","fração/nível",0.01,[p("key in D.MENTAL and rng.random()<","*h.level")]),
 "PROTECTION_PER_LEVEL":("Aprimoramentos","Vikki: bônus por aliado afetado e nível","fração/nível",0.01,[p("var multiplier = 1.0+","*v.level*count")]),
 "PREMONITION_PER_LEVEL":("Aprimoramentos","Yuina: chance de evitar golpe letal por nível","fração/nível",0.02,[p("y.hp>0 and rng.random()<","*y.level")]),
 "CUBE_DAMAGE_PER_LEVEL":("Aprimoramentos","Tenma: bônus de dano por nível","fração/nível",0.02,[p("modifier *= 1+","*a.level")]),
 "HEROIC_DAMAGE_PER_LEVEL":("Aprimoramentos","James: dano contra nível superior por nível","fração/nível",0.01,[p("modifier *= 1+","*a.level")]),
 "CONFUSION_DAMAGE_MULT":("Estados","Confusão: multiplicador do dano causado","x",0.65,[p("modifier*=")]),
 "PANIC_DAMAGE_MULT":("Estados","Pânico: multiplicador do dano recebido","x",1.25,[p("modifier*=")]),
 "SLOW_SPEED_MULT":("Estados","Lentidão: multiplicador da velocidade de avanço","x",0.45,[p("STEP*("," if e.slow>")]),
 "RUSH_SPEED_MULT":("Estados","Avanço: multiplicador da velocidade","x",1.4,[p("*("," if e.rush_until>")]),
 "SHIELD_CAP_FRACTION":("Defesas","Limite de barreira relativo ao PV máximo","fração",0.6,[p("ceili(h.hp_max* ",")-h.shield").replace(r"\*\ ","\\*")]),
 "BOSS_CONTROL_MAX":("Estados","Chefe: duração máxima de controle","s",3,[p("minf(",",duration) if e.kind==\"boss\"")]),
 "CONTROL_IMMUNITY_BOSS":("Estados","Chefe: imunidade após controle","s",5,[p("e.control_at=end+("," if e.kind==\"boss\"")]),
 "CONTROL_IMMUNITY_HEAVY":("Estados","Pesados: imunidade após controle","s",3,[p("if e.kind==\"boss\" else ("," if e.kind in [\"construct\",\"elite\"]")]),
 "CONTROL_IMMUNITY_NORMAL":("Estados","Comuns: imunidade após controle","s",1.5,[p("else ","))\n\t\tif kind!=\"stun\"")]),
 "HEAVY_KNOCK_MULT":("Estados","Pesados: multiplicador de deslocamento","x",0.5,[p("s.knock*("," if e.kind in")]),
 "CRITICAL_BASE_DIVISOR":("Dano","Chance crítica base: 1/divisor","x",24,[p("var critical_chance = 1.0/","+m.get")]),
 "CRITICAL_DAMAGE_MULT":("Dano","Multiplicador de dano crítico","x",1.5,[p("*(","*critical_boost if critical")]),
 "AFFINITY_MULT":("Dano","Afinidade do tipo da manobra com o atacante","x",1.25,[p("var stab = "," if m.type")]),
 "TYPE_ADVANTAGE":("Dano","Vantagem de tipo","x",1.5,[p("return "," if D.BEATS[move_type]")]),
 "TYPE_DISADVANTAGE":("Dano","Desvantagem de tipo","x",0.5,[p("== target_type else ("," if D.BEATS[target_type]")]),
 "AREA_DAMAGE_MULT":("Dano","Multiplicador de dano em área com múltiplos alvos","x",0.75,[p("base*("," if spread")]),
 "DAMAGE_ROLL_MIN":("Dano","Dano aleatório mínimo","%",85,[p("rng.randint(",",100)")]),
 "MIN_COOLDOWN":("Dano","Recarga mínima","s",1,[p("return max(",",base*100.0")]),
 "INITIATIVE_START":("Economia","Iniciativa inicial","pontos",20,[p("initiative = ","\n\tinitiative_trace")]),
 "XP_START":("Progressão","XP para primeiro nível","XP",32,[p("return ","+18*(h.level")]),
 "XP_STEP":("Progressão","XP adicional por nível","XP",18,[p("return 32+","*(h.level-D.START_LEVEL)")]),
 "WAVE_FIRST_SPAWN":("Ondas","Tempo até primeiro inimigo da onda","s",2,[p("pending.append([elapsed+","+i*")]),
 "WAVE_SPAWN_INTERVAL":("Ondas","Intervalo entre inimigos","s",4,[p("elapsed+2+i*",",rng.choice")]),
 "WAVE_REST":("Ondas","Intervalo entre ondas","s",8,[p("next_wave_at=elapsed+","\n")]),
 "STRAIN_MULT":("Recursos","Multiplicador do dano a cada nível de estresse","x",2,[p("D.STRAIN_PERCENT*pow(",",maxi")]),
 "RITUAL_TAP_INTERVAL":("Recursos","Intervalo mínimo entre toques no Ritual","s",0.4,[p("h.channel.tap_at=elapsed+","\n\tvar actual=restore_magic")]),
 "ENEMY_HEAVY_POWER":("Zangões","Multiplicador da potência do disparo carregado e investida","x",1.5,[p("sk.power=roundi(sk.power*",")\n\t\t\tif i.mode==\"interrupt\"")]),
 "ENEMY_INTERRUPT_POWER":("Zangões","Multiplicador da potência de interrupção","x",0.7,[p("sk.power=roundi(sk.power*",")\n\t\t\tif i.mode in")]),
 "ENEMY_PARALYSIS_DURATION":("Estados","Paralisia pela interrupção/investida inimiga","s",1.8,[p("sk.status_duration=","\n\t\t\t\tif i.mode")]),
 "ENEMY_FEAR_DURATION":("Estados","Medo causado pela elite","s",3,[p("sk.status_duration=","\n\t\t\tif i.mode==\"heavy\"")]),
 "ENEMY_PANIC_CHANCE":("Estados","Chance de pânico no disparo carregado do chefe","%",45,[p("sk.status_chance=","\n\t\t\t\tsk.status_name=\"Pânico\"")]),
 "ENEMY_PANIC_DURATION":("Estados","Duração de pânico no disparo carregado","s",2,[p("sk.status_duration=","\n\t\t\tvar result=")]),
}
# Disambiguate similar engine expressions by their preceding condition, not numeric value.
RULES["CUBE_DAMAGE_PER_LEVEL"]=(*RULES["CUBE_DAMAGE_PER_LEVEL"][:4],[p('if passive == "cube":\n\t\tmodifier *= 1+',"*a.level")])
RULES["HEROIC_DAMAGE_PER_LEVEL"]=(*RULES["HEROIC_DAMAGE_PER_LEVEL"][:4],[p('if passive == "heroic" and d.level > a.level:\n\t\tmodifier *= 1+',"*a.level")])
RULES["CONFUSION_DAMAGE_MULT"]=(*RULES["CONFUSION_DAMAGE_MULT"][:4],[p('has_status(a,"Confusão"):\n\t\tmodifier*=',"\n")])
RULES["PANIC_DAMAGE_MULT"]=(*RULES["PANIC_DAMAGE_MULT"][:4],[p('has_status(d,"Pânico"):\n\t\tmodifier*=',"\n")])
RULES["SHIELD_CAP_FRACTION"]=(*RULES["SHIELD_CAP_FRACTION"][:4],[p("ceili(h.hp_max*",")-h.shield")])
# Avoid coupling editable parameters to neighboring literal values.
RULES["XP_START"]=(*RULES["XP_START"][:4],[r"return "+NUM+r"\+[0-9.]+\*\(h.level-D.START_LEVEL\)"])
RULES["XP_STEP"]=(*RULES["XP_STEP"][:4],[r"return [0-9.]+\+"+NUM+r"\*\(h.level-D.START_LEVEL\)"])
RULES["WAVE_SPAWN_INTERVAL"]=(*RULES["WAVE_SPAWN_INTERVAL"][:4],[r"pending.append\(\[elapsed\+[0-9.]+\+i\*"+NUM+r",rng.choice"])
CONST_LABELS = {
 "INITIATIVE_MAX":("Economia","Iniciativa máxima","pontos"),"INITIATIVE_REGEN":("Economia","Iniciativa por segundo","pontos/s"),
 "DEPLOY_COST":("Economia","Custo de implantar","pontos"),"WITHDRAW_COST":("Economia","Custo de retirar","pontos"),
 "MAX_ACTIVE":("Limites","Heróis simultâneos","heróis"),"MAX_BLOCK":("Limites","Inimigos retidos por herói","inimigos"),
 "MAX_WAVES":("Limites","Número de ondas","ondas"),"START_LEVEL":("Progressão","Nível inicial","nível"),"MAX_LEVEL":("Progressão","Nível máximo","nível"),
 "DEFENSE_WINDOW":("Defesas","Janela até restaurar as chances","s"),"BURN_PCT":("Estados","Queimadura: dano por segundo","% PV máximos"),
 "BURN_IMPACT_MULT":("Estados","Queimadura: multiplicador de Impacto","x"),"POISON_START":("Estados","Veneno: dano no primeiro segundo","% PV máximos"),
 "POISON_STEP":("Estados","Veneno: incremento a cada segundo","p.p."),"POISON_UNTIL_CLEANSED":("Estados","Veneno: sentinela de duração persistente","s"),
 "SHIN_MAX":("Recursos","Shin máximo","pontos"),"SHIN_REGEN":("Recursos","Shin recuperado por segundo","pontos/s"),
 "MAGIC_MAX":("Recursos","Magia máxima","pontos"),"AMMO_MAX":("Recursos","Munição máxima de Krystal","balas"),
 "STRAIN_WINDOW":("Recursos","Descanso inicial de estresse","s"),"STRAIN_PERCENT":("Recursos","Dano da primeira repetição","% PV máximos"),
 "STRAIN_STEP":("Recursos","Aumento do descanso por repetição","s"),"BREATH_TAP_SECONDS":("Recursos","Avanço do Fôlego por toque","s"),
 "CHANNEL_TAP_INTERVAL":("Recursos","Intervalo mínimo dos toques de Fôlego","s"),
 "INITIAL_MANUAL_MOVES":("Progressão","Manobras manuais inicialmente desbloqueadas","manobras"),
 "SCOUT_GROUP_SIZE":("Ondas","Batedores por grupo","inimigos"),
 "SCOUT_GROUP_GAP":("Ondas","Intervalo entre batedores do grupo","s"),
 "TOTAL_THREAT":("Ondas","Soma dos custos dos inimigos (derivada)","pontos")
}
GROUPS = {"HEROES","ENEMY","SKILLS","POSTURE_BONUS","PASSIVES","STATUS_DESC","WAVES","SLOTS","ROUTES"}
def data_read(src):
    return {m[1]:json.loads(m[2]) for m in CONST.finditer(src)}
def read_rules(src):
    result={}
    for key,(_,_,_,_,patterns) in RULES.items():
        vals=[]
        for pat in patterns:
            found=list(re.finditer(pat,src))
            if not found: raise ValueError(f"Regra {key}: expressão não localizada")
            vals.extend(float(m.group(1)) for m in found)
        if len(set(vals))!=1: raise ValueError(f"Regra {key}: valores inconsistentes {vals}")
        result[key]=vals[0]
    return result

def cell(v):
    if isinstance(v,(list,dict)) or v is None: return json.dumps(v,ensure_ascii=False,separators=(",",":"))
    return v

def export_tables(d,r):
    tabs={}
    tabs["Heróis"]=[["ID"]+[LABEL[k] for k in HERO]+["Total dos 6 atributos"]]+[[key]+[cell(v[k]) for k in HERO]+[sum(v[k] for k in ["hp","impact","armor","power","ward","speed"])] for key,v in d["HEROES"].items()]
    tabs["Zangões"]=[["ID"]+[LABEL[k] for k in ENEMY]]+[[key]+[cell(v[k]) for k in ENEMY] for key,v in d["ENEMY"].items()]
    tabs["Manobras"]=[["ID","Estrelas"]+[("Potência" if k=="power" else "Iniciativa" if k=="cost" else LABEL[k]) for k in SKILL]]
    tabs["Efeitos"]=[["ID","Estrelas","Campo (ID)","Parâmetro","Valor"]]
    for key,v in d["SKILLS"].items():
        for rank,m in enumerate(v["ranks"],1):
            tabs["Manobras"].append([key,rank]+[cell(m[k]) for k in SKILL])
            for k,x in m.items():
                if k not in SKILL: tabs["Efeitos"].append([key,rank,k,LABEL.get(k,k),cell(x)])
    tabs["Posturas"]=[["Herói (ID)","Gatilho (ID)","Iniciativa por ativação"]]+[[h,k,v] for h,obj in d["POSTURE_BONUS"].items() for k,v in obj.items()]
    tabs["Aprimoramentos"]=[["ID","Nome","Descrição"]]+[[k,*v] for k,v in d["PASSIVES"].items()]
    tabs["Estados"]=[["Estado (ID)","Descrição"]]+[[k,v] for k,v in d["STATUS_DESC"].items()]
    tabs["Regras"]=[["Grupo","Chave (ID)","Parâmetro","Valor","Unidade"]]
    for k,v in d.items():
        if k in GROUPS: continue
        g,n,u=CONST_LABELS.get(k,("Configuração",k,"JSON" if isinstance(v,(dict,list)) else "texto"))
        tabs["Regras"].append([g,k,n,cell(v),u])
    for k,(g,n,u,_,_) in RULES.items(): tabs["Regras"].append([g,k,n,r[k],u])
    tabs["Ondas"]=[["Onda","Ordem","Zangão (ID)"]]+[[i,j,k] for i,w in enumerate(d["WAVES"],1) for j,k in enumerate(w,1)]
    tabs["Mapa"]=[["Grupo","Ordem","X","Y"]]+[["Slots",i,*pt] for i,pt in enumerate(d["SLOTS"],1)]+[[k,i,*pt] for k,route in d["ROUTES"].items() for i,pt in enumerate(route,1)]
    return tabs

def parse_value(val,old,key):
    if isinstance(old,bool):
        if type(val) is bool:return val
        if isinstance(val,str) and val.lower() in ("true","false","verdadeiro","falso"):return val.lower() in ("true","verdadeiro")
        raise ValueError(f"{key}: booleano esperado")
    if isinstance(old,(int,float)):
        if type(val) not in (int,float) or not math.isfinite(val):raise ValueError(f"{key}: número esperado (não texto)")
        if isinstance(old,int) and not isinstance(old,bool) and old==int(old) and float(val).is_integer():return int(val)
        return float(val)
    if isinstance(old,(dict,list)) or old is None:
        if not isinstance(val,str):raise ValueError(f"{key}: texto JSON esperado")
        x=json.loads(val)
        if old is not None and type(x)!=type(old):raise ValueError(f"{key}: tipo JSON incorreto")
        if old is None and x is not None:raise ValueError(f"{key}: valor nulo reservado")
        return x
    if not isinstance(val,str):raise ValueError(f"{key}: texto esperado")
    return val

def index(rows,header,cols):
    if not rows or rows[0][:len(header)]!=header:raise ValueError(f"Cabeçalho alterado: {header}")
    ans={}
    for row in rows[1:]:
        if not any(v not in ("",None) for v in row):continue
        if len(row)<len(header):row=row+[None]*(len(header)-len(row))
        key=tuple(row[i] for i in cols)
        if key in ans:raise ValueError(f"ID duplicado: {key}")
        ans[key]=row
    return ans

def read_tables(tabs,d,r):
    expected=export_tables(d,r); new=copy.deepcopy(d); rr=dict(r)
    specs={"Heróis":[0],"Zangões":[0],"Manobras":[0,1],"Efeitos":[0,1,2],"Posturas":[0,1],"Aprimoramentos":[0],"Estados":[0],"Regras":[1],"Ondas":[0,1],"Mapa":[0,1]}
    by={}
    for name,cols in specs.items():
        old=index(expected[name],expected[name][0],cols); actual=index(tabs[name],expected[name][0],cols)
        if set(old)!=set(actual):raise ValueError(f"{name}: IDs ausentes {list(set(old)-set(actual))[:8]} / novos {list(set(actual)-set(old))[:8]}")
        by[name]=actual
    for tab,const,fields in [("Heróis","HEROES",HERO),("Zangões","ENEMY",ENEMY)]:
        for (key,),row in by[tab].items():
            for i,k in enumerate(fields,1):new[const][key][k]=parse_value(row[i],d[const][key][k],f"{tab}/{key}/{k}")
    for (key,rank),row in by["Manobras"].items():
        for i,k in enumerate(SKILL,2):new["SKILLS"][key]["ranks"][int(rank)-1][k]=parse_value(row[i],d["SKILLS"][key]["ranks"][int(rank)-1][k],f"{key}/{rank}/{k}")
    for (key,rank,k),row in by["Efeitos"].items():
        new["SKILLS"][key]["ranks"][int(rank)-1][k]=parse_value(row[4],d["SKILLS"][key]["ranks"][int(rank)-1][k],f"{key}/{rank}/{k}")
    for key,v in new["SKILLS"].items():
        for k,x in v["ranks"][0].items():v[k]=x
    for (h,k),row in by["Posturas"].items():new["POSTURE_BONUS"][h][k]=parse_value(row[2],d["POSTURE_BONUS"][h][k],f"{h}/{k}")
    for (key,),row in by["Aprimoramentos"].items():new["PASSIVES"][key]=[parse_value(row[i],d["PASSIVES"][key][i-1],key) for i in (1,2)]
    for (key,),row in by["Estados"].items():new["STATUS_DESC"][key]=parse_value(row[1],d["STATUS_DESC"][key],key)
    for (key,),row in by["Regras"].items():
        if key in r:rr[key]=parse_value(row[3],r[key],key)
        else:new[key]=parse_value(row[3],d[key],key)
    for (wave,order),row in by["Ondas"].items():new["WAVES"][int(wave)-1][int(order)-1]=parse_value(row[2],d["WAVES"][int(wave)-1][int(order)-1],"onda")
    for (group,i),row in by["Mapa"].items():
        a=new["SLOTS"] if group=="Slots" else new["ROUTES"][group]
        a[int(i)-1]=[parse_value(row[n],a[int(i)-1][n-2],group) for n in (2,3)]
    validate(new,rr)
    return new,rr

def validate(d,r):
    def num(v,lo,hi,key):
        if type(v) not in (int,float) or not math.isfinite(v) or not lo<=v<=hi:raise ValueError(f"{key}: fora do intervalo [{lo}, {hi}]")
    for group in ("HEROES","ENEMY"):
        for k,x in d[group].items():
            for f in ("hp","impact","armor","power","ward","speed"):num(x[f],1,100000,f"{k}/{f}")
            for f in ("dodge","block"):num(x[f],0,100,f"{k}/{f}")
            if x["type"] not in d["BEATS"]:raise ValueError(f"{k}: tipo inválido")
            if x["basic_id"] not in d["SKILLS"]:raise ValueError(f"{k}: ataque básico desconhecido")
            if x.get("passive") is not None and x["passive"] not in d["PASSIVES"]:raise ValueError(f"{k}: aprimoramento desconhecido")
            if group=="HEROES" and any(m not in d["SKILLS"] for m in x["skills"]):raise ValueError(f"{k}: manobra desconhecida")
    for k,v in d["SKILLS"].items():
        for i,x in enumerate(v["ranks"],1):
            for f in ("power","cd","range","radius","windup","duration","cost","resource_cost","barrier","bleed","burn_duration","bleed_duration","status_duration","shield_time","knock","trap_time","magic_rate","shin_rate","tap_magic"):
                if f in x:num(x[f],0,100000,f"{k}/{i}/{f}")
            for f in ("burn_chance","poison_chance","status_chance","bleed_chance","pierce","weaken","drain","recoil","crit_bonus"):
                if f in x:num(x[f],0,100,f"{k}/{i}/{f}")
            if x["type"] not in d["BEATS"] or x["category"] not in (d["IMPACT"],d["POWER"]):raise ValueError(f"{k}/{i}: tipo/categoria inválidos")
            if x["target"] not in ("self","ally","enemy","area"):raise ValueError(f"{k}/{i}: alvo inválido")
    for wave in d["WAVES"]:
        if any(k not in d["ENEMY"] for k in wave):raise ValueError("Onda contém Zangão desconhecido")
    if len(d["WAVES"])!=d["MAX_WAVES"]:raise ValueError("MAX_WAVES deve corresponder às ondas")
    if d["MAX_ACTIVE"]>len(d["SLOTS"]):raise ValueError("MAX_ACTIVE supera slots")
    for k in ("INITIATIVE_MAX","DEFENSE_WINDOW","POISON_UNTIL_CLEANSED","START_LEVEL","MAX_LEVEL","MAX_ACTIVE","MAX_BLOCK","AMMO_MAX","SHIN_MAX","MAGIC_MAX"):num(d[k],0.001,1e10,k)
    for k in ("BURN_PCT","POISON_START","POISON_STEP"):num(d[k],0,100,k)
    num(d["BURN_IMPACT_MULT"],0,1,"BURN_IMPACT_MULT")
    for k,x in r.items():num(x,0,100000,k)
    for k in ("BLOCK_DIVISOR","CRITICAL_BASE_DIVISOR","MIN_COOLDOWN","WAVE_SPAWN_INTERVAL"):num(r[k],0.001,100000,k)
    num(r["DEFENSE_CHAIN_MULT"],0,1,"DEFENSE_CHAIN_MULT")
    num(r["DAMAGE_ROLL_MIN"],0,100,"DAMAGE_ROLL_MIN")
    if int(r["DAMAGE_ROLL_MIN"])!=r["DAMAGE_ROLL_MIN"]:raise ValueError("DAMAGE_ROLL_MIN deve ser inteiro")
    num(r["INITIATIVE_START"],0,d["INITIATIVE_MAX"],"INITIATIVE_START")
    num(r["SHIELD_CAP_FRACTION"],0,1,"SHIELD_CAP_FRACTION")
    for k in ("HEADSHOT_CHANCE","SELFCONTROL_CHANCE","PREMONITION_PER_LEVEL"):num(r[k],0,1,k)
    for k in ("MAX_ACTIVE","MAX_BLOCK","MAX_WAVES","START_LEVEL","MAX_LEVEL","AMMO_MAX"):
        if not isinstance(d[k],int):raise ValueError(f"{k}: inteiro esperado")
    if d["START_LEVEL"]>d["MAX_LEVEL"]:raise ValueError("Nível inicial supera nível máximo")
    for k,obj in d["POSTURE_BONUS"].items():
        for evt,v in obj.items():num(v,0,100000,f"{k}/{evt}")
    # Validar pontuação de ameaça e saúde das métricas DRAGO.
    num(d["INITIAL_MANUAL_MOVES"],0,5,"INITIAL_MANUAL_MOVES")
    num(d["SCOUT_GROUP_SIZE"],1,20,"SCOUT_GROUP_SIZE")
    num(d["SCOUT_GROUP_GAP"],0.1,100,"SCOUT_GROUP_GAP")
    for k in ("INITIAL_MANUAL_MOVES","SCOUT_GROUP_SIZE"):
        if not isinstance(d[k],int):raise ValueError(f"{k}: inteiro esperado")
    total=sum(d["ENEMY"][k]["cost"]*(d["SCOUT_GROUP_SIZE"] if k=="scout" else 1) for wave in d["WAVES"] for k in wave)
    if d["TOTAL_THREAT"]!=total:raise ValueError(f"TOTAL_THREAT deve ser {total} (soma dos custos nas ondas)")

def patch_data(src,old,new):
    return CONST.sub(lambda m:m.group(0) if old[m[1]]==new[m[1]] else "const "+m[1]+" = "+json.dumps(new[m[1]],ensure_ascii=False,separators=(",",":")),src)

def patch_engine(src,old,new):
    # Gather spans before replacing so one numeric edit cannot shift another selector.
    edits={}
    for k,(_,_,_,_,patterns) in RULES.items():
        if new[k]==old[k]:continue
        for pat in patterns:
            for m in re.finditer(pat,src):
                a,b=m.span(1)
                if (a,b) in edits:raise ValueError(f"Regra sobreposta {k}")
                orig=m.group(1);value=new[k]
                raw=str(float(value)) if "." in orig else (str(int(value)) if int(value)==value else str(value))
                edits[a,b]=raw
    for (a,b),v in sorted(edits.items(),reverse=True):src=src[:a]+v+src[b:]
    return src

def save_json(path,obj):
    path.parent.mkdir(parents=True,exist_ok=True);path.write_text(json.dumps(obj,ensure_ascii=False,indent=2)+"\n")

def parse_input(obj):
    if "valueRanges" in obj:
        return {v["range"].split("!")[0].strip("'").replace("''","'"):v.get("values",[]) for v in obj["valueRanges"]}
    return obj.get("tabs",obj)

def letters(n):
    a=""
    while n:
        n,b=divmod(n-1,26);a=chr(65+b)+a
    return a

def pull(tabs):
    cfg=json.loads(CONF.read_text())
    token=os.getenv("GAKKO_SHEETS_TOKEN")
    if not token:raise ValueError("Defina GAKKO_SHEETS_TOKEN (OAuth somente leitura) ou forneça --input com leitura do conector privado.")
    ranges=[f"'{name}'!A1:{letters(len(rows[0]))}{len(rows)+10}" for name,rows in tabs.items()]
    url="https://sheets.googleapis.com/v4/spreadsheets/"+urllib.parse.quote(cfg["spreadsheet_id"],safe="")+"/values:batchGet?"+urllib.parse.urlencode([("ranges",x) for x in ranges]+[("valueRenderOption","UNFORMATTED_VALUE")])
    request=urllib.request.Request(url,headers={"Authorization":"Bearer "+token})
    with urllib.request.urlopen(request,timeout=30) as resp:return json.load(resp)

def main():
    ap=argparse.ArgumentParser();ap.add_argument("action",choices=["export","check","sync"]);ap.add_argument("--input",type=Path);ap.add_argument("--out",type=Path);ap.add_argument("--apply",action="store_true");ap.add_argument("--online",action="store_true");args=ap.parse_args()
    src=DATA.read_text();eng=ENGINE.read_text();d=data_read(src);r=read_rules(eng);tabs=export_tables(d,r)
    if args.action=="export":
        if not args.out:raise ValueError("--out obrigatório")
        save_json(args.out,{"tabs":tabs});print({k:len(v)-1 for k,v in tabs.items()});return
    if args.online:obj=pull(tabs)
    elif args.input:obj=json.loads(args.input.read_text())
    elif args.action=="check":obj=json.loads(SNAP.read_text())
    else:raise ValueError("Use --online ou --input; não foi consultada a planilha.")
    new,rr=read_tables(parse_input(obj),d,r)
    ds=patch_data(src,d,new);es=patch_engine(eng,r,rr)
    if data_read(ds)!=new or read_rules(es)!=rr:raise ValueError("Importação não reproduz fielmente os valores")
    changes=[k for k in d if d[k]!=new[k]]+[k for k in r if r[k]!=rr[k]]
    if args.action=="check":
        if changes:raise ValueError("Valores diferentes da planilha: "+", ".join(changes))
        print("Balanceamento: valores conferem com "+("planilha online" if args.online else "snapshot."));return
    print("Mudanças em: "+(", ".join(changes) if changes else "nenhuma"))
    if args.apply:
        if ds!=src:DATA.write_text(ds)
        if es!=eng:ENGINE.write_text(es)
        save_json(SNAP,{"tabs":export_tables(new,rr)})
        print("Snapshot atualizado. Se o motor mudou, gerar nova versão DRAGO e executar testes/simulações antes de publicar.")
    else:print("Prévia, sem escrever arquivos. Use --apply para importar.")
if __name__=="__main__":
    try:main()
    except (ValueError,KeyError,OSError,TypeError) as e:sys.exit("Balanceamento: "+str(e))
