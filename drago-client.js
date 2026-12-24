import { API_URL,CURRENT_RELEASE,RELEASES } from "./lib/drago-version.js";
import { sanitizeRecord } from "./lib/drago-record.js";
import { summarizeVersions } from "./lib/drago-metrics.js";
const PREFIX="frostguard:drago:run:";
const OPT="frostguard:drago:optout";
const root=document.getElementById("drago-dashboard");
const status=document.getElementById("drago-status");
const opt=document.getElementById("drago-optout");
let optedOut=false,runId=null,current=null,revision=0,lastTick=-1,lastWave=0,lastQueued=0,disabledForRun=false,flushing=false,lastSummary=null,localFailure=false;
let memory=new Map(),versionVerified=false;
const engine=document.getElementById("game-engine")?.textContent||"";
const verifyVersion=crypto.subtle.digest("SHA-256",new TextEncoder().encode(engine)).then(bytes=>{
  const hash=Array.from(new Uint8Array(bytes),b=>b.toString(16).padStart(2,"0")).join("");
  versionVerified=hash===CURRENT_RELEASE.engineHash;
  if(!versionVerified)status.textContent="Motor sem versão DRAGO correspondente. Coleta desativada para evitar mistura de versões.";
}).catch(()=>{versionVerified=false});

try{optedOut=localStorage.getItem(OPT)==="1"}catch{localFailure=true}
opt.checked=optedOut;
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
      try{const e=JSON.parse(localStorage.getItem(key));if(e?.record?.id){const old=entries.get(e.record.id);if(!old||old.record.revision<e.record.revision)entries.set(e.record.id,e)}}catch{}
    }
  }catch{localFailure=true}
  return [...entries.values()];
}
function makeId(){return crypto.randomUUID()}
function newRun(){
  current=null;runId=null;revision=0;lastTick=-1;lastWave=0;lastQueued=0;disabledForRun=false;
}
function capture(state){
  if(!state?.drago?.waves?.length)return;
  if(optedOut||disabledForRun||!versionVerified)return;
  if(!runId)runId=makeId();
  if(current&&["success","failure","abandonment"].includes(current.outcome))return;
  const d=state.drago;
  const outcome=state.estado==="VITORIA"?"success":state.estado==="DERROTA"?"failure":"incomplete";
  if(current&&state.tick===lastTick&&d.waves.length===lastWave&&outcome===current.outcome&&d.actions.length===current.actions.length&&d.choices.length===current.choices.length)return;
  const previousWave=lastWave;
  current=sanitizeRecord({id:runId,revision:++revision,version:CURRENT_RELEASE.version,protocol:CURRENT_RELEASE.protocol,
    outcome,tick:state.tick,seed:state.seed,trace:d.trace,waves:d.waves,offers:d.offers,choices:d.choices,actions:d.actions.slice(0,2000),truncated:d.truncated});
  lastTick=current.tick;lastWave=d.waves.length;
  putLocal({record:current,pending:true});
  if(revision===1||outcome!=="incomplete"||lastWave!==previousWave||state.estado==="PREP"||lastTick-lastQueued>=60){
    lastQueued=lastTick;void sync();
  }
}
function abandon(){
  if(current&&current.outcome==="incomplete"&&!optedOut&&!disabledForRun){
    current={...current,revision:++revision,outcome:"abandonment"};
    putLocal({record:current,pending:true});
    void sync();
  }
  newRun();
}
async function sync(){
  if(optedOut||flushing||!navigator.onLine)return;
  flushing=true;
  try{
    for(const e of readLocal().filter(e=>e.pending)){
      if(optedOut)break;
      try{
        const response=await fetch(API_URL,{method:"POST",headers:{"Content-Type":"application/json"},body:JSON.stringify(e.record),signal:AbortSignal.timeout(20000)});
        if(!response.ok)throw Error("upload");
        const ack=await response.json();
        if(!ack.ok||ack.revision!==e.record.revision)throw Error("ack");
        const latest=readLocal().find(x=>x.record.id===e.record.id);
        if(latest?.record.revision===e.record.revision)putLocal({record:latest.record,pending:false});
      }catch{break}
    }
  }finally{flushing=false}
}
// No persistent player/user ID. Opt-out stops sharing immediately; already transmitted
// anonymous checkpoints remain (shown in the notice). Keep local queue for network retry.
opt.addEventListener("change",()=>{
  optedOut=opt.checked;
  try{localStorage.setItem(OPT,optedOut?"1":"0")}catch{localFailure=true}
  if(optedOut){
    disabledForRun=true;
    // Explicit opt-out revokes all unsent telemetry from this browser.
    for(const e of readLocal().filter(x=>x.pending)){
      memory.delete(e.record.id);try{localStorage.removeItem(PREFIX+e.record.id)}catch{}
    }
  }else{void sync()}
});
window.addEventListener("online",()=>void sync());
window.addEventListener("pagehide",()=>{
  // Last local checkpoint stays incomplete. An explicit reset, not a hidden tab, is abandonment.
  if(!optedOut&&!disabledForRun&&current){
    const e=readLocal().find(x=>x.record.id===current.id);
    if(e?.pending){
      const body=JSON.stringify(current);
      if(new Blob([body]).size<60000)navigator.sendBeacon?.(API_URL,new Blob([body],{type:"text/plain"}));
    }
  }
});
setInterval(()=>void sync(),20000);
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
  if(data.versions.length>1){
    const wrap=element("div",undefined,root);wrap.style.cssText="overflow-x:auto;margin:12px 0";
    const t=element("table",undefined,wrap);t.style.cssText="border-collapse:collapse;font-size:12px;min-width:100%";
    const tr=element("tr",undefined,t);element("th","Comparação",tr);
    for(const v of data.versions)element("th",v.release.version,tr);
    for(let i=0;i<16;i++){
      const row=element("tr",undefined,t);element("td",data.versions[0].dimensions[i].name,row);
      for(const v of data.versions){
        const d=v.dimensions[i];const value=element("td",fmt(d.value)+" (N="+d.n+")",row);
        value.style.cssText="padding:6px;border-bottom:1px solid var(--border);min-width:100px";
      }
    }
    element("p","Compare apenas protocolos e populações comparáveis.",wrap);
  }
  for(const v of [...data.versions].reverse()){
    const panel=element("section",undefined,root);panel.className="hero-card";
    const h=element("h3",v.release.version+" · "+v.release.date,panel);h.style.color="var(--gold)";
    element("p",v.release.note,panel);
    element("p",v.total+" runs observadas · "+v.regular+" encerramentos regulares · "+v.counts.success+" vitórias · "+v.counts.failure+" derrotas",panel);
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
async function refresh(){
  status.textContent="Atualizando...";await sync();
  const locals=readLocal();
  const pending=locals.filter(e=>e.pending).length;
  try{
    const response=await fetch(API_URL,{cache:"no-store",signal:AbortSignal.timeout(25000)});
    if(!response.ok)throw Error("api");
    const data=await response.json();
    if(data.source!=="global"||!Array.isArray(data.versions))throw Error("dados");
    render(data);
    status.textContent="Histórico global • "+data.total+" runs • "+pending+" checkpoint(s) local(is) pendente(s)"+(localFailure?" • armazenamento local limitado":"")+(!versionVerified?" • versão do motor não reconhecida; coleta desativada":"");
  }catch{
    let records=locals.map(e=>e.record);
    render({source:"local",total:records.length,versions:summarizeVersions(records,RELEASES)});
    status.textContent="Servidor indisponível — exibindo apenas este navegador ("+records.length+" runs). "+pending+" pendentes de envio."+(localFailure?" Armazenamento local limitado.":"");
  }
}
document.querySelector('nav.tabs button[data-tab="tab-drago"]').addEventListener("click",()=>void refresh());
document.getElementById("drago-refresh").addEventListener("click",()=>void refresh());
document.getElementById("drago-export").addEventListener("click",()=>{
  if(!lastSummary)return;
  const url=URL.createObjectURL(new Blob([JSON.stringify(lastSummary,null,2)],{type:"application/json"}));
  const a=document.createElement("a");a.href=url;a.download="frostguard-drago-resumo.json";a.click();setTimeout(()=>URL.revokeObjectURL(url),1000);
});
void sync();
