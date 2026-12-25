import { buildSummary as summarize } from "./benchmark-gakko.mjs";
export const SUITE="gakko-realtime-v3";
export function buildSummary(lines,release,count=100){
  return {...summarize(lines,release,count),suite:SUITE};
}
