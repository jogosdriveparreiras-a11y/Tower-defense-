import { put, list, get } from "@vercel/blob";
import { Readable } from "node:stream";
import { sanitizeRecord } from "../lib/drago-record.js";
import { summarizeVersions } from "../lib/drago-metrics.js";
import { RELEASES } from "../lib/drago-version.js";

const HUMAN_PREFIX="drago/v1/", QA_PREFIX="drago/qa/v1/", LAB_PREFIX="drago/lab/";
const ALLOWED=new Set(["https://jogosdriveparreiras-a11y.github.io","https://frostguard-td.vercel.app","https://gakko-chikara-td.vercel.app"]);
const MAX_RUNS=2000;
const MAX_BODY=600000;
const PATH_RE=/^([a-f0-9-]{36})\/([0-9]{7})\.json$/;
const pathFor=r=>(r.source==="qa"?QA_PREFIX:HUMAN_PREFIX)+r.id+"/"+String(r.revision).padStart(7,"0")+".json";
function header(req,name){return req.headers?.[name.toLowerCase()]}
async function bodyOf(req){
  let input=req.body;
  if(input===undefined||input===null){
    const chunks=[];let length=0;
    for await(const chunk of req){length+=Buffer.byteLength(chunk);if(length>MAX_BODY)throw Error("Registro excede limite");chunks.push(Buffer.from(chunk))}
    input=Buffer.concat(chunks);
  }
  if(Buffer.isBuffer(input))input=input.toString("utf8");
  if(typeof input==="string"){
    if(Buffer.byteLength(input)>MAX_BODY)throw Error("Registro excede limite");
    try{input=JSON.parse(input)}catch{throw Error("JSON inválido")}
  }
  if(Buffer.byteLength(JSON.stringify(input??null))>MAX_BODY)throw Error("Registro excede limite");
  return input;
}
async function latestByRun(prefix){
  let cursor,latest=new Map(),snapshots=0;
  do{
    const page=await list({prefix,limit:1000,cursor});
    for(const b of page.blobs){
      const m=b.pathname.slice(prefix.length).match(PATH_RE);
      if(!m)continue;
      snapshots++;const revision=Number(m[2]),prev=latest.get(m[1]);
      if(!prev||revision>prev.revision)latest.set(m[1],{revision,pathname:b.pathname});
    }
    cursor=page.hasMore?page.cursor:undefined;
  }while(cursor);
  return {latest,snapshots};
}
async function readJSON(path){
  const f=await get(path,{access:"private",useCache:false});
  if(!f||f.statusCode!==200||!f.stream)return null;
  return JSON.parse(await new Response(f.stream).text());
}
async function labSummaries(){
  const values=await Promise.all(RELEASES.filter(release=>!release.benchmarkReference).map(async release=>{
    const suite=release.suite||"frost-bench-v1";
    const r=await readJSON(LAB_PREFIX+suite+"/"+release.version+"/summary.json");
    if(!r)return null;
    if(r.engineHash!==release.engineHash||r.source!=="synthetic"||r.suite!==suite)throw Error("Arquivo de simulação incompatível");
    return r;
  }));
  return values.filter(Boolean);
}
export default async function handler(req,res){
  const origin=header(req,"origin");
  res.setHeader("Vary","Origin");res.setHeader("Cache-Control","no-store");
  if(origin&&ALLOWED.has(origin)){
    res.setHeader("Access-Control-Allow-Origin",origin);
    res.setHeader("Access-Control-Allow-Methods","GET, POST, OPTIONS");
    res.setHeader("Access-Control-Allow-Headers","Content-Type");
  }else if(origin){return res.status(403).json({error:"Origem não autorizada"})}
  if(req.method==="OPTIONS")return res.status(204).end();
  try{
    if(req.method==="POST"){
      if(!origin||!ALLOWED.has(origin))return res.status(403).json({error:"Origem não autorizada"});
      if(Number(header(req,"content-length")||0)>MAX_BODY)return res.status(413).json({error:"Registro excede limite"});
      let input,record;
      try{input=await bodyOf(req);record=sanitizeRecord(input)}catch(err){
        console.warn("DRAGO invalid checkpoint:",err.message);
        return res.status(err.message==="Registro excede limite"?413:400).json({error:err.message});
      }
      if(record.source==="synthetic")return res.status(403).json({error:"Simulações só são aceitas pelo processo de build"});
      // Immutable checkpoint identity; overwrite only its deterministic revision path, so a late
      // retry cannot erase a later revision. Blob is private.
      await put(pathFor(record),JSON.stringify(record),{access:"private",contentType:"application/json",allowOverwrite:true,addRandomSuffix:false,cacheControlMaxAge:60});
      console.info("DRAGO checkpoint stored",record.source,record.version,record.outcome);
      return res.status(200).json({ok:true,revision:record.revision,source:record.source});
    }
    if(req.method!=="GET")return res.status(405).json({error:"Método inválido"});
    // The benchmark records are non-personal; raw download is allowed only for known versions.
    const archive=req.query?.archive;
    if(typeof archive==="string"){
      const release=RELEASES.find(r=>r.version===archive);
      if(!release)return res.status(404).json({error:"Versão desconhecida"});
      if(release.benchmarkReference)return res.status(404).json({error:"Release visual sem simulação própria",benchmarkReference:release.benchmarkReference});
      const f=await get(LAB_PREFIX+(release.suite||"frost-bench-v1")+"/"+archive+"/runs.jsonl.gz",{access:"private",useCache:false});
      if(!f||f.statusCode!==200||!f.stream)return res.status(404).json({error:"Arquivo ainda indisponível"});
      res.setHeader("Content-Type","application/gzip");
      res.setHeader("Content-Disposition",'attachment; filename="gakko-chikara-'+archive+'-simulacoes.jsonl.gz"');
      return Readable.fromWeb(f.stream).pipe(res);
    }
    const [human,qa,lab]=await Promise.all([latestByRun(HUMAN_PREFIX),latestByRun(QA_PREFIX),labSummaries()]);
    const totals=human.latest.size;
    if(totals>MAX_RUNS)return res.status(503).json({error:"Corpus humano excede capacidade da consulta síncrona; registros permanecem armazenados",total:totals,lab});
    const blobs=[...human.latest.values()],records=[];
    for(let i=0;i<blobs.length;i+=16){
      const batch=await Promise.all(blobs.slice(i,i+16).map(async b=>{
        const raw=await readJSON(b.pathname);
        if(!raw)throw Error("Falha na leitura de checkpoint");
        return sanitizeRecord(raw);
      }));
      records.push(...batch);
    }
    return res.status(200).json({source:"global",total:totals,snapshots:human.snapshots,qaTotal:qa.latest.size,qaSnapshots:qa.snapshots,versions:summarizeVersions(records,RELEASES),lab});
  }catch(err){
    console.error("DRAGO storage failure",err?.name,err?.message?.slice(0,150));
    return res.status(503).json({error:"Armazenamento temporariamente indisponível",detail:err?.name||"Error"});
  }
}
