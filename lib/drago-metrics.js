// DRAGO (tese, capítulo 7, revisão de 24/12/2026), protocolo congelado em drago-frost-1.
export const PROTOCOL = Object.freeze({
  id: "drago-frost-1", unit: "run", timeUnit: "tick", epsilon: 0.05,
  dramaThreshold: 0.25, alpha: 0.05, minSupport: 20,
  grid: Array.from({length:20}, (_,i)=>(i+1)/20),
  phi: "a = (vidas / 20) × disponibilidade de HP dos heróis comprometidos − ameaça remanescente normalizada da campanha",
  strategy: "composição inicial observada (heróis, sem distinguir slots); controlada pelo jogador, inclui formação padrão",
  entropyFactor: "quantidade de cartas de nova manobra na primeira oferta aleatória",
  reversal: "liderança válida oposta em tick posterior",
  note: "Proxy observável experimental; sem probabilidade de vitória. Participantes: defensores (+) e desafio (−)."
});
export const GAKKO_PROTOCOL = Object.freeze({...PROTOCOL,id:"drago-gakko-2",timeUnit:"segundo de combate (1 tick)",strategy:"herói inicial escolhido; implantação subsequente e manobras manuais variam",entropyFactor:"quantidade de cartas de nova manobra na primeira oferta",note:"Proxy DRAGO: fórmulas mantidas; regras, elenco, relógio, postura e população alterados. Compare diretamente apenas versões do mesmo protocolo."});
export const NAMES = ["Equilíbrio","Adoção","Intransitividade","Vantagem Inicial","Entropia","Efeito do Jogador","Incerteza","Permanência","Momentum","Movimento Decisivo","Vantagem Decisiva","Correção","Resiliência","Drama","Duração","Conclusividade"];
const mean = xs => xs.length ? xs.reduce((a,b)=>a+b,0)/xs.length : null;
const ratio = (n,d) => d ? n/d : null;
export function quantile(xs,q) {
  if (!xs.length) return null;
  const sorted=[...xs].sort((a,b)=>a-b), x=(sorted.length-1)*q, i=Math.floor(x);
  return sorted[i]+(sorted[Math.min(i+1,sorted.length-1)]-sorted[i])*(x-i);
}
export const median = xs => quantile(xs,.5);
export function sampleSD(xs) {
  if (xs.length<2) return null;
  const m=mean(xs);
  return Math.sqrt(xs.reduce((s,x)=>s+(x-m)**2,0)/(xs.length-1));
}
function pearsonAbs(xs,ys) {
  if(xs.length<2 || xs.length!==ys.length) return null;
  const mx=mean(xs), my=mean(ys);
  let xy=0, xx=0, yy=0;
  xs.forEach((x,i)=>{const a=x-mx,b=ys[i]-my;xy+=a*b;xx+=a*a;yy+=b*b});
  return xx&&yy ? Math.min(1,Math.abs(xy/Math.sqrt(xx*yy))) : null;
}
const leader=(a,e)=>a>=e?1:a<=-e?-1:0;
const completed=r=>r.outcome==="success"||r.outcome==="failure";
export function trajectory(record, epsilon=PROTOCOL.epsilon) {
  const a=record.trace.map(p=>p[4]), T=record.tick;
  if(record.truncated || record.trace.length!==T+1 || T<=0) return null;
  const l=a.map(v=>leader(v,epsilon));
  let switches=0,eligible=0,last=0,weighted=0,allWeight=0,seq=0,prev=0,runs=[];
  for(let i=0;i<l.length;i++){
    if(l[i] && last && last!==l[i]) switches++;
    if(l[i]) last=l[i];
    if(i===l.length-1) break;
    if(l[i]) {
      eligible++;
      const d=a[i+1]-a[i];
      allWeight+=Math.abs(d);
      if(l[i]*d>0) weighted+=Math.abs(d);
    }
    if(l[i] && l[i]===prev) seq++;
    else {if(seq) runs.push(seq/T);seq=l[i]?1:0}
    prev=l[i];
  }
  if(seq) runs.push(seq/T);
  let md=null;
  if(completed(record)){
    const w=record.outcome==="success"?1:-1;
    let lastAdversary=-1;
    l.forEach((v,i)=>{if(v===-w)lastAdversary=i});
    for(let i=lastAdversary+1;i<l.length;i++){if(l[i]===w){md=i/T;break}}
  }
  // Correção e resiliência na perspectiva focal dos defensores.
  let corrections=[], maxDef=0,minAfter=0,active=false, losses=0,recovered=0, lostAt=null,recoveryTimes=[];
  for(let i=0;i<a.length;i++){
    const deficit=Math.max(0,-a[i]);
    if(!active&&l[i]===-1){active=true;maxDef=deficit;minAfter=deficit}
    if(active){
      if(deficit>maxDef){maxDef=deficit;minAfter=deficit}
      else minAfter=Math.min(minAfter,deficit);
      if(l[i]===1||i===a.length-1){corrections.push((maxDef-minAfter)/maxDef);active=false}
    }
    if(i>0&&l[i-1]===1&&l[i]!==1&&lostAt===null){losses++;lostAt=i}
    if(l[i]===1&&lostAt!==null){recovered++;recoveryTimes.push((i-lostAt)/T);lostAt=null}
  }
  const winner=record.outcome==="success"?1:-1;
  const drama=completed(record)&&record.outcome==="success"?Number(a.some(v=>-winner*v>=PROTOCOL.dramaThreshold)):null;
  return { U:ratio(switches,eligible),switches,eligible,P:runs.length?Math.max(...runs):0,
    permanenceRuns:runs,M:ratio(weighted,allWeight),momentumWeight:allWeight,MD:md,
    Co:mean(corrections),corrections,R:ratio(recovered,losses),losses,recovered,recoveryTimes,Dr:drama };
}
function decisive(records, sign){
  const curve=PROTOCOL.grid.map(threshold=>{
    let n=0, reversals=0;
    for(const r of records){
      const i=r.trace.findIndex(p=>sign*p[4]>=threshold);
      if(i<0)continue;
      n++;
      if(r.trace.slice(i+1).some(p=>sign*p[4]<=-PROTOCOL.epsilon))reversals++;
    }
    return {threshold,n,reversals,rate:ratio(reversals,n)};
  });
  const supported=curve.filter(p=>p.n>=PROTOCOL.minSupport);
  const point=supported.find((p,i)=>supported.slice(i).every(q=>q.rate<=PROTOCOL.alpha));
  return {value:point?.threshold??null,curve};
}
function stats(values) {
  return {value:median(values),n:values.length,q25:quantile(values,.25),q75:quantile(values,.75),q90:quantile(values,.9)};
}
function summarize(records,release) {
  const regular=records.filter(completed);
  const valid=regular.filter(r=>!r.truncated&&r.trace.length===r.tick+1&&r.tick>0);
  const ts=valid.map(r=>trajectory(r)).filter(Boolean);
  const groups={};
  for(const r of records){
    const k=r.strategy||"sem heróis";
    const g=groups[k]??(groups[k]={strategy:k,uses:0,success:0,failure:0});
    g.uses++;
    if(r.outcome==="success")g.success++;
    if(r.outcome==="failure")g.failure++;
  }
  const strategies=Object.values(groups).map(g=>({...g,adoption:ratio(g.uses,records.length),rate:ratio(g.success,g.success+g.failure)})).sort((a,b)=>b.uses-a.uses);
  const rates=strategies.filter(s=>s.rate!==null).map(s=>s.rate);
  const factor=regular.filter(r=>r.firstOfferNew!==null);
  const entropy=pearsonAbs(factor.map(r=>r.firstOfferNew),factor.map(r=>Number(r.outcome==="success")));
  const vdPlus=decisive(valid,1),vdMinus=decisive(valid,-1);
  const correction=ts.flatMap(t=>t.corrections), permanence=ts.flatMap(t=>t.permanenceRuns), recovery=ts.flatMap(t=>t.recoveryTimes);
  const loss=ts.reduce((s,t)=>s+t.losses,0), rec=ts.reduce((s,t)=>s+t.recovered,0);
  const drama=ts.map(t=>t.Dr).filter(v=>v!==null);
  const counts={success:0,failure:0,abandonment:0,incomplete:0};
  for(const r of records)counts[r.outcome]++;
  const dim=(name,value,n,note,extra={})=>({name,value,n,note,...extra});
  const traj=(name,key)=>{const vals=ts.map(t=>t[key]).filter(v=>v!==null);const a=stats(vals);return dim(name,a.value,a.n,"Mediana entre runs regulares com trajetória válida.",a)};
  const tactical=records.filter(r=>r.tactics);
  const tacticalMeans=tactical.length?Object.fromEntries(Object.keys(tactical[0].tactics).map(k=>[k,mean(tactical.map(r=>r.tactics[k]))])):null;
  const traces=records.filter(r=>r.initiativeTrace?.length);
  const initiativeCurve=[];
  if(traces.length)for(let tick=0;tick<=1200;tick+=30){
    const values=traces.filter(r=>r.initiativeTrace.length>tick).map(r=>r.initiativeTrace[tick][1]);
    if(!values.length)break;
    initiativeCurve.push({tick,n:values.length,median:median(values),q25:quantile(values,.25),q75:quantile(values,.75)});
  }
  return {release, total:records.length,regular:regular.length, counts, ...(initiativeCurve.length?{initiativeCurve}:{}), ...(tacticalMeans?{tactics:tacticalMeans}:{}), protocol:release.protocol===GAKKO_PROTOCOL.id?GAKKO_PROTOCOL:PROTOCOL, strategies,
    dimensions:[
      dim(NAMES[0],sampleSD(rates),rates.length,"DP amostral das taxas de sucesso por composição; amostra não controlada.",{strategies}),
      dim(NAMES[1],strategies.length?Object.fromEntries(strategies.map(g=>[g.strategy,g.adoption])):null,records.length,"Frequência de composições iniciais observadas.",{strategies}),
      dim(NAMES[2],null,0,"N/A: não há confrontos estratégia × estratégia."),
      dim(NAMES[3],null,0,"N/A: não há alternância de primeiro jogador."),
      dim(NAMES[4],entropy,factor.length,"Associação ponto-bisserial absoluta da quantidade de novas manobras da primeira oferta com sucesso; não causal.",{excluded:regular.length-factor.length}),
      dim(NAMES[5],null,0,"N/A: não são coletados identificadores persistentes de jogadores."),
      traj(NAMES[6],"U"),
      {...traj(NAMES[7],"P"),sequenceMedian:median(permanence),sequenceQ90:quantile(permanence,.9)},
      traj(NAMES[8],"M"),
      traj(NAMES[9],"MD"),
      dim(NAMES[10],vdPlus.value===null&&vdMinus.value===null?null:{defenders:vdPlus.value,challenge:vdMinus.value},valid.length,"Limiar de cauda por lado; tolerância 5%, mínimo 20 runs por ponto.",{defenders:vdPlus,challenge:vdMinus}),
      dim(NAMES[11],mean(correction),correction.length,"Média por episódios de desvantagem dos defensores.",{q25:quantile(correction,.25),q75:quantile(correction,.75)}),
      dim(NAMES[12],ratio(rec,loss),loss,"Recuperações por perda de liderança focal; episódios em runs regulares.",{recovered:rec,recoveryTimeMedian:median(recovery)}),
      dim(NAMES[13],mean(drama),drama.length,"Vitórias dos defensores após déficit ≥ 0,25; denominador: vitórias elegíveis."),
      {...dim(NAMES[14],median(regular.map(r=>r.tick)),regular.length,"Mediana em ticks de runs regulares; interrupções censuradas."),...stats(regular.map(r=>r.tick)),censored:records.length-regular.length},
      dim(NAMES[15],records.length?{success:ratio(counts.success,records.length),failure:ratio(counts.failure,records.length),timeout:null,draw:null,abandonment:ratio(counts.abandonment,records.length),incomplete:ratio(counts.incomplete,records.length)}:null,records.length,"Timeout/empate não são regras do jogo; último checkpoint sem término = incompleto.")
    ],sensitivity:[.025,.05,.1].map(e=>{const xs=valid.map(r=>trajectory(r,e));return {epsilon:e,U:median(xs.map(t=>t.U).filter(v=>v!==null)),P:median(xs.map(t=>t.P)),M:median(xs.map(t=>t.M).filter(v=>v!==null)),MD:median(xs.map(t=>t.MD).filter(v=>v!==null)),Co:mean(xs.flatMap(t=>t.corrections)),R:ratio(xs.reduce((a,t)=>a+t.recovered,0),xs.reduce((a,t)=>a+t.losses,0))}}),
    };
}
export function summarizeVersions(records,releases){
  return releases.map(release=>summarize(records.filter(r=>r.version===release.version && r.protocol===release.protocol),release));
}
