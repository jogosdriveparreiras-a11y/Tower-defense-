import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { createHash } from "node:crypto";
import { engineHash } from "../scripts/engine-identity.mjs";
import { RELEASES, CURRENT_RELEASE } from "../lib/drago-version.js";
const html=readFileSync("index.html","utf8"), duplicate=readFileSync("frost.html","utf8");
if(html!==duplicate)throw Error("index.html e frost.html legados devem permanecer idênticos");
const actual=html.split('<script type="text/python" id="game-engine">')[1].split("</script>")[0];
if(actual!=="\n"+readFileSync("game/engine.py","utf8"))throw Error("Legado Python inconsistente");
const activeHtml=CURRENT_RELEASE.engine==="godot"?readFileSync("web/index.html","utf8"):html;
if(!activeHtml.includes('name="frostguard-version" content="'+CURRENT_RELEASE.version+'"')||!activeHtml.includes('drago-client.js?v='+CURRENT_RELEASE.version))throw Error("HTML não corresponde à versão atual (meta + cache bust)");
const hash=engineHash(CURRENT_RELEASE);
if(hash!==CURRENT_RELEASE.engineHash)throw Error("Novo código do motor: acrescentar release com versão, nota, data, protocolo e engineHash "+hash);
if(CURRENT_RELEASE.engine==="godot"){
  if(!readFileSync("godot/ui/main.gd","utf8").includes('const RELEASE="'+CURRENT_RELEASE.version+'"'))throw Error("Versão da cena Godot inconsistente");
  const legacy=RELEASES.find(r=>r.version==="2.2.1");
  if(createHash("sha256").update(actual).digest("hex")!==legacy.engineHash)throw Error("Motor legado 2.2.1 alterado");
}
for(const [i,release] of RELEASES.entries()){
  if(!release.benchmarkReference)continue;
  const reference=RELEASES.slice(0,i).find(r=>r.version===release.benchmarkReference);
  if(!reference||reference.benchmarkReference||reference.engineHash!==release.engineHash||reference.protocol!==release.protocol||reference.suite!==release.suite)
    throw Error("Referência sintética incompatível: "+release.version);
}
const before=process.argv[2];
if(before&&!/^0+$/.test(before)){
  const changed=execFileSync("git",["diff","--name-only",before,"HEAD"],{encoding:"utf8"}).trim().split("\n");
  let old;
  try {
    const oldSrc=execFileSync("git",["show",before+":lib/drago-version.js"],{encoding:"utf8"});
    const b=Buffer.from(oldSrc).toString("base64");
    old=(await import("data:text/javascript;base64,"+b)).RELEASES;
  }catch{old=null}
  if(old){
    if(JSON.stringify(RELEASES.slice(0,old.length))!==JSON.stringify(old))throw Error("Histórico de releases é imutável; anexar release em vez de editar os anteriores");
    const gameplay=changed.some(p=>p==="index.html"||p==="frost.html"||p==="mapa1.jpg"||p==="drago-client.js"||p==="lib/drago-metrics.js"||p==="lib/drago-record.js"||p==="api/drago.js"||p.startsWith("godot/")||p.startsWith("web/")||p.startsWith("game/")||p.startsWith("assets/")||p.startsWith("scripts/simulate")||p.startsWith("scripts/benchmark-"));
    if(gameplay&&RELEASES.length<=old.length)throw Error("Alteração no jogo ou na telemetria sem nova versão/observação.");
    const rulesChanged=changed.some(p=>p.startsWith("godot/core/")||p.startsWith("godot/tools/benchmark")||p==="lib/drago-metrics.js"||p==="lib/drago-record.js"||p.startsWith("scripts/simulate")||p.startsWith("scripts/benchmark-"));
    if(rulesChanged&&CURRENT_RELEASE.benchmarkReference)throw Error("Alteração de regras/medição/políticas exige benchmark próprio.");
  }
}
if(new Set(RELEASES.map(r=>r.version)).size!==RELEASES.length||RELEASES.some(r=>!r.note||!r.engineHash||!r.protocol||!r.date))throw Error("Manifesto de releases incompleto");
console.log("Release DRAGO validada:",CURRENT_RELEASE.version,hash);
