import { spawnSync } from "node:child_process";
import { mkdtempSync,readFileSync,writeFileSync,mkdirSync,rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { createHash } from "node:crypto";
import { gzipSync } from "node:zlib";
import { engineHash } from "./engine-identity.mjs";
import { RELEASES,CURRENT_RELEASE } from "../lib/drago-version.js";
import { buildSummary as frostSummary,SUITE as FROST } from "./benchmark-data.mjs";
import { buildSummary as gakkoSummary,SUITE as GAKKO } from "./benchmark-gakko.mjs";
import { buildSummary as realtimeSummary,SUITE as REALTIME } from "./benchmark-realtime.mjs";
import { buildSummary as initiativeSummary,SUITE as INITIATIVE } from "./benchmark-initiative.mjs";
import { buildSummary as resourcesSummary,SUITE as RESOURCES } from "./benchmark-resources.mjs";
import { buildSummary as stressSummary,SUITE as STRESS } from "./benchmark-stress.mjs";
import { buildSummary as defenseSummary,SUITE as DEFENSE } from "./benchmark-defense.mjs";
const local=process.argv.includes("--local");
const count=local?Number(process.env.BENCH_SEED_COUNT||100):100;
const out=process.env.BENCH_OUT||"benchmarks";
const hash=engineHash(CURRENT_RELEASE);
const suites={ [FROST]:{script:"scripts/simulate.py",summary:"scripts/benchmark-data.mjs",build:frostSummary},[GAKKO]:{script:"scripts/simulate-gakko.py",summary:"scripts/benchmark-gakko.mjs",build:gakkoSummary},[REALTIME]:{script:"scripts/simulate-godot-realtime.py",summary:"scripts/benchmark-realtime.mjs",build:realtimeSummary},[INITIATIVE]:{script:"scripts/simulate-godot-initiative.py",summary:"scripts/benchmark-initiative.mjs",build:initiativeSummary},[RESOURCES]:{script:"scripts/simulate-godot-resources.py",summary:"scripts/benchmark-resources.mjs",build:resourcesSummary},[STRESS]:{script:"scripts/simulate-godot-stress.py",summary:"scripts/benchmark-stress.mjs",build:stressSummary},[DEFENSE]:{script:"scripts/simulate-godot-defense.py",summary:"scripts/benchmark-defense.mjs",build:defenseSummary}};
if(hash!==CURRENT_RELEASE.engineHash)throw Error("Manifesto DRAGO desatualizado");
const blob=local?null:await import("@vercel/blob");

const tmp=mkdtempSync(join(tmpdir(),"frost-bench-"));
if(local)mkdirSync(out,{recursive:true});
try{
  // First release and current release share the exact same combat engine. For past
  // releases with a different hash, require their archived result; never repurpose this engine.
  // Visual releases have no synthetic sample. Only releases requiring their own benchmark are archived.
  for(const release of RELEASES){
    if(release.benchmarkReference){console.log(`Benchmark dispensado: ${release.version} (referência ${release.benchmarkReference}; sem novas partidas)`);continue;}
    if(local&&release.version!==CURRENT_RELEASE.version)continue;
    const suite=release.suite||FROST;
    const original=suites[suite];if(!original)throw Error("Suite não reconhecida: "+suite);
    const selected=release.engine==="godot"&&suite===GAKKO?{...original,script:"scripts/simulate-godot.py"}:original;
    const suiteDigest=createHash("sha256").update(readFileSync(selected.script)).update(readFileSync(selected.summary));
    if(release.engine==="godot")suiteDigest.update(readFileSync(suite===DEFENSE?"godot/tools/benchmark_defense.gd":suite===STRESS?"godot/tools/benchmark_stress.gd":suite===RESOURCES?"godot/tools/benchmark_resources.gd":suite===INITIATIVE?"godot/tools/benchmark_initiative.gd":suite===REALTIME?"godot/tools/benchmark_realtime.gd":"godot/tools/benchmark.gd"));
    if(suite===REALTIME||suite===INITIATIVE||suite===RESOURCES||suite===STRESS||suite===DEFENSE)suiteDigest.update(readFileSync("scripts/benchmark-gakko.mjs"));
    const suiteHash=suiteDigest.digest("hex");
    const prefix="drago/lab/"+suite+"/"+release.version+"/";
    if(blob){
      const existing=await blob.get(prefix+"summary.json",{access:"private",useCache:false});
      if(existing?.statusCode===200){
        const summary=JSON.parse(await new Response(existing.stream).text());
        if(summary.engineHash!==release.engineHash||summary.suite!==suite||summary.total!==800||summary.suiteHash!==suiteHash)throw Error("Arquivo existente incompatível: "+release.version);
        const raw=(await blob.list({prefix:prefix+"runs.jsonl.gz",limit:1})).blobs.find(b=>b.pathname===prefix+"runs.jsonl.gz");
        if(raw){console.log("Benchmark preservado: "+release.version+" ("+summary.total+" runs)");continue}
      }
    }
    if(release.engineHash!==hash){
      if(release.version===CURRENT_RELEASE.version)throw Error("Current engine hash mismatch");
      if(!local)throw Error("Histórico sintético ausente de "+release.version+"; recuperar motor original antes do deploy.");
      continue;
    }
    const path=join(tmp,release.version+".jsonl");
    const proc=spawnSync("python3",[selected.script,"--version",release.version,"--hash",release.engineHash,"--count",String(count),"--out",path],{stdio:"inherit"});
    if(proc.error||proc.status!==0)throw Error("Simulação falhou: "+release.version);
    const raw=readFileSync(path), compressed=gzipSync(raw,{level:9});
    const summary={...selected.build(raw.toString("utf8"),release,count),suiteHash,rawSha256:createHash("sha256").update(raw).digest("hex")};
    const result=JSON.stringify(summary);
    if(local){
      writeFileSync(join(out,release.version+".summary.json"),result);
      writeFileSync(join(out,release.version+".runs.jsonl.gz"),compressed);
    }else{
      await blob.put(prefix+"runs.jsonl.gz",compressed,{access:"private",contentType:"application/gzip",allowOverwrite:true,addRandomSuffix:false});
      // Manifest written last; an interrupted publish does not look complete.
      await blob.put(prefix+"summary.json",result,{access:"private",contentType:"application/json",allowOverwrite:true,addRandomSuffix:false});
    }
    console.log("Benchmark "+release.version+": "+summary.total+" runs, "+summary.counts.success+" vitórias, "+summary.counts.failure+" derrotas, "+summary.counts.incomplete+" censuradas; "+(local?"arquivado localmente":"persistido na Vercel Blob"));
  }
}finally{rmSync(tmp,{recursive:true,force:true})}
