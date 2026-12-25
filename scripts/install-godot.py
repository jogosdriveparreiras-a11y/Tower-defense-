"""Install pinned official Godot binary and only Web export template (range ZIP)."""
import io, os, pathlib, re, subprocess, sys, tempfile, zipfile, shutil
VER="4.8"
BASE=f"https://github.com/godotengine/godot-builds/releases/download/{VER}-stable/"
CACHE=pathlib.Path(os.environ.get("GODOT_CACHE",str(pathlib.Path.home()/".cache"/"gakko-godot"))).resolve()
TEMPLATES=pathlib.Path(os.environ.get("XDG_DATA_HOME",str(pathlib.Path.home()/".local"/"share")))/"godot"/"export_templates"/f"{VER}.stable"
def curl_range(url,start,end):
    with tempfile.TemporaryDirectory() as tmp:
        headers=pathlib.Path(tmp)/"headers"
        out=pathlib.Path(tmp)/"part"
        subprocess.run(["curl","-fLsS","--retry","2","--max-time","180","--range",f"{start}-{end}","--max-filesize",str(end-start+1+1024),"-D",str(headers),"-o",str(out),url],check=True)
        spans=re.findall(r"content-range:\s*bytes\s+(\d+)-(\d+)/(\d+)",headers.read_text(),re.I)
        if not spans:raise IOError("Servidor não retornou intervalo")
        a,b,total=map(int,spans[-1]);data=out.read_bytes()
        if a!=start or b!=end or len(data)!=end-start+1:raise IOError("Intervalo divergente")
        return data,total
class RemoteZip(io.RawIOBase):
    def __init__(self,url):
        self.url=url;self.pos=0
        _,self.length=curl_range(url,0,0);self.cache=[]
        start=max(0,self.length-131072)
        data,_=curl_range(url,start,self.length-1);self.cache.append((start,data))
    def seekable(self):return True
    def readable(self):return True
    def tell(self):return self.pos
    def seek(self,offset,whence=0):
        self.pos=offset+(self.pos if whence==1 else self.length if whence==2 else 0);return self.pos
    def read(self,n=-1):
        if n<0:n=self.length-self.pos
        n=min(n,self.length-self.pos)
        if n<=0:return b""
        start=self.pos;end=start+n;self.pos=end
        for offset,data in self.cache:
            if offset<=start and offset+len(data)>=end:return data[start-offset:end-offset]
        # Small reads are prefetched; large reads are chunked to avoid proxy limits.
        stop=min(self.length,max(end,start+65536))
        parts=[]
        for p in range(start,stop,16*1024*1024):
            data,_=curl_range(self.url,p,min(stop-1,p+16*1024*1024-1));parts.append(data)
        data=b"".join(parts)
        self.cache=[(start,data),self.cache[-1]]
        return data[:n]
def install():
    CACHE.mkdir(parents=True,exist_ok=True)
    binary=CACHE/"godot"
    installed=shutil.which("godot")
    if installed and subprocess.check_output([installed,"--version"],text=True).startswith(VER+".stable"):
        binary=pathlib.Path(installed)
    elif not binary.exists():
        path=CACHE/"godot.zip"
        subprocess.run(["curl","-fLsS","--retry","2","--max-time","300",BASE+f"Godot_v{VER}-stable_linux.x86_64.zip","-o",str(path)],check=True)
        with zipfile.ZipFile(path) as z:
            target=next(x for x in z.namelist() if x.endswith("linux.x86_64"))
            binary.write_bytes(z.read(target));binary.chmod(0o755)
        path.unlink()
    if not subprocess.check_output([str(binary),"--version"],text=True).startswith(VER+".stable"):raise RuntimeError("Versão Godot incorreta")
    TEMPLATES.mkdir(parents=True,exist_ok=True)
    needed=["web_nothreads_release.zip"]
    if any(not (TEMPLATES/n).exists() for n in needed):
        url=BASE+f"Godot_v{VER}-stable_export_templates.tpz"
        print("Extraindo template Web oficial via intervalos HTTP...",file=sys.stderr,flush=True)
        with zipfile.ZipFile(RemoteZip(url)) as z:
            for n in needed:
                name=next(x for x in z.namelist() if x.endswith("/"+n))
                data=z.read(name) # zipfile verifica CRC
                dest=TEMPLATES/n;tmp=dest.with_suffix(".tmp");tmp.write_bytes(data);tmp.replace(dest)
        (TEMPLATES/"version.txt").write_text(VER+".stable")
    print(binary)
if __name__=="__main__":install()
