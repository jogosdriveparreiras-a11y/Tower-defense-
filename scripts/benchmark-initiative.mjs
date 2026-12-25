import { buildSummary as summarize } from "./benchmark-gakko.mjs";
export const SUITE="gakko-initiative-v4";
export function buildSummary(lines,release,count=100){
  const result={...summarize(lines,release,count),suite:SUITE};
  const rows=lines.trim().split("\n").map(JSON.parse);
  const totals=rs=>Object.fromEntries(Object.keys(rs[0].tactics).map(k=>[k,Math.round(rs.reduce((n,r)=>n+r.tactics[k],0)/rs.length*100)/100]));
  result.tactics=totals(rows);
  result.byAgent=result.byAgent.map(a=>({...a,tactics:totals(rows.filter(r=>r.agent===a.id))}));
  return result;
}
