"""Validate evidence completeness and produce a browsable risk gallery (stdlib only)."""
import argparse, collections, html, json, pathlib
MAPS=["world_shift_gate_lab","orientation_loop_lab","face_lock_lab","perspective_fork_lab","rubik_spatial_puzzle_01"]
def main():
    p=argparse.ArgumentParser();p.add_argument("evidence");a=p.parse_args()
    folder=pathlib.Path(a.evidence);r=json.loads((folder/"report.json").read_text(encoding="utf-8"))
    assert not r["failures"],r["failures"]
    rows=r["rows"];assert {x["map"] for x in rows}==set(MAPS)
    groups=collections.defaultdict(set)
    counts=collections.defaultdict(collections.Counter)
    examples=[]
    for row in rows:
        assert (folder/(row["name"]+".png")).is_file(),row["name"]
        groups[(row["map"],row["step"])].add((tuple(row["size"]),row["quadrant"]))
        counter=counts[(row["map"],tuple(row["size"]))]
        counter["captures"]+=1
        score=0
        for f in row["faces"]:
            counter["face_samples"]+=1
            for label,yes in [("offscreen",f["offscreen_corners"]>0),("backface",f["backface"]),("obscured",bool(f["center_obscurers"])),("hud_overlap",bool(f["hud_center_overlap"]))]:
                if yes:
                    counter[label]+=1;score+=1
                    if f["is_player"]:counter["player_"+label]+=1;score+=4
                    if f["is_goal"]:counter["goal_"+label]+=1
        examples.append((score,row))
    expected={(size,q) for size in [(960,720),(1280,720)] for q in range(4)}
    assert all(v==expected for v in groups.values()),"Incomplete four-view/resolution checkpoint"
    table=[]
    for (m,size),v in counts.items():table.append({"map":m,"size":list(size),**v})
    result={"checks":r["checks"],"captures":len(rows),"checkpoints":len(groups),"failures":r["failures"],"table":table,
            "interpretation":"Counts are repeated face samples, not unique bugs. Backface is expected on rear/underside routes; center AABB ray is a diagnostic proxy. HUD rectangles may include transparent regions."}
    (folder/"summary.json").write_text(json.dumps(result,indent=2,ensure_ascii=False),encoding="utf-8")
    body=['<!doctype html><meta charset="utf-8"><title>S01–S05 camera readability</title><style>body{background:#eef1ef;color:#243b3b;font:16px system-ui;margin:32px}article{background:white;padding:20px;margin:20px 0}img{width:100%;max-width:960px}pre{white-space:pre-wrap}</style><h1>S01–S05 camera readability</h1>',
          '<p>Actual formal wrapper captures. Diagnostic flags are not gameplay failures or Human QA.</p>',
          '<pre>'+html.escape(json.dumps(result,indent=2,ensure_ascii=False))+'</pre>']
    for score,row in sorted(examples,key=lambda x:x[0],reverse=True):
        interesting=[f for f in row["faces"] if f["is_player"] or f["is_goal"] or f["offscreen_corners"] or f["hud_center_overlap"]]
        body.append('<article><h2>'+html.escape(row["name"])+'</h2><img loading="lazy" src="'+row["name"]+'.png"><pre>'+html.escape(json.dumps(interesting,ensure_ascii=False,indent=2))+'</pre></article>')
    (folder/"gallery.html").write_text("\n".join(body),encoding="utf-8")
    print(json.dumps(result,ensure_ascii=False))
if __name__=="__main__":main()
