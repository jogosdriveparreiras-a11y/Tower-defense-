import { put, list, get } from "@vercel/blob";
import { sanitizeRecord } from "../lib/drago-record.js";
import { summarizeVersions } from "../lib/drago-metrics.js";
import { RELEASES } from "../lib/drago-version.js";

const PREFIX="drago/v1/";
const ALLOWED=new Set(["https://jogosdriveparreiras-a11y.github.io","https://frostguard-td.vercel.app"]);
const MAX_RUNS=2000; // explicit operational cap; never silently present a partial corpus as complete.
const PATH_RE=/^drago\/v1\/([a-f0-9-]{36})\/([0-9]{7})\.json$/;
const pathFor=r=>PREFIX+r.id+"/"+String(r.revision).padStart(7,"0")+".json";
function header(req,name){return req.headers?.[name.toLowerCase()]}
export default async function handler(req,res){
  const origin=header(req,"origin");
  res.setHeader("Vary","Origin");
  res.setHeader("Cache-Control","no-store");
  if(origin&&ALLOWED.has(origin)){
    res.setHeader("Access-Control-Allow-Origin",origin);
    res.setHeader("Access-Control-Allow-Methods","GET, POST, OPTIONS");
    res.setHeader("Access-Control-Allow-Headers","Content-Type");
  }else if(origin){return res.status(403).json({error:"Origem não autorizada"})}
  if(req.method==="OPTIONS")return res.status(204).end();
  try {
    if(req.method==="POST"){
      if(!origin||!ALLOWED.has(origin))return res.status(403).json({error:"Origem não autorizada"});
      if(Number(header(req,"content-length")||0)>600000)return res.status(413).json({error:"Registro excede limite"});
      let input=req.body;
      if(Buffer.isBuffer(input))input=input.toString("utf8");
      if(typeof input==="string"){if(input.length>600000)return res.status(413).json({error:"Registro excede limite"});try{input=JSON.parse(input)}catch{return res.status(400).json({error:"JSON inválido"})}}
      if(JSON.stringify(input??null).length>600000)return res.status(413).json({error:"Registro excede limite"});
      let record;
      try{record=sanitizeRecord(input)}catch(err){return res.status(400).json({error:err.message})}
      // Every checkpoint has its own deterministic key. Late/offline retries cannot overwrite the latest revision.
      await put(pathFor(record),JSON.stringify(record),{access:"private",contentType:"application/json",allowOverwrite:true,addRandomSuffix:false,cacheControlMaxAge:60});
      return res.status(200).json({ok:true,revision:record.revision});
    }
    if(req.method!=="GET")return res.status(405).json({error:"Método inválido"});
    // Only summary data are returned publicly; no player/run identifier, raw trajectories or seeds.
    let cursor,latest=new Map(), snapshots=0;
    do{
      const page=await list({prefix:PREFIX,limit:1000,cursor});
      for(const b of page.blobs){
        const m=b.pathname.match(PATH_RE);
        if(!m)continue;
        snapshots++;
        const prev=latest.get(m[1]);
        const revision=Number(m[2]);
        if(!prev||revision>prev.revision)latest.set(m[1],{revision,pathname:b.pathname,uploadedAt:b.uploadedAt});
      }
      cursor=page.hasMore?page.cursor:undefined;
    }while(cursor);
    const totals=latest.size;
    if(totals>MAX_RUNS)return res.status(503).json({error:"Corpus excede capacidade da consulta síncrona; registros permanecem armazenados",total:totals});
    const blobs=[...latest.values()];
    const records=[];
    // Concurrency bounded; never omit failed reads silently.
    for(let i=0;i<blobs.length;i+=16){
      const batch=await Promise.all(blobs.slice(i,i+16).map(async b=>{
        const f=await get(b.pathname,{access:"private",useCache:false});
        if(!f||f.statusCode!==200||!f.stream)throw Error("Falha na leitura de checkpoint");
        return sanitizeRecord(JSON.parse(await new Response(f.stream).text()));
      }));
      records.push(...batch);
    }
    return res.status(200).json({source:"global",total:totals,snapshots,versions:summarizeVersions(records,RELEASES)});
  }catch(err){
    console.error("DRAGO storage failure",err?.name);
    return res.status(503).json({error:"Armazenamento temporariamente indisponível"});
  }
}
