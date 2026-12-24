import { spawnSync } from "node:child_process";
import { mkdtempSync,readFileSync,writeFileSync,mkdirSync,rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { createHash } from "node:crypto";
import { gzipSync } from "node:zlib";
import { RELEASES,CURRENT_RELEASE } from "../lib/drago-version.js";
import { buildSummary,SUITE } from "./benchmark-data.mjs";
const local=process.argv.includes("--local");
const count=local?Number(process.env.BENCH_SEED_COUNT||100):100;
const out=process.env.BENCH_OUT||"benchmarks";
const engine=readFileSync("index.html","utf8").split('<script type="text/python" id="game-engine">')[1].split("</script>")[0];
const hash=createHash("sha256").update(engine).digest("hex");
const suiteHash=createHash("sha256").update(readFileSync("scripts/simulate.py")).update(readFileSync("scripts/benchmark-data.mjs")).digest("hex");
if(hash!==CURRENT_RELEASE.engineHash)throw Error("Manifesto DRAGO desatualizado");
const blob=local?null:await import("@vercel/blob");
const root="drago/lab/"+SUITE+"/";
const tmp=mkdtempSync(join(tmpdir(),"frost-bench-"));
if(local)mkdirSync(out,{recursive:true});
try{
  // First release and current release share the exact same combat engine. For past
  // releases with a different hash, require their archived result; never repurpose this engine.
  // Always calculate the current version on a new release and persist BEFORE publication.
  for(const release of RELEASES){
    const prefix=root+release.version+"/";
    if(blob){
      const existing=await blob.get(prefix+"summary.json",{access:"private",useCache:false});
      if(existing?.statusCode===200){
        const summary=JSON.parse(await new Response(existing.stream).text());
        if(summary.engineHash!==release.engineHash||summary.suite!==SUITE||summary.total!==800||summary.suiteHash!==suiteHash)throw Error("Arquivo existente incompatível: "+release.version);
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
    const proc=spawnSync("python3",["scripts/simulate.py","--version",release.version,"--hash",release.engineHash,"--count",String(count),"--out",path],{stdio:"inherit"});
    if(proc.error||proc.status!==0)throw Error("Simulação falhou: "+release.version);
    const raw=readFileSync(path), compressed=gzipSync(raw,{level:9});
    const summary={...buildSummary(raw.toString("utf8"),release,count),suiteHash,rawSha256:createHash("sha256").update(raw).digest("hex")};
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
