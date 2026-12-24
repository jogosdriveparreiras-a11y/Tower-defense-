import { execFileSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { createHash } from "node:crypto";
import { RELEASES, CURRENT_RELEASE } from "../lib/drago-version.js";
const html=readFileSync("index.html","utf8"), duplicate=readFileSync("frost.html","utf8");
if(!html.includes('name="frostguard-version" content="'+CURRENT_RELEASE.version+'"')||!html.includes('drago-client.js?v='+CURRENT_RELEASE.version))throw Error("HTML não corresponde à versão atual (meta + cache bust)");
if(html!==duplicate)throw Error("index.html e frost.html devem permanecer idênticos");
const actual=html.split('<script type="text/python" id="game-engine">')[1].split("</script>")[0];
if(CURRENT_RELEASE.protocol==="drago-gakko-2"&&actual!=="\n"+readFileSync("game/engine.py","utf8"))throw Error("Regenerar HTML: python3 game/build_html.py");
const hash=createHash("sha256").update(actual).digest("hex");
if(hash!==CURRENT_RELEASE.engineHash)throw Error("Novo código do motor: acrescentar release com versão, nota, data, protocolo e engineHash "+hash);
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
    const gameplay=changed.some(p=>p==="index.html"||p==="frost.html"||p==="mapa1.jpg"||p==="drago-client.js"||p==="lib/drago-metrics.js"||p==="lib/drago-record.js"||p==="api/drago.js"||p.startsWith("game/")||p.startsWith("assets/")||p.startsWith("scripts/simulate")||p.startsWith("scripts/benchmark-"));
    if(gameplay&&RELEASES.length<=old.length)throw Error("Alteração no jogo ou na telemetria sem nova versão/observação.");
  }
}
if(new Set(RELEASES.map(r=>r.version)).size!==RELEASES.length||RELEASES.some(r=>!r.note||!r.engineHash||!r.protocol||!r.date))throw Error("Manifesto de releases incompleto");
console.log("Release DRAGO validada:",CURRENT_RELEASE.version,hash);
