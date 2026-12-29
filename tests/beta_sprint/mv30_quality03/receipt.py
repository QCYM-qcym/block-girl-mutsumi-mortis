"""Metadata admission only; never creates progress or evaluates puzzle rules."""
import re
IDS=["mutsumi_l01","mutsumi_l02","mutsumi_l03","mutsumi_l04","mutsumi_l05","spatial_world_shift_gate_lab","spatial_orientation_loop_lab","spatial_face_lock_lab","spatial_perspective_fork_lab","spatial_rubik_spatial_puzzle_01"]
INDICES={"fresh":list(range(6)),"continue":list(range(5,10)),"cold":[9]}
def digest(value):return isinstance(value,str) and re.fullmatch(r"[0-9a-f]{64}",value) is not None
def failures(record,stage):
    found=[]
    if record.get("exit_code")!=0 or record.get("stderr_bytes")!=0 or record.get("source_drift")!=[]:
        found.append("process/source evidence gate")
    report=record.get("report",{})
    if not isinstance(report,dict):return found+["missing or incomplete final report"]
    if (type(report.get("checks")) is not int or report.get("checks",0)<=0 or report.get("failures")!=[] or
        report.get("campaign_stage")!=stage or report.get("stage_complete") is not True):
        found.append("missing or incomplete final report")
    if report.get("pid")!=record.get("pid"): found.append("reported PID differs")
    goals=report.get("goal_records",[])
    if not isinstance(goals,list):goals=[]
    if len(goals)!={"fresh":6,"continue":5,"cold":1}[stage]:found.append("wrong actual Goal count")
    if any(not isinstance(r,dict) or r.get("real_goal") is not True for r in goals):found.append("completion without real Goal")
    snaps=report.get("snapshots",[])
    if not isinstance(snaps,list):snaps=[]
    if len(snaps)!={"fresh":6,"continue":5,"cold":1}[stage]:found.append("missing progression snapshots")
    for offset,index in enumerate(INDICES[stage]):
        g=goals[offset] if offset<len(goals) and isinstance(goals[offset],dict) else {}
        s=snaps[offset] if offset<len(snaps) and isinstance(snaps[offset],dict) else {}
        actual=g.get("actual",{})
        if g.get("id")!=IDS[index] or not isinstance(actual,dict) or not actual or not digest(g.get("save_sha256")):
            found.append("incomplete or misordered Goal evidence");continue
        if index<5:
            if g.get("adapter")!="p01" or actual.get("native_goal") is not True or not actual.get("cell") or not actual.get("orientation"):found.append("missing legacy native Goal evidence")
        elif g.get("adapter")!="signal" or not isinstance(g.get("statekey"),str) or not g["statekey"].startswith("statekey.") or not actual.get("player"):found.append("missing spatial native Goal evidence")
        disk=s.get("persisted_progress",{})
        if (s.get("level_index")!=index or s.get("completed")!=IDS[:index+1] or s.get("unlocked")!=IDS[:min(index+2,10)] or s.get("recent")!=IDS[index] or
            s.get("actual_goal_record")!=g or not digest(s.get("save_sha256")) or not isinstance(disk,dict) or not disk or
            disk!=s.get("normalized_live_progress") or disk!=s.get("primary_progress") or s.get("primary_integrity") is not True or
            disk.get("completed")!=s.get("completed") or disk.get("unlocked")!=s.get("unlocked") or disk.get("recent")!=s.get("recent")):
            found.append("incomplete or inconsistent progression snapshot")
    if report.get("boot_store_error")!="" or report.get("boot_read_only") is not False:found.append("save recovery/read-only path used")
    return found

def chain_failures(previous,current):
    if not isinstance(previous,dict) or previous.get("status")!="PASS":return ["previous stage not PASS"]
    found=[]
    if previous.get("engine_sha256")!=current.get("engine_sha256") or previous.get("sources")!=current.get("sources"):found.append("cross-stage engine/source mismatch")
    if previous.get("launcher_sources")!=current.get("launcher_sources"):found.append("cross-stage runner mismatch")
    if previous.get("save_files_after")!=current.get("save_files_before"):found.append("cold files differ from natural exit")
    if previous.get("pid")==current.get("pid"):found.append("cold PID was reused")
    p=previous.get("report",{});c=current.get("report",{})
    if p.get("final_save_sha256")!=c.get("boot_save_sha256") or p.get("absolute_save_path")!=c.get("absolute_save_path") or p.get("progress")!=c.get("loaded_progress"):found.append("cold primary/progress handoff mismatch")
    return found
