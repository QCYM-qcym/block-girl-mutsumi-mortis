# MV80 Art05 / L01–L05 backend comparison

Base 756b9d4c25a79fb9d76fcc3a571afe70c58fdd5f. Only tests. No material, asset, renderer or project changes.

Run python -B run.py E:/godot/qa/mv80-art05-NEW then python -B review.py with that directory. Windows isolated desktop, temp profile, pinned official Godot 4.7.2, Pillow and NumPy. Evidence E:/godot/qa/mv80-art05-1798675194308 contains 80 native PNGs, scenes0/1.png overview, world0/1.png detail and regions.csv. Left GL Compatibility, right Forward+ D3D12. World 0 Surface, 1 Inner. Index 0–3 clockwise starting north.

40/40 pairs match tag, rounded actor and Surface goal screen coordinates, camera size and background phase. Spawn, normal motion, fixed simulation 60, 960×720, settled frames after native rotations and shift. No runtime/import errors. Does not cover other resolutions, hardware, motion transitions or traversal.

No obvious material loss or incorrect world palette. GL hair has stronger highlights in west view and more cyan in Inner. Eyes, navy fabric and dark cap still distinguishable. GL ivory stones are warmer with deeper pier shadows. D3D12 entrance pillars and device look paler against fog, especially L02 north. Inner roads read bluer on GL, slate on D3D12. Both retain readable connections and goal glyphs. No color correction proposed.

Mean absolute RGB delta on 0–255 screenshots: actor center 7.28, goal location 16.09, sky 0.37, water 0.42. Largest goal-location difference 37.32 on L01 Surface west. Regions are square screen samples including shadows and adjacent geometry, not isolated materials. Goal location uses Surface coordinates even when absent in Inner (L02/L04). Detail crops may pad outside viewport. Review native captures for actual visibility.
