# MV48 Art05 · Compatibility review

Base 87d1bb99675f874c499fcba10efcffb8bbcd34c0. Tests only. No production wiring or renderer changes.
Evidence E:/godot/qa/mv48-art05-1798589845234/review.png (left OpenGL Compatibility, right D3D12 Forward+). Full frames and run.log under each method, import.log at evidence root.

On official Godot 4.7.2 ed1daf0bf, RTX 5060 Ti / NVIDIA 617.42, 1280×900, each renderer completed 3 S01 and 8 S05 east-route actions and both actual Shell LEVEL_COMPLETE states. Runtime state matched each accepted result. Each produced 15 PNGs. No errors or warnings found in Godot import and run logs, including shader errors. No separate driver diagnostic capture.

Visual parity PARTIAL. Wakaba and Mortis retain eyes, hair separation and legible controls without the prior white blowout. Compatibility markedly darkens both backgrounds. Mortis hat, bow and uniform edges lose separation against near-black windows. S01 and S05 retain numbered faces, switch and goal markers, while the distant backdrop and platform sides darken. S05 wide view has small numbers in both methods. Mean 8-bit grayscale, same top background crop in each pair, OpenGL vs Forward+:
- Menu Surface 18.8 vs 118.8, Inner 14.3 vs 104.0.
- S01 start 59.8 vs 132.3, after shift 22.0 vs 88.0. S05 start 59.8 vs 132.3, after shift 22.0 vs 87.9.
These are screenshot samples, not calibrated brightness. Recommend retaining Forward+ as visual reference. If targeting OpenGL, check procedural color output space in showcase_ground and world_atmosphere before adjusting character lighting. Cause not isolated.

Reproduce from repository root with python -B tests/beta_sprint/mv48_art05/run.py followed by a fresh absolute E:/godot/qa/mv48-art05-* path as argument. Run compare.py with the same path and Pillow. Private desktop, temporary profiles, renderer CLI flags only. Test fixture unlocks all entries with no prior clears, so S05 shows ordinary completion. Runtime actions bypass player input. Other GPUs, packaged builds, transient frame quality, full campaign finale, performance and human acceptance NOT_RUN.
