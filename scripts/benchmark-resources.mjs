import { buildSummary as summarize } from "./benchmark-gakko.mjs";
import { median,quantile } from "../lib/drago-metrics.js";
export const SUITE="gakko-resources-v5";
export function buildSummary(lines,release,count=100){
  const result={...summarize(lines,release,count),suite:SUITE};
  const rows=lines.trim().split("\n").map(JSON.parse);
  const totals=rs=>Object.fromEntries(Object.keys(rs[0].tactics).map(k=>[k,Math.round(rs.reduce((n,r)=>n+r.tactics[k],0)/rs.length*100)/100]));
  const curve=rs=>{
    const out=[];
    for(let tick=0;tick<=1200;tick+=30){
      const values=rs.filter(r=>r.initiativeTrace.length>tick).map(r=>r.initiativeTrace[tick][1]);
      if(!values.length)break;
      out.push({tick,n:values.length,median:median(values),q25:quantile(values,.25),q75:quantile(values,.75)});
    }
    return out;
  };
  result.tactics=totals(rows);
  result.initiativeCurve=curve(rows);
  result.byAgent=result.byAgent.map(a=>{const rs=rows.filter(r=>r.agent===a.id);return {...a,tactics:totals(rs),initiativeCurve:curve(rs)};});
  return result;
}
