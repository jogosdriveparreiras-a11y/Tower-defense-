import { CURRENT_RELEASE,RELEASES } from "./lib/drago-version.js?v=3.5.0";
import { sanitizeRecord } from "./lib/drago-record.js?v=3.5.0";
import { summarizeVersions } from "./lib/drago-metrics.js?v=3.5.0";
const API_URL=new URL("/api/drago",location.href).href;
const PREFIX="frostguard:drago:run:";
const root=document.getElementById("drago-dashboard"),status=document.getElementById("drago-status");
const source=new URLSearchParams(location.search).get("dragoqa")==="1"?"qa":"human";
let runId=null,current=null,revision=0,lastTick=-1,lastWave=0,lastQueued=0,flushing=null,lastSummary=null,localFailure=false,lastError="",view="human",globalData=null,fetchError="";
let memory=new Map(),versionVerified=false,versionError="";
const verifyVersion=(async()=>{
  try{
    const expected=document.querySelector('meta[name="frostguard-version"]')?.content;
    if(expected!==CURRENT_RELEASE.version||CURRENT_RELEASE.engine!=="godot")throw Error("Manifesto de versão desatualizado; recarregue a página");
    if(!globalThis.crypto?.subtle)throw Error("Navegador sem verificação SHA-256");
    const response=await fetch("./godot/engine-manifest.json?v="+expected,{cache:"no-store"});
    if(!response.ok)throw Error("Manifesto Godot indisponível");
    const manifest=await response.json();
    if(manifest.version!==expected||manifest.engineHash!==CURRENT_RELEASE.engineHash)throw Error("Identidade do motor Godot incompatível");
    const pack=await fetch("./godot/index.pck?v="+expected);
    if(!pack.ok)throw Error("Pacote do motor indisponível");
    const bytes=await crypto.subtle.digest("SHA-256",await pack.arrayBuffer());
    const hash=Array.from(new Uint8Array(bytes),b=>b.toString(16).padStart(2,"0")).join("");
    if(hash!==manifest.pckSha256)throw Error("Pacote Godot não corresponde à versão publicada");
    versionVerified=true;
  }catch(e){versionError=e.message;status.textContent="Coleta indisponível: "+versionError;console.error("DRAGO:",versionError)}
})();
function putLocal(entry){
  memory.set(entry.record.id,entry);
  try{localStorage.setItem(PREFIX+entry.record.id,JSON.stringify(entry));return true}
  catch{localFailure=true;return false}
}
function readLocal(){
  const entries=new Map(memory);
  try{
    for(let i=0;i<localStorage.length;i++){
      const key=localStorage.key(i);
      if(!key?.startsWith(PREFIX))continue;
      try{
        const e=JSON.parse(localStorage.getItem(key));if(!e?.record?.id)continue;
        const old=entries.get(e.record.id);if(!old||old.record.revision<e.record.revision)entries.set(e.record.id,e);
      }catch{}
    }
  }catch{localFailure=true}
  return [...entries.values()];
}
function makeId(){
  if(crypto.randomUUID)return crypto.randomUUID();
  const b=crypto.getRandomValues(new Uint8Array(16));b[6]=b[6]&15|64;b[8]=b[8]&63|128;
  const x=Array.from(b,v=>v.toString(16).padStart(2,"0")).join("");
  return x.slice(0,8)+"-"+x.slice(8,12)+"-"+x.slice(12,16)+"-"+x.slice(16,20)+"-"+x.slice(20);
}
function newRun(){current=null;runId=null;revision=0;lastTick=-1;lastWave=0;lastQueued=0}
function capture(state){
  if(!state?.drago?.waves?.length||!versionVerified)return;
  try{
    if(!runId)runId=makeId();
    if(current&&["success","failure","abandonment"].includes(current.outcome))return;
    const d=state.drago,outcome=state.estado==="VITORIA"?"success":state.estado==="DERROTA"?"failure":"incomplete";
    if(current&&state.tick===lastTick&&d.waves.length===lastWave&&outcome===current.outcome&&d.actions.length===current.actions.length&&d.choices.length===current.choices.length&&(d.casts?.length||0)===(current.casts?.length||0))return;
    const previousWave=lastWave;
    current=sanitizeRecord({id:runId,source,revision:++revision,version:CURRENT_RELEASE.version,protocol:CURRENT_RELEASE.protocol,
      outcome,tick:state.tick,elapsedSeconds:state.elapsedSeconds,seed:state.seed,trace:d.trace,waves:d.waves,offers:d.offers,choices:d.choices,actions:d.actions.slice(0,2000),casts:(d.casts||[]).slice(0,2000),truncated:d.truncated,tactics:d.tactics,initiativeTrace:d.initiativeTrace,defeatReason:d.defeatReason},RELEASES);
    lastTick=current.tick;lastWave=d.waves.length;
    putLocal({record:current,pending:true});
    if(revision===1||outcome!=="incomplete"||lastWave!==previousWave||state.estado==="PREP"||lastTick-lastQueued>=60){lastQueued=lastTick;void sync()}
  }catch(e){lastError="Captura: "+e.message;console.error("DRAGO:",lastError)}
}
function abandon(){
  if(current&&current.outcome==="incomplete"){
    current={...current,revision:++revision,outcome:"abandonment"};
    putLocal({record:current,pending:true});void sync();
  }
  newRun();
}
async function request(url,options={},timeout=20000){
  const controller=new AbortController(),timer=setTimeout(()=>controller.abort(),timeout);
  try{return await fetch(url,{...options,signal:controller.signal})}finally{clearTimeout(timer)}
}
function sync(){
  if(flushing)return flushing;
  flushing=(async()=>{
    const failed=new Set();
    for(let cycle=0;cycle<4;cycle++){
      const entries=readLocal().filter(e=>e.pending&&!failed.has(e.record.id));
      if(!entries.length)break;
      for(const e of entries){
        try{
          const record=sanitizeRecord(e.record,RELEASES);
          const response=await request(API_URL,{method:"POST",headers:{"Content-Type":"text/plain;charset=UTF-8"},body:JSON.stringify(record)});
          let ack;try{ack=await response.json()}catch{}
          if(!response.ok)throw Error("HTTP "+response.status+(ack?.error?" — "+ack.error:""));
          if(!ack?.ok||ack.revision!==record.revision||ack.source!==record.source)throw Error("Confirmação de armazenamento incompatível");
          const latest=readLocal().find(x=>x.record.id===record.id);
          if(latest?.record.revision===record.revision)putLocal({record,pending:false});
        }catch(err){
          lastError="Envio: "+err.message;failed.add(e.record.id);
          const latest=readLocal().find(x=>x.record.id===e.record.id);
          if(latest?.record.revision===e.record.revision)putLocal({...e,error:err.message});
          console.warn("DRAGO:",lastError);
        }
      }
    }
    if(!readLocal().some(x=>x.pending)&&lastError.startsWith("Envio:"))lastError="";
  })().finally(()=>{flushing=null;updateStatus()});
  return flushing;
}
window.addEventListener("online",()=>void sync());
window.addEventListener("pagehide",()=>{
  if(current&&readLocal().find(x=>x.record.id===current.id)?.pending){
    const body=JSON.stringify(current);
    if(new Blob([body]).size<60000)navigator.sendBeacon?.(API_URL,new Blob([body],{type:"text/plain"}));
  }
});
setInterval(()=>void sync(),15000);
window.DragoTelemetry={capture,abandon,ready:verifyVersion};
function element(tag,txt,parent){
  const el=document.createElement(tag);
  if(txt!==undefined)el.textContent=txt;
  if(parent)parent.append(el);
  return el;
}
function fmt(v){
  if(v===null||v===undefined)return "N/A";
  if(typeof v==="number")return Number.isInteger(v)?String(v):v.toFixed(3);
  if(typeof v==="object")return Object.entries(v).map(([k,x])=>k+": "+fmt(x)).join(" • ");
  return String(v);
}
function render(data){
  root.replaceChildren();
  lastSummary=data;
  if(data.source==="synthetic"){
    for(const release of [...RELEASES].reverse().filter(r=>r.benchmarkReference)){
      element("p",release.version+" · Alteração visual, sem novas simulações. Referência de regras: "+release.benchmarkReference+" (dados não duplicados).",root);
    }
  }
  if(data.versions.length>1){
    const wrap=element("div",undefined,root);wrap.style.cssText="overflow-x:auto;margin:12px 0";
    const t=element("table",undefined,wrap);t.style.cssText="border-collapse:collapse;font-size:12px;min-width:100%";
    const tr=element("tr",undefined,t);element("th","Comparação",tr);
    for(const v of data.versions)element("th",v.release.version,tr);
    for(let i=0;i<data.versions[0].dimensions.length;i++){
      const row=element("tr",undefined,t);element("td",data.versions[0].dimensions[i].name,row);
      for(const v of data.versions){
        const d=v.dimensions[i];const value=element("td",fmt(d.value)+" (N="+d.n+")",row);
        value.style.cssText="padding:6px;border-bottom:1px solid var(--border);min-width:100px";
      }
    }
    element("p","Compare apenas colunas do mesmo protocolo e da mesma suíte. A versão 3.5.0 inclui Esquiva, Bloqueio, Queimadura e Veneno; 3.4.0 inclui custo por estrela, Fôlego e estresse cumulativo; 3.3.0 usa políticas de recursos individuais; 3.2.0 usa políticas de Iniciativa; 3.1.0 usa tempo contínuo; FrostGuard pertence a outra suíte. Diferenças entre suítes não isolam o efeito das regras.",wrap);
  }
  for(const v of [...data.versions].reverse()){
    const panel=element("section",undefined,root);panel.className="hero-card";
    const h=element("h3",v.release.version+" · "+v.release.date+" · "+v.release.protocol,panel);h.style.color="var(--gold)";
    element("p",v.release.note,panel);
    element("p",v.total+" runs observadas · "+v.regular+" encerramentos regulares · "+v.counts.success+" vitórias · "+v.counts.failure+" derrotas",panel);
    if(v.tactics){
      const t=v.tactics;
      element("p","Médias por run · I gerada "+fmt(t.generated)+" (Posturas "+fmt(t.posture)+") · Básicos "+fmt(t.spent_basic)+" · Manobras "+fmt(t.spent_manual)+" · Implantação "+fmt(t.spent_deploy)+" · Retirada "+fmt(t.spent_withdraw)+" · Interrupções inimigas "+fmt(t.enemy_interrupts)+" · Heróis interrompidos "+fmt(t.hero_interrupts)+" · Mortes "+fmt(t.deaths),panel);
    }
    if(v.initiativeCurve?.length){
      const t=element("table",undefined,panel);t.style.cssText="font-size:12px;width:100%;border-collapse:collapse";
      const head=element("tr",undefined,t);for(const x of ["Tempo (s)","I mediana","Q25–Q75","N em curso"])element("th",x,head);
      for(const p of v.initiativeCurve){const tr=element("tr",undefined,t);for(const x of [p.tick,fmt(p.median),fmt(p.q25)+"–"+fmt(p.q75),p.n])element("td",String(x),tr)}
      element("p","Iniciativa amostrada a cada segundo; tabela em intervalos de 30 s, apenas partidas ainda em curso. N muda com o tempo.",panel);
    }
    if(v.tactics?.ammo_spent!==undefined){
      const t=v.tactics;
      element("p","Recursos por run · Balas "+fmt(t.ammo_spent)+" · Shin "+fmt(t.shin_spent)+" · Magia "+fmt(t.magic_spent)+" · Magia recuperada "+fmt(t.magic_restored)+" · Sobrecarga PV "+fmt(t.strain_damage)+" · Retorno de barreira PV "+fmt(t.feedback_damage)+" · Espadas perdidas/recuperadas "+fmt(t.swords_lost)+"/"+fmt(t.swords_recovered)+" · I desperdiçada no teto "+fmt(t.initiative_wasted),panel);
    }
    if(v.tactics?.hero_dodges!==undefined){
      const t=v.tactics;
      element("p","Defesas por run · Heróis: "+fmt(t.hero_dodges)+" esquivas / "+fmt(t.hero_blocks)+" bloqueios · Zangões: "+fmt(t.enemy_dodges)+" esquivas / "+fmt(t.enemy_blocks)+" bloqueios · Dano evitado: "+fmt(t.hero_block_prevented)+" / "+fmt(t.enemy_block_prevented),panel);
      element("p","Danos de status (heróis / Zangões) · Queimadura "+fmt(t.burn_damage_hero)+" / "+fmt(t.burn_damage_enemy)+" · Veneno "+fmt(t.poison_damage_hero)+" / "+fmt(t.poison_damage_enemy)+" · Aplicações: "+fmt(t.burn_applications)+" / "+fmt(t.poison_applications)+" · Pico de defesas consecutivas "+fmt(t.max_defense_chain),panel);
    }
    if(v.tactics?.breath_shin!==undefined){
      const t=v.tactics;
      element("p","Fôlego por run · Shin restaurado "+fmt(t.breath_shin)+" · Toques "+fmt(t.breath_taps)+" · Repetições com estresse "+fmt(t.strain_events)+" · Pico médio de estresse "+fmt(t.max_stress),panel);
    }
    if(v.byAgent){
      element("p","Políticas fixas · "+v.seedCount+" sementes idênticas por política · "+v.suite,panel);
      const wrap=element("div",undefined,panel);wrap.style.overflowX="auto";
      const agents=element("table",undefined,wrap);agents.style.cssText="width:100%;font-size:12px;border-collapse:collapse";
      const hr=element("tr",undefined,agents);
      for(const x of ["Estratégia","N","Vitórias","Duração mediana","Vidas medianas",...(v.tactics?["I manobras","I implantação","Interrupt. inimigas","Mortes"]:[])])element("th",x,hr);
      for(const a of v.byAgent){const r=element("tr",undefined,agents);
        for(const x of [a.label,a.total,a.winRate===null?"N/A":(a.winRate*100).toFixed(1)+"%",fmt(a.medianTicks),fmt(a.medianLives),...(v.tactics?[fmt(a.tactics.spent_manual),fmt(a.tactics.spent_deploy),fmt(a.tactics.enemy_interrupts),fmt(a.tactics.deaths)]:[])])element("td",String(x),r).style.cssText="padding:5px;border-bottom:1px solid var(--border)";
      }
      if(v.tactics)element("p","Colunas táticas: médias por partida. Iniciativa, Posturas, interrupções e mortes também ficam no arquivo bruto.",panel);
      const link=element("a","Baixar partidas sintéticas (JSONL.GZ)",panel);link.href=API_URL+"?archive="+encodeURIComponent(v.release.version);link.style.display="block";
    }
    const table=element("table",undefined,panel);table.style.cssText="width:100%;border-collapse:collapse;font-size:12px;table-layout:fixed;overflow-wrap:anywhere";
    const head=element("tr",undefined,table);
    ["Dimensão","Valor","N"].forEach((name,i)=>{let th=element("th",name,head);th.style.cssText="text-align:left;border-bottom:1px solid var(--border);padding:5px";th.style.width=i===0?"32%":i===1?"55%":"13%"});
    for(const d of v.dimensions){
      const tr=element("tr",undefined,table);
      const label=element("td",d.name,tr), value=element("td",fmt(d.value),tr), n=element("td",String(d.n),tr);
      for(const c of [label,value,n])c.style.cssText="border-bottom:1px solid var(--border);padding:6px;vertical-align:top";
      const detail=element("small",d.note,label);detail.style.cssText="display:block;color:var(--muted);margin-top:4px";
      if(d.q25!==undefined)element("small"," Q25: "+fmt(d.q25)+"; Q75: "+fmt(d.q75)+"; Q90: "+fmt(d.q90),value).style.display="block";
    }
    const protocol=element("details",undefined,panel);
    element("summary","Parâmetros e sensibilidade",protocol);
    element("pre",JSON.stringify({protocol:v.protocol,sensitivity:v.sensitivity,VD:v.dimensions[10],strategies:v.strategies},null,2),protocol).style.cssText="white-space:pre-wrap;overflow-wrap:anywhere;font-size:10px";
  }
}
function selected(){
  if(view==="lab"){
    const versions=globalData?.lab||[];
    return {source:"synthetic",total:versions.reduce((n,v)=>n+v.total,0),versions};
  }
  if(view==="human"&&globalData?.source==="global")return {source:"global",total:globalData.total,versions:globalData.versions};
  const records=readLocal().filter(e=>(e.record.source||"human")==="human").flatMap(e=>{try{return [sanitizeRecord(e.record,RELEASES)]}catch{return []}});
  return {source:"local",total:records.length,versions:summarizeVersions(records,RELEASES)};
}
function updateStatus(){
  const entries=readLocal(),pending=entries.filter(e=>e.pending&&((e.record.source||"human")==="human")).length;
  const parts=[globalData?.source==="global"?"Partidas reais no servidor: "+globalData.total:"Servidor ainda não consultado ou indisponível",
    "Pendentes neste navegador: "+pending,"Simulações arquivadas: "+(globalData?.lab||[]).reduce((n,v)=>n+v.total,0)];
  if(view==="local"||(!globalData?.source&&view==="human"))parts.push("Exibindo partidas deste navegador, inclusive sincronizadas");
  if(source==="qa")parts.push("QA: "+(globalData?.qaTotal??"—")+" partidas validadas, excluídas das reais");
  if(fetchError)parts.push(fetchError);
  if(lastError)parts.push(lastError);
  if(localFailure)parts.push("Armazenamento local limitado");
  if(versionError)parts.push("Coleta indisponível: "+versionError);
  status.textContent=parts.join(" • ");
}
function show(){
  const data=selected();
  render(data);
  if(view==="lab"&&!data.versions.length)element("p","Simulações ainda não disponíveis no servidor.",root);
  updateStatus();
}
async function refresh(){
  status.textContent="Consultando histórico e sincronizando fila...";
  await sync();
  try{
    const response=await request(API_URL,{cache:"no-store"},25000);
    const data=await response.json();
    if(!response.ok||data.source!=="global"||!Array.isArray(data.versions)){
      if(Array.isArray(data.lab))globalData={lab:data.lab};
      throw Error(data.error||"HTTP "+response.status);
    }
    globalData=data;fetchError="";
  }catch(err){fetchError="Consulta: "+err.message}
  show();
}
for(const [id,key] of [["drago-human","human"],["drago-lab","lab"],["drago-local","local"]]){
  document.getElementById(id).addEventListener("click",()=>{view=key;show();void refresh()});
}

document.getElementById("drago-refresh").addEventListener("click",()=>void refresh());
document.getElementById("drago-export").addEventListener("click",()=>{
  if(!lastSummary)return;
  const url=URL.createObjectURL(new Blob([JSON.stringify(lastSummary,null,2)],{type:"application/json"}));
  const a=document.createElement("a");a.href=url;a.download="frostguard-drago-"+lastSummary.source+".json";a.click();setTimeout(()=>URL.revokeObjectURL(url),1000);
});
void sync();

void verifyVersion.then(()=>{if(versionVerified)window.gakkoTelemetryReady?.()});
