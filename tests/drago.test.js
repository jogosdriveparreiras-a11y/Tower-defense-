import test from "node:test";
import assert from "node:assert/strict";
import { trajectory, summarizeVersions,sampleSD,quantile } from "../lib/drago-metrics.js";
import { sanitizeRecord } from "../lib/drago-record.js";
import { RELEASES } from "../lib/drago-version.js";
const record=(a,outcome="success",more={})=>({version:RELEASES[0].version,protocol:RELEASES[0].protocol,
  trace:a.map((v,i)=>[i,20,Math.max(v,0),Math.max(-v,0),v]),tick:a.length-1,outcome,
  truncated:false,strategy:"kael",firstOfferNew:0,...more});
test("U omits neutral and P interrupts neutral; momentum weighted; decisive movement",()=>{
  let r=trajectory(record([.2,.2,0,-.2,.3]));
  assert.equal(r.U,2/3);
  assert.equal(r.P,.5);
  assert.equal(r.M,0);
  assert.equal(r.MD,1);
  assert.equal(r.R,1);
  assert.equal(r.Co,1);
});
test("Drama threshold a priori and correction partial",()=>{
  let a=trajectory(record([0,-.4,-.1,-.2],"failure"));
  assert.ok(Math.abs(a.Co-.75)<1e-9);
  assert.equal(a.Dr,null);
  assert.equal(trajectory(record([-.25,.4])).Dr,1);
  assert.equal(trajectory(record([-.24,.4])).Dr,0);
});
test("null when unsupported; separate versions and no artificial zeros",()=>{
  const results=summarizeVersions([],RELEASES);
  assert.equal(results[0].total,0);
  assert.ok(results[0].dimensions.every(d=>d.value===null));
  assert.equal(trajectory(record([0,0])).U,null);
  assert.equal(trajectory(record([0,0])).P,0);
  assert.equal(trajectory(record([0,0])).M,null);
});
test("sample SD and quantiles",()=>{
  assert.ok(Math.abs(sampleSD([0,1])-Math.SQRT1_2)<1e-8);
  assert.equal(quantile([1,2,3,4],.25),1.75);
});
test("decisive advantage needs support and tail",()=>{
  let a=Array.from({length:20},()=>record([.1,.2,.3,.4]));
  const r=summarizeVersions(a,RELEASES)[0];
  assert.equal(r.dimensions[10].value.defenders,.05);
  assert.equal(r.dimensions[10].value.challenge,null);
  assert.equal(r.dimensions[13].value,0);
});
test("record whitelist and schema checks",()=>{
  let a=record([0,.2],"success",{id:"abcd1234-1234-1234-1234-123456789abc",revision:1,seed:42,
    waves:[{wave:1,tick:0,formation:Array.from({length:6},(_,i)=>({slot:"S"+(i+1),hero:i===0?"kael":null})),policies:{}}],
    choices:[],offers:[],actions:[],unknown:"personal data"});
  let out=sanitizeRecord(a);
  assert.equal(out.strategy,"kael");assert.equal(out.firstOfferNew,null);assert.equal(out.unknown,undefined);
  assert.throws(()=>sanitizeRecord({...a,trace:[[0,20,1,0,0]]}));
});
test("new manual moves accepted from 2.2.0",()=>{
  const v=RELEASES.find(r=>r.version==="2.2.0"),previous=RELEASES.find(r=>r.version==="2.1.0");
  const a=record([0,.2],"success",{version:v.version,protocol:v.protocol,id:"abcd1234-1234-1234-1234-123456789abc",revision:1,seed:42,
    waves:[{wave:1,tick:0,formation:Array.from({length:8},(_,i)=>({slot:"S"+(i+1),hero:i===0?"liz":null})),policies:{}}],
    offers:[],choices:[],actions:[],casts:[[1,"liz","voodoo",1],[1,"vikki","cannon",1],[1,"matt","drake",1]]});
  assert.equal(sanitizeRecord(a).casts.length,3);
  assert.equal(sanitizeRecord({...a,version:"2.2.1"}).casts.length,3);
  assert.equal(sanitizeRecord({...a,version:"3.0.0"}).casts.length,3);
  assert.throws(()=>sanitizeRecord({...a,version:previous.version}));
});
test("initiative records permit roster defeat without changing historical validation",()=>{
  const v=RELEASES.find(r=>r.version==="3.2.0");
  const tactics=Object.fromEntries(["generated","posture","spent_basic","spent_manual","spent_deploy","spent_withdraw","hero_interrupts","enemy_interrupts","fizzles","deaths","withdrawals","trap_triggers"].map(k=>[k,0]));
  tactics.deaths=8;tactics.generated=160;tactics.posture=20;
  const a=record([0,-.2],"failure",{version:v.version,protocol:v.protocol,id:"abcd1234-1234-1234-1234-123456789abc",revision:1,seed:42,
    elapsedSeconds:0.8,waves:[{wave:1,tick:0,formation:Array.from({length:8},(_,i)=>({slot:"S"+(i+1),hero:i===0?"liz":null})),policies:{}}],
    choices:[],offers:[],actions:[],casts:[],tactics,defeatReason:"roster"});
  assert.equal(sanitizeRecord(a).defeatReason,"roster");
  assert.equal(sanitizeRecord(a).tactics.deaths,8);
  assert.throws(()=>sanitizeRecord({...a,tactics:{...tactics,deaths:7}}));
  assert.throws(()=>sanitizeRecord({...a,version:"3.1.5"}));
  assert.throws(()=>sanitizeRecord({...a,elapsedSeconds:5}));
});
test("resource suite validates initiative samples and individual counters",()=>{
  const v=RELEASES.find(r=>r.version==="3.3.0");
  const tactics=Object.fromEntries(["generated","posture","spent_basic","spent_manual","spent_deploy","spent_withdraw","hero_interrupts","enemy_interrupts","fizzles","deaths","withdrawals","trap_triggers","ammo_spent","shin_spent","magic_spent","magic_restored","ritual_taps","strain_damage","feedback_damage","swords_lost","swords_recovered","status_applied","initiative_wasted"].map(k=>[k,0]));
  const a=record([0,.2],"success",{version:v.version,protocol:v.protocol,id:"abcd1234-1234-1234-1234-123456789abc",revision:1,seed:42,
    elapsedSeconds:1,waves:[{wave:1,tick:0,formation:Array.from({length:8},(_,i)=>({slot:"S"+(i+1),hero:i===0?"liz":null})),policies:{liz:[["ritual",1,"self"]]}}],
    choices:[],offers:[],actions:[],casts:[[0,"liz","ritual","liz"]],tactics,defeatReason:"",initiativeTrace:[[0,0,1],[1,0.5,1]]});
  assert.equal(sanitizeRecord(a).initiativeTrace[1][1],0.5);
  assert.throws(()=>sanitizeRecord({...a,initiativeTrace:[[0,0,1],[1,101,1]]}));
  assert.throws(()=>sanitizeRecord({...a,tactics:{...tactics,ammo_spent:41}}));
  assert.throws(()=>sanitizeRecord({...a,version:"3.2.0"}));
});
test("stress suite accepts breath and fractional initiative while preserving v5",()=>{
  const v=RELEASES.find(r=>r.version==="3.4.0");
  const tactics=Object.fromEntries(["generated","posture","spent_basic","spent_manual","spent_deploy","spent_withdraw","hero_interrupts","enemy_interrupts","fizzles","deaths","withdrawals","trap_triggers","ammo_spent","shin_spent","magic_spent","magic_restored","ritual_taps","strain_damage","feedback_damage","swords_lost","swords_recovered","status_applied","initiative_wasted","breath_taps","breath_shin","strain_events","max_stress"].map(k=>[k,0]));
  tactics.spent_manual=1.5;tactics.breath_shin=12;tactics.breath_taps=4;tactics.max_stress=2;tactics.strain_events=1;
  const a=record([0,.2],"success",{version:v.version,protocol:v.protocol,id:"abcd1234-1234-1234-1234-123456789abc",revision:1,seed:42,
    elapsedSeconds:1,waves:[{wave:1,tick:0,formation:Array.from({length:8},(_,i)=>({slot:"S"+(i+1),hero:i===0?"james":null})),policies:{james:[["breath",2,"self"]]}}],
    choices:[],offers:[],actions:[],casts:[[0,"james","breath","james"]],tactics,defeatReason:"",initiativeTrace:[[0,0,1],[1,0.5,1]]});
  assert.equal(sanitizeRecord(a).tactics.breath_shin,12);
  assert.equal(sanitizeRecord(a).tactics.spent_manual,1.5);
  assert.throws(()=>sanitizeRecord({...a,version:"3.3.0"}));
  assert.throws(()=>sanitizeRecord({...a,tactics:{...tactics,max_stress:2.5}}));
});
