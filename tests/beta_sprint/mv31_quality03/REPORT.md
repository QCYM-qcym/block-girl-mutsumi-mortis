# MV31 Quality 03 — ten-level graphical campaign

Owner PASS on 8bfd7c0f07b2dff840f429229fdc1f9972224662 plus this test entry.
Windows, official Godot 4.7.2 ed1daf0bf, RTX 5060 Ti, D3D12 Forward+, 1280×900.
Source copy, isolated Windows desktop, private profile, Dummy audio.
Exported executable, OS input, human acceptance and audio quality NOT_RUN.

Run from repo with Python and Pillow. Use a new QA directory each time.

    python -B tests/beta_sprint/mv31_quality03/campaign.py E:/godot/qa/mv31-quality03-NEW
    python -B tests/beta_sprint/mv31_quality03/audit.py E:/godot/qa/mv31-quality03-NEW

The campaign imports a separate copy headlessly, then launches three graphical
processes via mv30_space009.isolated. Reuses mv30_quality03.progression,
the updated spatial_formal shell lifecycle, internal legacy key events,
real spatial Runtime witness requests and natural Host completion. Menu buttons
are activated internally. No fabricated wins, seeded saves or solver doubles.
The helper exposes exit code only. PID is reported by Godot. Runtime warnings
and errors are checked in Godot logs. Separate stderr is unavailable.

Selected evidence E:/godot/qa/mv31-quality03-02 includes summary.jpg and
per-stage run.log, report.json, process.json and original viewport PNG files.

| Stage | PID | Checks | Goals | Completed/unlocked | PNG |
|---|---:|---:|---:|---:|---:|
| fresh | 22584 | 150 | 6 | 6/7 | 13 |
| continue | 13996 | 95 | 5 | 10/10 | 11 |
| cold | 788 | 37 | 1 | 10/10 | 3 |

282 assertion executions, zero failures. All exit codes 0, no runtime log
errors/warnings or detected source drift outside .godot. Primary and backup
hashes carried across both restarts. Replaying S01 and S05 kept ten unique IDs.
The final primary remained c0cadb41d0aa0c6a4abee5ea1d97a444adebb5a139eb02c2d7988f097bbfdb6c.
All 27 captures passed order, draw, file hash, dimensions and nonblank checks.
These checks cannot judge visual quality. Offline in-memory negative controls
rejected changed frame hash, ID, draw, unearned completion and broken handoffs.
They are excluded from gameplay totals.

Earlier mv31-quality03-01 stopped after fresh. Shell sets 1280×900 so the
original 1280×720 screenshot gate rejected genuine captures. Corrected the
fixture and reran from empty. An import-only SVG scaling warning on the
first attempt did not recur on the selected import. No confirmed gameplay failure.
00 can receive this directory alone atop the stated base and rerun on integration.
