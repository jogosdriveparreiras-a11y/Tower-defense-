import {readFileSync} from "node:fs";
import {createHash} from "node:crypto";
export const GODOT_CORE=["godot/core/data.gd","godot/core/rng.gd","godot/core/engine.gd"];
export function engineHash(release){
  const h=createHash("sha256");
  if(release.engine==="godot"){
    for(const file of GODOT_CORE)h.update(file+"\n").update(readFileSync(file)).update("\n");
  }else{
    const html=readFileSync("index.html","utf8");
    h.update(html.split('<script type="text/python" id="game-engine">')[1].split("</script>")[0]);
  }
  return h.digest("hex");
}
