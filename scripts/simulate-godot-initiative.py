"""Run fixed Gakko benchmark through the actual Godot combat engine in headless mode."""
import argparse,hashlib,json,os,pathlib,subprocess,tempfile,uuid,shutil
ROOT=pathlib.Path(__file__).resolve().parents[1]
FILES=["godot/core/data.gd","godot/core/rng.gd","godot/core/engine.gd"]
def engine_hash():
    h=hashlib.sha256()
    for f in FILES:h.update((f+"\n").encode());h.update((ROOT/f).read_bytes());h.update(b"\n")
    return h.hexdigest()
def run(version,expected,count,out):
    if expected!=engine_hash():raise ValueError("hash Godot incompatível")
    godot=os.environ.get("GODOT_BIN") or shutil.which("godot") or shutil.which("godot4")
    if not godot:raise RuntimeError("Godot não disponível")
    with tempfile.TemporaryDirectory() as td:
        raw=pathlib.Path(td)/"raw.jsonl"
        result=subprocess.run([godot,"--headless","--path",str(ROOT/"godot"),"--script","res://tools/benchmark_initiative.gd","--",version,str(count),str(raw)],capture_output=True,text=True,timeout=1500)
        print(result.stdout,end="")
        if result.returncode or "SCRIPT ERROR" in result.stderr or not raw.is_file():
            raise RuntimeError("Falha no benchmark Godot: "+result.stderr)
        rows=0
        with open(out,"w",encoding="utf8") as dest:
            for line in raw.open():
                r=json.loads(line);r["id"]=str(uuid.uuid5(uuid.NAMESPACE_URL,"gakko/gakko-initiative-v4/"+version+"/"+r["agent"]+"/"+str(r["seed"])))
                dest.write(json.dumps(r,ensure_ascii=False,separators=(",",":"))+"\n");rows+=1
        if rows!=count*8:raise RuntimeError(f"Benchmark incompleto: {rows} partidas")
if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("--version",required=True);p.add_argument("--hash",required=True);p.add_argument("--count",type=int,default=100);p.add_argument("--out",required=True);a=p.parse_args()
    run(a.version,a.hash,a.count,a.out)
