import hashlib, json, os, re, shutil, subprocess, sys
from pathlib import Path

src = Path("E:/godot/qa/mv37-00-export01")
base = json.loads((src/"origin.json").read_text())["commit"]
assert base == "4d0eaf6f09fbd6b23e994a2201b80b3352d28842" and sys.argv[1].isalnum()
out = src.parent/("mv37-audio11-"+sys.argv[1])
out.mkdir()
def sha(p):
    return hashlib.sha256(p.read_bytes()).hexdigest()

editor = out/"Godot_v4.7.2-stable_win64.exe"
pack = out/"Mutsumi.pck"
script = out/"exit_probe.gd"
inputs = {}
for file in [src/"trial/Mutsumi.exe", src/"trial/Mutsumi.pck", src/editor.name, Path(__file__).with_name(script.name)]:
    shutil.copyfile(file,out/file.name)
    inputs[file.name] = sha(file)
    assert inputs[file.name] == sha(out/file.name)
rows = []
def inspect(path):
    log = path.with_suffix(".stdout").read_text(encoding="utf8")
    leaks = re.findall(r"Leaked instance: (\w+):(\d+)",log)
    loops = re.findall(r"LOOP (-?\d+) (-?\d+) Ambience",log)
    return dict(name=path.name,leaks=leaks,loops=loops,stderr=path.with_suffix(".stderr").stat().st_size,
                same_ids=bool(loops) and sorted(int(i) for _,i in leaks)==sorted(int(i) % (1<<64) for pair in loops for i in pair),
                markers=[l for l in log.splitlines() if l.startswith(("COLD_MENU","SHELL_LEVEL","REQUEST","RELEASED_ALL","IMPORT_CHECK"))],
                hashes={s:sha(path.with_suffix("."+s)) for s in ["stdout","stderr"]})

def launch(name,args,exe=editor):
    path = out/name
    env = os.environ.copy()
    for key in ["APPDATA","LOCALAPPDATA","TEMP","TMP"]:
        p = out/(name+"-profile")/key
        p.mkdir(parents=True)
        env[key] = str(p)
    cmd = list(map(str,[exe,"--headless","--audio-driver","Dummy","--verbose",*args]))
    with path.with_suffix(".stdout").open("wb") as stdout,path.with_suffix(".stderr").open("wb") as stderr:
        child = subprocess.Popen(cmd,cwd=out,env=env,stdout=stdout,stderr=stderr,creationflags=subprocess.CREATE_NO_WINDOW)
        code = child.wait(timeout=30)
    row = inspect(path)
    row.update(command=cmd,exit=code,pid=child.pid)
    rows.append(row)
    print(name,code,len(row["leaks"]),row["same_ids"],row["markers"][-1:],flush=True)
    (out/"results.json").write_text(json.dumps(dict(source=base,inputs=inputs,runner=sha(Path(__file__)),rows=rows),indent=2))
    if code or "ERROR" in path.with_suffix(".stderr").read_text(): sys.exit(2)

def probe(name,mode,scene):
    launch(name,["--main-pack",pack,"--quit-after","600","--script",script,"--",mode,scene])

menu = "res://game/shell/game_feel_shell.tscn"
rows.append(inspect(src/"cold"))
launch("cold90",["--quit-after","90"],out/"Mutsumi.exe")
probe("menu","shell",menu)
probe("shell_l01","shell_level",menu)
for i in range(1,6):
    name = "scene-mutsumi_l0"+str(i)
    rows.append(inspect(src/name))
    scene = re.search(r"Loading resource: (res://game/levels/[^ ]+\.tscn) remapped:",(src/(name+".stdout")).read_text(encoding="utf8"))[1]
    launch(name,["--main-pack",pack,"--quit-after","15",scene])
    probe("immediate"+str(i),"immediate",scene)
    probe("drain"+str(i),"drain",scene)
