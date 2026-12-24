import { sanitizeRecord } from "../lib/drago-record.js";
import { summarizeVersions,median } from "../lib/drago-metrics.js";
export const SUITE="gakko-bench-v2";
export const AGENTS=["baseline","random","burst","sustain","control","mobile","heuristic","lookahead"];
export function buildSummary(lines,release,count=100) {
  const data=lines.trim().split("\n").map(l=>JSON.parse(l));
  if(data.length!==count*AGENTS.length)throw Error("Incomplete suite");
  const found=new Set();
  const records=data.map(raw=>{
    if(raw.source!=="synthetic"||raw.version!==release.version||!AGENTS.includes(raw.agent)||raw.seed<1||raw.seed>count||!Number.isInteger(raw.seed))throw Error("Invalid benchmark record");
    const key=raw.agent+":"+raw.seed;
    if(found.has(key))throw Error("Duplicated paired seed");
    found.add(key);
    return {...sanitizeRecord(raw),strategy:raw.agent,agent:raw.agent,agentLabel:raw.agentLabel,combat:raw.combat};
  });
  const summary=summarizeVersions(records,[release])[0];
  // Synthetic policies are assigned, not chosen by players; adoption is not observable.
  summary.protocol={...summary.protocol,strategy:"oito políticas fixas de agente, cada uma com as mesmas sementes"};
  summary.dimensions[0].note="DP amostral das taxas regulares de sucesso das políticas sintéticas com sementes emparelhadas.";
  summary.dimensions[1]={name:"Adoção",value:null,n:0,note:"N/A: políticas atribuídas por protocolo, não escolhas voluntárias dos jogadores."};
  const byAgent=AGENTS.map(id=>{
    const rs=records.filter(r=>r.agent===id);
    const s=summarizeVersions(rs,[release])[0];
    // No adoção/equilíbrio between strategies within a fixed single agent.
    s.dimensions[1]={name:"Adoção",value:null,n:0,note:"N/A: política atribuída pelo protocolo."};
    return {id,label:rs[0].agentLabel,total:rs.length,counts:s.counts,regular:s.regular,
      winRate:s.regular?s.counts.success/s.regular:null,medianTicks:median(rs.filter(r=>r.outcome==="success"||r.outcome==="failure").map(r=>r.tick)),
      medianLives:median(rs.map(r=>r.combat.lives)),medianKills:median(rs.map(r=>r.combat.kills)),dimensions:s.dimensions};
  });
  // Paired rows enable independent recomputation of win-rate deltas by agent and seed.
  return {...summary,source:"synthetic",suite:SUITE,seedCount:count,seedStart:1,engineHash:release.engineHash,byAgent,
    pairedOutcomes:records.map(r=>({agent:r.agent,seed:r.seed,outcome:r.outcome,tick:r.tick,lives:r.combat.lives,kills:r.combat.kills}))};
}
