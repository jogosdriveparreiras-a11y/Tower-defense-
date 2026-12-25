import { RELEASES } from "./drago-version.js";
const FROST_HEROES=new Set(["bastiao","liria","kael","ignis","nyx","thorin"]);
const OUTCOMES=new Set(["success","failure","abandonment","incomplete"]);
const ID=/^[a-f0-9-]{36}$/;
const finite=(n,min,max)=>typeof n==="number"&&Number.isFinite(n)&&n>=min&&n<=max;
const integer=(n,min,max)=>Number.isSafeInteger(n)&&n>=min&&n<=max;
const string=(s,max)=>typeof s==="string"&&s.length<=max;
// Only whitelisted gameplay fields are stored; reject arbitrary nested content.
export function sanitizeRecord(x,releases=RELEASES){
  if(!x||!ID.test(x.id)||!integer(x.revision,1,1000000)||!OUTCOMES.has(x.outcome)||!integer(x.tick,0,1000000)||!integer(x.seed,-Number.MAX_SAFE_INTEGER,Number.MAX_SAFE_INTEGER))throw Error("registro inválido");
  const source=x.source??"human";
  if(!["human","qa","synthetic"].includes(source))throw Error("fonte inválida");
  const release=releases.find(r=>r.version===x.version&&r.protocol===x.protocol);
  if(!release)throw Error("versão não reconhecida");
  if(!Array.isArray(x.trace)||!x.trace.length||x.trace.length>6000)throw Error("trajetória inválida");
  const gakko=release.protocol==="drago-gakko-2";
  const defense=release.suite==="gakko-defense-v7";
  const stress=release.suite==="gakko-stress-v6"||defense;
  const resources=release.suite==="gakko-resources-v5"||stress;
  const initiative=release.suite==="gakko-initiative-v4"||resources;
  const HEROES=gakko?new Set(["krystal","liz","vikki","yuina","tenma","cory","matt","james"]):FROST_HEROES;
  const slotCount=gakko?8:6;
  const trace=x.trace.map((p,i)=>{
    if(!Array.isArray(p)||p.length!==5||p[0]!==i||!integer(p[1],0,20)||!finite(p[2],0,1)||!finite(p[3],0,1)||!finite(p[4],-1,1)||Math.abs(p[4]-((p[1]/20)*p[2]-p[3]))>0.000003)throw Error("amostra inválida");
    return p;
  });
  if((!x.truncated&&trace.length!==x.tick+1)||(x.truncated&&(trace.length!==6000||x.tick<6000)))throw Error("duração incoerente");
  if(x.outcome==="failure"&&trace.at(-1)[1]!==0&&!x.truncated&&!(initiative&&x.defeatReason==="roster"&&x.tactics?.deaths===8))throw Error("derrota incoerente");
  if(x.outcome==="success"&&trace.at(-1)[1]===0&&!x.truncated)throw Error("vitória incoerente");
  if(!Array.isArray(x.waves)||!x.waves.length||x.waves.length>5)throw Error("ondas inválidas");
  const waves=x.waves.map((w,i)=>{
    if(w.wave!==i+1||!integer(w.tick,0,x.tick)||!Array.isArray(w.formation)||w.formation.length!==slotCount)throw Error("formação inválida");
    const formation=w.formation.map((s,j)=>{
      if(s.slot!=="S"+(j+1)||!(s.hero===null||HEROES.has(s.hero)))throw Error("slot inválido");
      return {slot:s.slot,hero:s.hero};
    });
    let policies={};
    for(const [h,ms] of Object.entries(w.policies||{})){
      if(!HEROES.has(h)||!Array.isArray(ms)||ms.length>(resources?5:4))throw Error("política inválida");
      policies[h]=ms.map(m=>{if(!Array.isArray(m)||m.length!==3||!string(m[0],40)||!integer(m[1],1,5)||!string(m[2],40))throw Error("manobra inválida");return m});
    }
    return {wave:w.wave,tick:w.tick,formation,policies};
  });
  const cards=c=>{
    if(!Array.isArray(c)||c.length!==3||!["nova","melhoria"].includes(c[0])||!HEROES.has(c[1])||!string(c[2],40))throw Error("carta inválida");return c
  };
  if(!Array.isArray(x.offers)||x.offers.length>200||!Array.isArray(x.choices)||x.choices.length>200||!Array.isArray(x.actions)||x.actions.length>2000)throw Error("eventos inválidos");
  const offers=x.offers.map(o=>{if(!integer(o.tick,0,x.tick)||!Array.isArray(o.cards)||o.cards.length<1||o.cards.length>3)throw Error("oferta inválida");return {tick:o.tick,cards:o.cards.map(cards)}});
  const choices=x.choices.map(o=>{if(!integer(o.tick,0,x.tick)||!integer(o.index,0,2))throw Error("escolha inválida");return {tick:o.tick,index:o.index,card:cards(o.card)}});
  const actions=x.actions.map(a=>{if(!Array.isArray(a)||a.length!==4||!integer(a[0],0,x.tick)||!["place","remove"].includes(a[1])||!(gakko?/^S[1-8]$/:/^S[1-6]$/).test(a[2])||!HEROES.has(a[3]))throw Error("ação inválida");return a});
  let casts=[];
  if(gakko){
    if(!Array.isArray(x.casts)||x.casts.length>2000)throw Error("manobras inválidas");
    const allowedSkills=new Set([...(resources?["ritual"]:[]),...(stress?["breath"]:[]),...(defense?["venom"]:[]),"inferner","trap","rescue","solar","paralysis","hercules","swing","dome","deathlock","vision","premonition","rewind","telekinesis","forcefield","crush","fuzilar","remote","evacuate","katana","repulsion","life","shear","yin","hurricane",...(release.version==="2.0.0"?[]:["shuriken"]),...((["2.2.0","2.2.1"].includes(release.version)||release.engine==="godot")?["voodoo","cannon","drake"]:[])]);
    casts=x.casts.map(c=>{
      if(!Array.isArray(c)||c.length!==4||!integer(c[0],0,x.tick)||!HEROES.has(c[1])||!allowedSkills.has(c[2]))throw Error("manobra inválida");
      const t=c[3];if(!(HEROES.has(t)||integer(t,1,100000)||Array.isArray(t)&&t.length===2&&finite(t[0],0,100)&&finite(t[1],0,75)))throw Error("alvo inválido");return c;
    });
  }
  let tactics, defeatReason, initiativeTrace;
  if(initiative){
    tactics={};
    for(const k of ["generated","posture","spent_basic","spent_manual","spent_deploy","spent_withdraw","hero_interrupts","enemy_interrupts","fizzles","deaths","withdrawals","trap_triggers",...(resources?["ammo_spent","shin_spent","magic_spent","magic_restored","ritual_taps","strain_damage","feedback_damage","swords_lost","swords_recovered","status_applied","initiative_wasted"]:[]),...(stress?["breath_taps","breath_shin","strain_events","max_stress"]:[]),...(defense?["hero_dodges","hero_blocks","enemy_dodges","enemy_blocks","hero_block_prevented","enemy_block_prevented","burn_damage_hero","burn_damage_enemy","poison_damage_hero","poison_damage_enemy","burn_applications","poison_applications","max_defense_chain"]:[])]){
      if(!finite(x.tactics?.[k],0,1000000))throw Error("estatística tática inválida");
      tactics[k]=x.tactics[k];
    }
    if(!integer(tactics.deaths,0,8)||tactics.posture>tactics.generated+0.0001)throw Error("estatística tática incoerente");
    defeatReason=x.defeatReason;
    if(!["","base","roster"].includes(defeatReason)||(x.outcome==="failure"&&defeatReason==="")||(defeatReason==="roster"&&tactics.deaths!==8))throw Error("motivo de derrota inválido");
  }
  if(resources){
    if(!Array.isArray(x.initiativeTrace)||x.initiativeTrace.length!==trace.length)throw Error("trajetória de Iniciativa inválida");
    initiativeTrace=x.initiativeTrace.map((p,i)=>{
      if(!Array.isArray(p)||p.length!==3||p[0]!==i||!finite(p[1],0,100)||!integer(p[2],0,4))throw Error("amostra de Iniciativa inválida");
      return p;
    });
    if(stress&&(!integer(tactics.max_stress,0,20)||!integer(tactics.strain_events,0,1000000)||!integer(tactics.breath_taps,0,1000000)))throw Error("estresse ou Fôlego incoerentes");
    if(tactics.ammo_spent>40||tactics.swords_recovered>tactics.swords_lost)throw Error("recursos individuais incoerentes");
  }
  const realtime=release.suite==="gakko-realtime-v3"||initiative;
  if(realtime&&!finite(x.elapsedSeconds,Math.max(0,x.tick-1),x.tick+1))throw Error("tempo real inválido");
  const strategy=waves[0].formation.map(s=>s.hero).filter(Boolean).sort().join("+");
  return {id:x.id,revision:x.revision,source,version:release.version,note:release.note,protocol:release.protocol,
    outcome:x.outcome,tick:x.tick,...(initiative?{tactics,defeatReason}:{}),...(resources?{initiativeTrace}:{}),...(realtime?{elapsedSeconds:x.elapsedSeconds}:{}),seed:x.seed,trace,waves,offers,choices,actions,...(gakko?{casts}:{}),truncated:!!x.truncated,strategy,
    firstOfferNew:offers.length?offers[0].cards.filter(c=>c[0]==="nova").length:null};
}
