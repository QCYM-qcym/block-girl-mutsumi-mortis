# MV49 Art05 menu
Base 60f0f8b3c287740fb0cc20a4075fa4ad318e2b4d. Pick this commit without caller changes. Only Compatibility converts linear procedural light to sRGB before mixing with authored stone, and selects the day palette with sRGB thresholds. Forward+ retains its original path.

Official Godot 4.7.2, RTX 5060 Ti NVIDIA 617.42. Private desktops, temporary profiles, real Shell, static pose. 960x720 / 1280x900 / 1920x1080 x Surface / Inner x OpenGL / D3D12. All six D3D12 full-frame RGBA pairs identical. All GL crown, face and uniform sample rectangles unchanged. Six frames apart the reduced-motion backdrop was static. At 1280x900 Inner the sampled background above the cap rose from 14.4 to 81.1 grayscale against unchanged cap 49.3. Forward+ measured 105.0 and 74.3. Brim silhouette and arcade shadows read more clearly. The dark clothing and floor remain darker than Forward+. No general renderer parity claim.

Baseline E:/godot/qa/mv49-art05-1798590745569
Final E:/godot/qa/mv49-art05-1798590802726/comparison.png (GL before / GL after / D3D12). No warnings or errors in final import or runtime logs. Intermediate E:/godot/qa/mv49-art05-1798590764535 had an icons_source.svg ThorVG import error, absent in baseline and final. No SVG edits.
Reproduce with python -B tests/beta_sprint/mv49_art05/run.py and a fresh E:/godot/qa/mv49-art05-* output path for each revision using the same harness. Pass both directories in order to compare.py (Pillow). Packaged build, other GPUs, gameplay and human acceptance not run.
