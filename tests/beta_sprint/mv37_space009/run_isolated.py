"""Owner009 isolated runner. Only its new evidence directory is written at runtime."""
import argparse, ctypes as c, ctypes.wintypes as w, json, os, pathlib, shutil, subprocess, time
class SI(c.Structure):
    _fields_=[("cb",w.DWORD),("lpReserved",w.LPWSTR),("lpDesktop",w.LPWSTR),("lpTitle",w.LPWSTR),("dwX",w.DWORD),("dwY",w.DWORD),("dwXSize",w.DWORD),("dwYSize",w.DWORD),("dwXCountChars",w.DWORD),("dwYCountChars",w.DWORD),("dwFillAttribute",w.DWORD),("dwFlags",w.DWORD),("wShowWindow",w.WORD),("cbReserved2",w.WORD),("lpReserved2",c.c_void_p),("hStdInput",w.HANDLE),("hStdOutput",w.HANDLE),("hStdError",w.HANDLE)]
class PI(c.Structure):
    _fields_=[("hProcess",w.HANDLE),("hThread",w.HANDLE),("dwProcessId",w.DWORD),("dwThreadId",w.DWORD)]
def isolated(args,cwd,timeout):
    user=c.WinDLL("user32",use_last_error=True);kernel=c.WinDLL("kernel32",use_last_error=True)
    user.CreateDesktopW.argtypes=[w.LPCWSTR,w.LPCWSTR,c.c_void_p,w.DWORD,w.DWORD,c.c_void_p];user.CreateDesktopW.restype=w.HANDLE
    user.CloseDesktop.argtypes=[w.HANDLE]
    kernel.CreateProcessW.argtypes=[w.LPCWSTR,w.LPWSTR,c.c_void_p,c.c_void_p,w.BOOL,w.DWORD,c.c_void_p,w.LPCWSTR,c.POINTER(SI),c.POINTER(PI)]
    kernel.WaitForSingleObject.argtypes=[w.HANDLE,w.DWORD];kernel.GetExitCodeProcess.argtypes=[w.HANDLE,c.POINTER(w.DWORD)]
    kernel.TerminateProcess.argtypes=[w.HANDLE,w.UINT];kernel.CloseHandle.argtypes=[w.HANDLE]
    name="mv37_space009_"+str(os.getpid())
    desktop=user.CreateDesktopW(name,None,None,0,0x01FF,None)
    if not desktop:raise c.WinError(c.get_last_error())
    si=SI();si.cb=c.sizeof(si);si.lpDesktop=name;si.dwFlags=1;si.wShowWindow=0
    pi=PI()
    try:
        if not kernel.CreateProcessW(None,c.create_unicode_buffer(subprocess.list2cmdline(args)),None,None,False,0x08000000,None,str(cwd),c.byref(si),c.byref(pi)):raise c.WinError(c.get_last_error())
        try:
            if kernel.WaitForSingleObject(pi.hProcess,int(timeout*1000))==258:
                kernel.TerminateProcess(pi.hProcess,124);raise TimeoutError("Owned isolated child timed out")
            result=w.DWORD();kernel.GetExitCodeProcess(pi.hProcess,c.byref(result));return result.value
        finally:
            kernel.CloseHandle(pi.hThread);kernel.CloseHandle(pi.hProcess)
    finally:user.CloseDesktop(desktop)
def main():
    p=argparse.ArgumentParser();p.add_argument("--engine",required=True);p.add_argument("--output",required=True);p.add_argument("--probe",default="goal.gd",choices=["goal.gd"]);p.add_argument("--renderer",default="forward_plus",choices=["gl_compatibility","forward_plus"]);p.add_argument("--baseline",action="store_true");p.add_argument("--smoke",action="store_true");a=p.parse_args()
    repo=pathlib.Path(__file__).resolve().parents[3];out=pathlib.Path(a.output).resolve()
    out.mkdir(parents=True,exist_ok=False)
    project=out/"project";project.mkdir()
    for name in ["game","foundation","experiments","production","prototype"]:
        shutil.copytree(repo/name,project/name)
    shutil.copy2(repo/"project.godot",project/"project.godot")
    if (repo/"icon.svg").exists():shutil.copy2(repo/"icon.svg",project/"icon.svg")
    harness=project/"tests/beta_sprint/mv37_space009";harness.mkdir(parents=True)
    for script in pathlib.Path(__file__).parent.glob("*.gd"): shutil.copy2(script,harness/script.name)
    profile=out/"profile";profile.mkdir()
    for key in ("APPDATA","LOCALAPPDATA","TEMP","TMP"): os.environ[key]=str(profile)
    os.environ["MV37_SMOKE"]="1" if a.smoke else "0"
    os.environ["MV37_BASELINE"]="1" if a.baseline else "0"
    for name in ['tests/playtest/test_batch_01_runtime.gd','tests/beta_sprint/spatial_formal/shell_lifecycle.gd','tests/beta_sprint/shell_batch_02/delivered_routes.json']:
        dest=project/name;dest.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(repo/name,dest)
    engine=str(pathlib.Path(a.engine).resolve())
    version=subprocess.check_output([engine,"--version"],creationflags=0x08000000,text=True).strip()
    if not version.startswith("4.7.2"):raise RuntimeError("Require 4.7.2, got "+version)
    manifest={"base":subprocess.check_output(["git","rev-parse","HEAD"],cwd=repo,text=True).strip(),"engine":version,"desktop":"private noninteractive desktop; never switched","external_input":False,"utc":time.strftime("%Y-%m-%dT%H:%M:%SZ",time.gmtime())}
    (out/"manifest.json").write_text(json.dumps(manifest,indent=2),encoding="utf-8")
    with (out/"import.log").open("w",encoding="utf-8") as log:
        result=subprocess.run([engine,"--headless","--path",str(project),"--editor","--import"],stdout=log,stderr=log,creationflags=0x08000000,timeout=180)
    if result.returncode:raise RuntimeError("Import failed; see import.log")
    os.environ["MV37_SPACE009_EVIDENCE"]=str(out)
    code=isolated([engine,"--path",str(project),"--rendering-method",a.renderer,"--rendering-driver","opengl3" if a.renderer=="gl_compatibility" else "d3d12","--audio-driver","Dummy","--log-file",str(out/"graphical.log"),"--script","res://tests/beta_sprint/mv37_space009/"+a.probe],project,900)
    manifest["exit_code"]=code
    (out/"manifest.json").write_text(json.dumps(manifest,indent=2),encoding="utf-8")
    print(json.dumps(manifest))
    raise SystemExit(code)
if __name__=="__main__":main()
