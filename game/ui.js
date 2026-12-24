(() => {
"use strict";
const $=id=>document.getElementById(id),MAP=$("map"), canvas=$("routes"),ctx=canvas.getContext("2d");
const order=["krystal","liz","vikki","yuina","tenma","cory","matt","james"], voiceLines={krystal:["Pode deixar comigo.","Pronta para agir."],liz:["Meu arco solar está pronto.","O ritual foi preparado."],vikki:["Deixa comigo!","Vamos nessa!"],yuina:["Eu previ isso.","Eu sei o que fazer."],tenma:["Eu cuido disso.","Telecinese pronta."],cory:["É só apontar!","Pronto para saltar!"],matt:["Fique atrás de mim.","Minha espada está pronta."],james:["Vou segurar a linha.","O vento está comigo."]};
const voices=new Set(["krystal","liz","vikki","tenma","cory","james"]);
let state=null,py=null,busy=false,deploy=null,selected=null,target=null,sheet=null,readyOld=new Map(),jumps=new Map(),lastQuote="",audioOn=true,voice=null,unlocked=false,atlasLoaded=false,ended=false,fxSeen=new Set(),fxAudio=new Map(),sfxOn=true;
const portrait=new Image();portrait.onload=()=>{atlasLoaded=true;if(state)render()};portrait.src="./assets/portraits.webp";
const getHero=id=>state?.heroes.find(h=>h.id===id),getSlot=id=>state?.slots.find(s=>s.id===id);
function esc(v){return String(v).replace(/[&<>"']/g,c=>({"&":"&amp;","<":"&lt;",">":"&gt;",'"':"&quot;","'":"&#39;"}[c]))}
function pos(id){let i=order.indexOf(id);return ((i%4)*100/3)+"% "+(i>=4?"100%":"0%")}
function pic(h,kind="portrait"){return '<span class="'+kind+' portrait-art '+(atlasLoaded?"loaded":"")+'" style="background-position:'+pos(h.id)+';background-color:'+h.color+'33">'+(atlasLoaded?"":esc(h.name[0]))+'</span>'}
function say(id,which=0){
  const h=getHero(id);if(!h)return;lastQuote=h.name+": “"+voiceLines[id][which]+"”";const q=$("quote");if(q)q.textContent=lastQuote;
  if(!audioOn||!unlocked||!voices.has(id))return;
  if(voice){voice.pause();voice=null}const a=new Audio("./assets/voices/"+id+"-"+which+".mp3");voice=a;a.play().catch(()=>{});
}
document.addEventListener("pointerdown",()=>{unlocked=true},{once:true});
function pretty(t){return String(Math.floor(t/60)).padStart(2,"0")+":"+String(t%60).padStart(2,"0")}
function panelTab(id){
  document.querySelectorAll(".tab-panel").forEach(p=>p.classList.toggle("active",p.id===id));
  document.querySelectorAll(".tabs button").forEach(b=>b.classList.toggle("active",b.dataset.tab===id));
}
document.querySelectorAll(".tabs button").forEach(b=>b.addEventListener("click",()=>panelTab(b.dataset.tab)));
async function call(expr){
  if(!py||busy)return false;busy=true;
  try{
    if(expr.startsWith("api_reset"))window.DragoTelemetry?.abandon();
    let out=await py.runPythonAsync(expr);state=JSON.parse(out);
    window.DragoTelemetry?.capture(state);render();return true;
  }catch(e){console.error(e);$("instruction").textContent="Erro do motor: "+e.message;return false}finally{busy=false}
}
function point(x,y){return [x*10,(75-y)*10]}
function paint(){
  ctx.clearRect(0,0,1000,750);ctx.lineCap="round";ctx.lineJoin="round";
  for(let [k,points] of Object.entries(state.routes)){
    ctx.beginPath();points.forEach(([x,y],i)=>{let p=point(x,y);if(i)ctx.lineTo(...p);else ctx.moveTo(...p)});
    ctx.strokeStyle="rgba(11,24,28,.62)";ctx.lineWidth=27;ctx.stroke();ctx.strokeStyle="rgba(232,215,162,.60)";ctx.lineWidth=3;ctx.setLineDash([11,9]);ctx.stroke();ctx.setLineDash([]);
    const p=point(...points[0]);ctx.fillStyle="#c5e5e0";ctx.font="bold 17px sans-serif";ctx.fillText(k.toUpperCase(),Math.max(4,p[0]-36),Math.max(22,p[1]-12));
  }
  let active=selected&&getHero(selected);if(active?.slot){let [x,y]=point(active.x,active.y),m=target&&active.moves.find(m=>m.id===target.move);
    ctx.beginPath();ctx.arc(x,y,(m?.range??active.range)*10,0,Math.PI*2);ctx.fillStyle="rgba(78,224,194,.09)";ctx.fill();ctx.lineWidth=2;ctx.strokeStyle="rgba(100,235,212,.55)";ctx.stroke();}
  for(let e of state.events||[]){if(e.kind!=="cast")continue;let [x,y]=point(e.x,e.y);ctx.beginPath();ctx.arc(x,y,25+(state.tick-e.tick)*22,0,Math.PI*2);ctx.strokeStyle="#ffe3a8";ctx.lineWidth=4;ctx.stroke()}
  const [x,y]=point(100,44.6);ctx.fillStyle="#ffe3a8";ctx.font="bold 17px sans-serif";ctx.fillText("BASE",x-65,y-20)
}
function valid(h){const caster=target&&getHero(target.hero);let m=caster?.moves.find(m=>m.id===target.move);return caster&&m&&h&&Math.hypot(caster.x-h.x,caster.y-h.y)<=m.range}
function typeClass(t){return t==="Físico"?"physical":t==="Energia"?"energy":"mystic"}
function typeBadge(t){return '<span class="type-pill '+typeClass(t)+'">'+esc(t)+'</span>'}
function position(e){return 'left:'+e.x+'%;top:'+(100-e.y/75*100)+'%'}
function drawUnits(){
  const old=new Map([...$("units").children].map(e=>[e.dataset.slot,e]));
  for(let slot of state.slots){
    const h=getHero(slot.hero);let b=old.get(slot.id);if(!b){b=document.createElement("button");b.dataset.slot=slot.id;$("units").append(b)}
    b.style.cssText=position(slot)+(h?";--hero-color:"+h.color:"");b.className="slot "+(h?"unit":"free")+(["S7","S8"].includes(slot.id)?" added-pad":"")+(h&&h.immune_remaining?" immune":"")+(h&&h.id===selected?" selected":"")+(h&&jumps.get(h.id)>performance.now()?" jump":"")+(target&&h&&valid(h)?" valid":"")+(!h&&deploy?" deployselect":"");
    b.setAttribute("aria-label",h?h.name+" em "+slot.id:slot.id+" vazio");
    const html=h?pic(h,"sprite")+'<span class="hero-hp"><span style="width:'+100*h.hp/h.hp_max+'%"></span></span>'+(h.ready?'<span class="ready-dot" title="Manobra disponível"></span>':'')+'<span class="unit-tag">'+esc(h.name)+' · '+h.blocked+'/4</span>':slot.id;
    if(b.innerHTML!==html)b.innerHTML=html;
    old.delete(slot.id);
  }for(const b of old.values())b.remove();
}
function drawEnemies(){
  const old=new Map([...$("enemies").children].map(b=>[Number(b.dataset.enemy),b]));
  for(let e of state.enemies){let b=old.get(e.id);if(!b){b=document.createElement("button");b.dataset.enemy=e.id;$("enemies").append(b)}
    b.style.cssText=position(e);b.className="enemy "+typeClass(e.type)+(e.ranged?" ranged":"")+(e.kind==="boss"?" boss":"")+(e.stun>state.tick?" stunned":"")+(target&&valid(e)?" valid":"");
    b.title=e.name+" · "+e.type+" · Nv. "+e.level+" · "+Math.ceil(e.hp)+" PV";b.setAttribute("aria-label",b.title);
    const i=e.sprite||0, pos=((i%4)*100/3)+"% "+(i>=4?"100%":"0%");
    const html='<span class="enemy-art" style="background-position:'+pos+'"></span><span class="ehp"><span style="width:'+100*e.hp/e.hp_max+'%"></span></span><span class="enemy-type"></span>';
    if(b.innerHTML!==html)b.innerHTML=html;old.delete(e.id);
  }for(const b of old.values())b.remove();
}
function combatFX(){
  for(const ev of state.events||[]){
    if(!ev.id||fxSeen.has(ev.id))continue;fxSeen.add(ev.id);
    if(fxSeen.size>1500)fxSeen.delete(fxSeen.values().next().value);
    if(ev.kind==="cast"||ev.kind==="hit"){
      const a=ev.hero??ev.attacker;
      const node=typeof a==="string"?document.querySelector('[data-slot="'+getHero(a)?.slot+'"]'):document.querySelector('[data-enemy="'+a+'"]');
      let sp=node?.querySelector(".sprite,.enemy-art");if(sp){sp.classList.remove("attack-hop");void sp.offsetWidth;sp.classList.add("attack-hop");setTimeout(()=>sp.classList.remove("attack-hop"),440)}
    }
    if(ev.kind==="hit"||ev.kind==="status"){
      let node=document.createElement("span");node.className="combat-pop "+(ev.kind==="status"?"status-pop":(ev.critical?"critical ":"")+(ev.effectiveness>1?"effective":ev.effectiveness<1?"resisted":""));
      node.style.cssText=position(ev);node.textContent=ev.kind==="status"?ev.label:(ev.damage===0?"Bloqueado":"−"+Math.ceil(ev.damage)+(ev.critical?"!":""));$("effects").append(node);setTimeout(()=>node.remove(),850)
    }
    if(ev.kind==="hit"){
      let v=document.createElement("span");v.className="impact-fx "+(ev.effect||"impact");v.style.cssText=position(ev);$("effects").append(v);setTimeout(()=>v.remove(),460);
      if(sfxOn&&unlocked&&performance.now()-(fxAudio.get(ev.effect)||-10000)>180){
        fxAudio.set(ev.effect,performance.now());let a=new Audio("./assets/fx/"+(ev.effect||"impact")+".mp3");a.volume=.33;a.play().catch(()=>{});
      }
    }
  }
}
function roster(){
  $("roster-status").textContent=state.deploy_wait?state.deploy_wait+" s até próxima implantação":"Implantação disponível";
  $("roster").innerHTML=state.heroes.map(h=>{
    let on=h.slot,wait=h.deploy_wait||0;
    return '<button data-deploy="'+h.id+'" class="'+(deploy===h.id?"selected":"")+'" '+(on||wait||state.estado==="DRAFT"?"disabled":"")+'>'+pic(h)+'<b>'+h.name+'</b>'+typeBadge(h.type)+'<small>'+(on?"Em campo":wait?wait+" s":"Disponível")+'</small></button>'
  }).join("");
  $("all-roster").innerHTML=state.heroes.map(h=>'<button data-sheet="'+h.id+'">'+pic(h)+'<b>'+h.name+'</b><small>Nv. '+h.level+'</small></button>').join("");
}
function skillHTML(h,m,auto=false){
  const pct=Math.max(0,100*(1-m.remaining/m.cd)),cls=auto?"automatic":m.available?"ready":m.remaining?"cool":"locked";
  const tip=auto?"Ataque Básico automático":m.desc;
  return '<button class="skill '+cls+" "+typeClass(m.type)+(target?.move===m.id?" active":"")+'" '+(auto?'disabled aria-label="Ataque Básico '+esc(m.name)+'"':'data-move="'+m.id+'" '+(m.available?"":"disabled"))+' title="'+esc(tip+' · '+m.type+' · '+m.cd+' s')+'"><span class="icon" style="--pct:'+pct+'%"><span class="symbol">'+m.icon+'</span></span><small>'+esc(m.name)+'</small><span class="count">'+(auto?"Ataque Básico":m.available?"Pronta":h.immune_remaining?"Premonição":m.remaining+" s")+'</span></button>'
}
function heroPanel(){
  let h=getHero(selected),panel=$("hero-panel");panel.classList.toggle("visible",!!h);
  if(!h){panel.innerHTML="";return}
  const hp=Math.ceil(h.hp),pct=100*hp/h.hp_max,xp=Math.min(100,100*h.xp/h.next);
  panel.innerHTML='<div class="dock-main"><div class="dock-actions"><div class="dock-header"><b>'+esc(h.name)+'</b>'+typeBadge(h.type)+'<small>Nv. '+h.level+'</small><button class="dock-close" aria-label="Fechar painel" data-close-dock>×</button></div><div class="dock-stats"><small>PV '+hp+'/'+h.hp_max+(h.shield?" · Barreira "+Math.round(h.shield):"")+'</small><div class="bar"><span style="width:'+pct+'%"></span></div></div><div class="skills">'+skillHTML(h,h.basic,true)+h.moves.map(m=>skillHTML(h,m)).join("")+h.skills.filter(id=>!h.moves.some(m=>m.id===id)).map(id=>'<button class="skill locked '+typeClass(state.skills[id].type)+'" disabled title="Desbloquear por carta"><span class="icon" style="--pct:0%"><span class="symbol">'+state.skills[id].icon+'</span></span><small>'+esc(state.skills[id].name)+'</small><span class="count">Bloqueada</span></button>').join("")+'</div><div class="dock-passive"><b>'+esc(h.passive_name)+'</b> · '+(h.immune_remaining?'Invulnerável '+h.immune_remaining+' s':h.passive_remaining?'Recarga '+h.passive_remaining+' s':'Ativo / pronto')+'</div></div><button class="portrait-btn dock-portrait" data-sheet="'+h.id+'" aria-label="Abrir ficha de '+h.name+'">'+pic(h)+'<span>Ficha</span></button></div><p class="quip" id="quote">'+esc(lastQuote||"Selecione uma manobra disponível.")+'</p>';
}
function instruction(msg){
  MAP.classList.toggle("targeting",!!target);$("cancel-target").hidden=!target&&!deploy;
  if(msg){$("instruction").textContent=msg;return}
  if(target){let m=getHero(target.hero)?.moves.find(m=>m.id===target.move);$("instruction").innerHTML='<strong>'+esc(m?.name||"Manobra")+'</strong> · '+({enemy:"Toque em um inimigo ao alcance.",ally:"Toque em um herói aliado.",self:"Toque no próprio herói.",area:"Toque na região do mapa."}[m?.target]||"Selecione alvo.");return}
  if(deploy){$("instruction").innerHTML='<strong>'+esc(getHero(deploy).name)+'</strong> · toque em um slot livre.';return}
  $("instruction").innerHTML=state.estado==="PREP"?'<strong>Escolha um herói</strong> e toque em um slot para começar.':state.deploy_wait?'Próxima implantação em <strong>'+state.deploy_wait+' s</strong>. Selecione um herói em combate.':'<strong>Implantação livre.</strong> Escolha um personagem ou use manobras.';
}
function sheetRender(){
  const h=getHero(sheet);if(!h)return;
  const mk=(m,label)=>'<div class="sheet-skill"><b>'+m.icon+' '+esc(m.name)+' · '+label+'</b> '+typeBadge(m.type)+'<br>'+esc(m.desc)+'<br><small>Alvo: '+({enemy:"inimigo",ally:"aliado (inclui si)",self:"si",area:"área"}[m.target])+' · Recarga: '+m.cd+' s · Alcance: '+m.range+' · '+(["heal","shield","buff"].includes(m.kind)?"Valor base":"Potência base")+': '+m.power+(m.radius?" · Raio: "+m.radius:"")+(m.duration?" · Duração: "+m.duration+" s":"")+'</small></div>';
  const details=mk(h.basic,"Ataque Básico automático · Nv. "+h.basic.level)+h.moves.map(m=>mk(m,"Manual · Nv. "+m.level)).join("")+h.skills.filter(id=>!h.moves.some(m=>m.id===id)).map(id=>mk({...state.skills[id],cd:Math.max(1,Math.ceil(state.skills[id].cd*100/h.speed))},"Bloqueada")).join("");
  $("sheet").innerHTML='<div class="selected-card"><div>'+pic(h)+'</div><div><h2>'+h.name+'</h2><div class="role">'+h.role+' · Nv. '+h.level+' '+typeBadge(h.type)+'</div><p><b>Postura: '+h.posture+'</b><br>'+esc(h.posture_desc)+'</p></div></div><div class="sheet-stats">'+[["PV",Math.ceil(h.hp)+"/"+h.hp_max],["Nível",h.level],["Impacto",h.impact],["Armadura",h.armor],["Poder",h.power],["Escudo",h.ward],["Velocidade",h.speed],["EXP",h.xp+"/"+h.next],["Bloqueio",h.blocked+"/4"],["Barreira temporária",h.shield],["Retorno",h.slot?"Em campo":h.deploy_wait+" s"]].map(([k,v])=>'<div><b>'+v+'</b><small>'+k+'</small></div>').join("")+'</div><h3>Aprimoramento · '+esc(h.passive_name)+'</h3><p>'+esc(h.passive_desc)+'</p><h3>Manobras</h3>'+details+'<h3>Evolução</h3><p class="notice">Nv. 5–9: ao subir ganha +5 PV, +2 Impacto e Poder, +1 Armadura e Escudo, +3 Velocidade, além da carta. Aprimorar uma manobra aumenta a potência em 24% por grau. Recarga = teto(recarga base × 100 / Velocidade).</p><p class="notice">Físico vence Místico, Místico vence Energia, Energia vence Físico. Tipo igual ao atacante: ×1,25. Eficácia: ×1,5 ou ×0,5. Ataque Físico usa Impacto/Armadura; outros usam Poder/Escudo.</p>'
}
function showSheet(id){sheet=id;target=null;sheetRender();$("sheet-modal").classList.add("open")}
function drafts(){
  let active=state.estado==="DRAFT";$("draft-modal").classList.toggle("open",active&&!sheet);
  if(!active)return;
  const h=getHero(state.draft_hero);$("draft-title").textContent=h.name+" · Postura "+h.posture;
  $("draft-cards").innerHTML=state.draft.map((c,i)=>{
    let s=state.skills[c.man_id],title=s?s.name:c.man_id==="power"?"Aumento de ataque":"Vitalidade";
    let desc=s?s.desc:c.man_id==="power"?"+5 Impacto e Poder adicionais":"+12 PV máximos, cura 12 PV e +2 Armadura/Escudo";
    if(s&&c.kind==="melhoria")desc="+24% potência por nível; +1 s nos efeitos de duração.";
    return '<button class="draft-card" data-card="'+i+'"><small>'+(c.kind==="nova"?"NOVA MANOBRA":"APRIMORAMENTO")+'</small><b>'+(s?.icon||"✦")+' '+esc(title)+'</b><p>'+esc(desc)+'</p></button>'
  }).join("")
}
function readyEvents(){
  for(let h of state.heroes){let ready=h.ready,prev=readyOld.get(h.id)||false;
    if(ready&&!prev&&h.slot){jumps.set(h.id,performance.now()+750);say(h.id,1)}
    readyOld.set(h.id,ready)
  }
}
function render(){
  if(!state)return;readyEvents();
  $("life").textContent=state.vidas;$("wave").textContent=state.wave+"/5";$("clock").textContent=pretty(state.tick);$("deploy-time").textContent=state.deploy_wait?state.deploy_wait+"s":"Livre";$("kills").textContent=state.kills+" abatidos · "+state.escapes+" fugas";
  if(target){let h=getHero(target.hero);if(!h?.slot||!h.moves.some(m=>m.id===target.move&&m.available))target=null}
  if(deploy&&getHero(deploy)?.slot)deploy=null;
  paint();drawUnits();drawEnemies();combatFX();roster();heroPanel();instruction();drafts();
  $("log").innerHTML=state.logs.slice(-8).reverse().map(l=>'<div>'+esc(l)+'</div>').join("");
  $("roster-details").innerHTML=state.heroes.map(h=>'<div class="sheet-skill"><b>'+h.name+' — '+h.role+'</b><br><small>PV '+h.hp_max+' · Impacto '+h.impact+' · Armadura '+h.armor+' · Poder '+h.power+' · Escudo '+h.ward+' · Velocidade '+h.speed+' · Alcance '+h.range+' · Postura '+h.posture+'</small><br>'+esc(h.posture_desc)+'</div>').join("");
  if(state.estado==="VITORIA"||state.estado==="DERROTA"){if(!ended){ended=true;$("end-modal").classList.add("open");$("end-title").textContent=state.estado==="VITORIA"?"Vitória":"Derrota";$("end-result").textContent="Vidas: "+state.vidas+"/20 · Tempo: "+pretty(state.tick)+" · Inimigos abatidos: "+state.kills}}
}
async function castTo(t){
  if(!target||busy)return;
  let h=getHero(target.hero),m=h?.moves.find(x=>x.id===target.move);if(!m)return;
  const q=typeof t==="string"?getHero(t):typeof t==="number"?state.enemies.find(e=>e.id===t):{x:t[0],y:t[1]};
  if(m.target!=="self"&&(!q||!valid(q))){instruction("Alvo fora do alcance. Escolha outro.");return}
  const old=m.remaining;let expr="api_cast("+JSON.stringify(target.hero)+","+JSON.stringify(target.move)+","+JSON.stringify(t)+")";
  await call(expr);if(getHero(h.id)?.moves.find(x=>x.id===m.id)?.remaining>old){target=null;render()}
}
MAP.addEventListener("click",async ev=>{
  if(!state||busy||sheet||state.estado!=="EM_ONDA"&&state.estado!=="PREP")return;
  let s=ev.target.closest("[data-slot]"),en=ev.target.closest("[data-enemy]");
  if(target){
    let m=getHero(target.hero)?.moves.find(x=>x.id===target.move);
    if(m?.target==="enemy"&&en)return castTo(Number(en.dataset.enemy));
    if((m?.target==="ally"||m?.target==="self")&&s){let h=getHero(getSlot(s.dataset.slot)?.hero);if(h&&(m.target!=="self"||h.id===target.hero))return castTo(h.id);}
    if(m?.target==="area"){let r=MAP.getBoundingClientRect();return castTo([+(100*(ev.clientX-r.left)/r.width).toFixed(2),+(75*(1-(ev.clientY-r.top)/r.height)).toFixed(2)])}
    instruction("Selecione o tipo de alvo indicado.");return
  }
  if(s){let slot=getSlot(s.dataset.slot);
    if(slot.hero){selected=slot.hero;deploy=null;say(selected,0);render()}
    else if(deploy){let id=deploy;await call("api_deploy("+JSON.stringify(id)+","+JSON.stringify(slot.id)+")");if(getHero(id)?.slot){selected=id;deploy=null;say(id,0);render()}else instruction("Implantação indisponível neste momento.")}
    else instruction("Escolha um personagem no elenco antes de tocar no slot.")
  }
});
document.addEventListener("click",ev=>{
  const p=ev.target.closest("[data-deploy]");if(p&&!p.disabled&&state){deploy=p.dataset.deploy;selected=null;target=null;render();return}
  if(ev.target.closest("[data-close-dock]")){selected=null;target=null;render();return}
  const b=ev.target.closest("[data-sheet]");if(b&&state){showSheet(b.dataset.sheet);return}
  const m=ev.target.closest("[data-move]");if(m&&!m.disabled&&state&&selected){target={hero:selected,move:m.dataset.move};deploy=null;render();return}
  const d=ev.target.closest("[data-card]");if(d&&!busy){void call("api_choose("+Number(d.dataset.card)+")")}
});
$("cancel-target").onclick=()=>{target=null;deploy=null;render()};
$("close-sheet").onclick=()=>{sheet=null;$("sheet-modal").classList.remove("open");render()};
async function reset(){if(busy)return;sheet=null;target=null;selected=null;deploy=null;ended=false;readyOld.clear();jumps.clear();fxSeen.clear();$("end-modal").classList.remove("open");$("sheet-modal").classList.remove("open");let v=Number($("seed").value);if(!Number.isSafeInteger(v))v=42;await call("api_reset("+v+")");panelTab("tab-mapa")}
$("reset").onclick=reset;$("end-restart").onclick=reset;
$("end-balance").onclick=()=>{$("end-modal").classList.remove("open");document.querySelector('[data-tab="tab-drago"]').click()};
$("audio-toggle").onclick=()=>{audioOn=!audioOn;$("audio-toggle").textContent="Vozes: "+(audioOn?"ON":"OFF");if(!audioOn&&voice)voice.pause()};
$("sfx-toggle").onclick=()=>{sfxOn=!sfxOn;$("sfx-toggle").textContent="Efeitos: "+(sfxOn?"ON":"OFF")};
async function boot(){try{py=await loadPyodide();await py.runPythonAsync($("game-engine").textContent);await window.DragoTelemetry?.ready;await call("api_state()");$("loading").hidden=true;setInterval(()=>{if(state?.estado==="EM_ONDA"&&!sheet&&!busy)void call("api_tick()")},1000)}catch(e){$("loading").textContent="Falha ao carregar: "+e.message;console.error(e)}}
boot();
})();
