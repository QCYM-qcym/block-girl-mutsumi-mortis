# MV75 / 005 · Integrated MenuIris stress review

Base b0ed877b03f0a1ba531dd0eee77574791272eff0. Test only. Retain B. No visible first-frame eye flash in the ordinary reduced-motion menu sample. Monitor switch latency, especially on slower devices.

## Reproduction and results

Official Godot 4.7.2, RTX 5060 Ti, private desktop, isolated profiles, actual main scene, 1280×900. Reuses MV74 runner and project isolation utility. Real time, no fixed fps. Internal signals only. From repo root use a fresh sibling output path on replay.

    python -B tests/beta_sprint/mv75_art005/run.py E:/godot/qa/mv75-art005-run-1798671063199
    python -B tests/beta_sprint/mv75_art005/verify.py E:/godot/qa/mv75-art005-run-1798671063199

- overview.png shows native menu and L01. Both renderer logs show cold first draw already finished and 32/32 enabled timing samples ready on first draw each. Reduced motion routed through GameFeelHost. Four natural first/settled backdrop RGB pairs identical. compare.png deliberately holds Iris processing for one frame to expose an old-eye frame, then resumes. Subtle local pupil darkening, no cheek or hair flash. 4821–5014 changed pixels, mean changed-pixel maximum channel delta 3.63–4.21/255, peak 21. No claim about perception on all hardware.
- 12 rapid synchronous swaps then direct L01, return, immediate L01 again with live worker deliberately obtained via rebind, return and replace. Hidden backdrop retains its current private material by design. No identical active material or BaseMaterial3D texture found in L01. Per renderer 93 tracked old weak references cleared (threads, materials and textures, not 93 distinct objects). During live attach sent Shell WM_CLOSE_REQUEST notification, both processes exited 0 without errors, warnings or leak diagnostics. No OS input. This covers observed resource lifetimes, not driver memory or an extended soak.
- Six protected paths hashed, including both GLBs, menu, Iris, backdrop and project settings. No production changes.

## Wall time in milliseconds

Each row uses 16 enabled and 16 unbound button presses with ABBA blocks, no screenshot reads in timing loops. Times include menu layout, model load and render scheduling. Button to first post-draw median and enabled peak below. Cadence is number of draws between presses. Host load varies. The difference is observational, not a GPU or thread microbenchmark.

| Backend | cadence | unbound | B | difference | B peak |
| --- | ---: | ---: | ---: | ---: | ---: |
| Forward+ | 1 | 38.40 | 43.37 | +4.98 | 57.28 |
| Forward+ | 12 | 53.69 | 57.50 | +3.81 | 65.47 |
| GL | 1 | 28.62 | 34.54 | +5.93 | 44.28 |
| GL | 12 | 26.04 | 35.85 | +9.80 | 44.91 |

All switch medians exceed a 16.7 ms frame even without Iris. An earlier run (E:/godot/qa/mv75-art005-run-1798670955364) had smaller or reversed differences in some cells. Avoid attributing all switch cost to Iris. If further optimizing, profile repeated model reconstruction and texture readback separately. Metrics arrays give button median, first draw median, peak and ready count, or changed pixel count, peak and mean for image rows.

## Exceptions and scope

- E:/godot/qa/mv75-art005-run-1798670918609 used the wrong settings nesting. Replaced by actual GameFeelHost options.
- E:/godot/qa/mv75-art005-run-1798671028553 deliberately called start_level synchronously inside child_entered_tree during backdrop construction. Forward+ raised freed model and viewport errors due to nested replacement. Do not initiate gameplay inside this callback. This artificial reentry is outside the normal menu event path. It remains a failed robustness probe. Final test invokes entry from the completed menu after rapid toggles and separately during a real active worker without reentering model creation.
- Owner local PASS for menu journeys tested. Artificial reentry FAIL. Human QA PENDING. Exported build, physical close button, other GPUs NOT_RUN. Integration PENDING_00.
