"""Synthetic receipt tests; no Runtime/Solver/earned progression authority."""
import unittest
from receipt import failures,chain_failures,IDS

class ReceiptTests(unittest.TestCase):
    def valid(self):
        goals=[];snaps=[]
        for i in range(6):
            g={"id":IDS[i],"real_goal":True,"save_sha256":"a"*64,"adapter":"p01" if i<5 else "signal","actual":{"native_goal":True,"cell":"(0,0)","orientation":"0","player":{"orientation":0}},"statekey":"statekey.example"}
            disk={"completed":IDS[:i+1],"unlocked":IDS[:min(i+2,10)],"recent":IDS[i]}
            goals.append(g);snaps.append({"level_index":i,**disk,"actual_goal_record":g,"save_sha256":"a"*64,"persisted_progress":disk,"normalized_live_progress":disk,"primary_progress":disk,"primary_integrity":True})
        return {"exit_code":0,"stderr_bytes":0,"source_drift":[],"pid":12,"report":{"pid":12,"checks":3,"failures":[],"campaign_stage":"fresh","goal_records":goals,"snapshots":snaps,"stage_complete":True,"boot_store_error":"","boot_read_only":False}}

    def test_missing_report_never_passes_exit_zero(self):
        row=self.valid();row["report"]={}
        self.assertIn("missing or incomplete final report",failures(row,"fresh"))

    def test_expected_goal_count_cannot_be_partial(self):
        row=self.valid();row["report"]["goal_records"]=row["report"]["goal_records"][:-1]
        self.assertIn("wrong actual Goal count",failures(row,"fresh"))

    def test_forged_pid_or_unbacked_goal_is_rejected(self):
        row=self.valid();row["report"]["pid"]=99;row["report"]["goal_records"]=[{"real_goal":False}]*6
        self.assertIn("reported PID differs",failures(row,"fresh"))
        self.assertIn("completion without real Goal",failures(row,"fresh"))

    def test_complete_receipt_is_admitted(self):
        self.assertEqual(failures(self.valid(),"fresh"),[])

    def test_teardown_warning_does_not_sign_strict_pass(self):
        row=self.valid();row["stderr_bytes"]=33
        self.assertIn("process/source evidence gate",failures(row,"fresh"))

    def test_empty_snapshots_and_duplicate_ids_are_not_evidence(self):
        r=self.valid();r['report']['snapshots']=[{}]*6
        self.assertIn('incomplete or inconsistent progression snapshot',failures(r,'fresh'))
        r=self.valid();r['report']['goal_records'][1]['id']=IDS[0]
        self.assertIn('incomplete or misordered Goal evidence',failures(r,'fresh'))

    def test_fallback_and_malformed_report_are_rejected(self):
        r=self.valid();r['report']['boot_store_error']='recovered backup'
        self.assertIn('save recovery/read-only path used',failures(r,'fresh'))
        r=self.valid();r['report']=[]
        self.assertIn('missing or incomplete final report',failures(r,'fresh'))

    def test_chain_refuses_seed_or_substituted_toolchain(self):
        p={'status':'PASS','engine_sha256':'a','sources':{'x':'a'},'save_files_after':{'save':'a'},'pid':1,'report':{'final_save_sha256':'a','absolute_save_path':'save','progress':{'completed':[IDS[0]]}}}
        c={'engine_sha256':'a','sources':{'x':'a'},'save_files_before':{'save':'a'},'pid':2,'report':{'boot_save_sha256':'a','absolute_save_path':'save','loaded_progress':{'completed':[IDS[0]]}}}
        self.assertEqual(chain_failures(p,c),[])
        c['save_files_before']={'save':'seed'};c['engine_sha256']='b';c['report']['loaded_progress']={}
        self.assertEqual(len(chain_failures(p,c)),3)

if __name__=="__main__":unittest.main()
