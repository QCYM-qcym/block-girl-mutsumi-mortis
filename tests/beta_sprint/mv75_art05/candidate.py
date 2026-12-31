"""MV75 visual study. Patch only a newly copied QA project."""
from pathlib import Path

SKY = """
	// Wide atmospheric washes, broken softly around the disc.
	if (uv.y < 0.55) {
		float band = noise(vec2(p.x*3.5+4.2, uv.y*9.0+p.x*0.8));
		float drift = noise(vec2(p.x*6.8+1.9, uv.y*24.0+band*2.1));
		float veil = smoothstep(0.30,0.82,band*0.71+drift*0.29);
		float light = exp(-dot(moon,moon)*7.0);
		float edge = 1.0-smoothstep(0.30,0.55,uv.y);
		vec3 warmth = mix(vec3(0.98,0.80,0.51),vec3(0.61,0.64,1.0),night);
		color += edge*(warmth*(0.095*light*veil+0.038*(veil-0.5))-top*0.11*(1.0-light));
	}
"""

WATER = """
		// Broad reflected sky and a few soft crests in the existing glint field.
		float bend = noise(vec2(p.x*4.7+wave*0.08, row*0.15+2.6));
		float detail = noise(vec2(p.x*23.7+bend*2.8, row*1.91+wave*1.5));
		float crest = smoothstep(0.69,0.92,detail)*smoothstep(0.27,0.74,bend);
		float pool = smoothstep(0.08,0.39,abs(uv.x-0.5));
		color += depth*pool*(silver*((0.047+0.093*column)*crest+0.036*column)
			+ (bend-0.54)*0.050);
"""

def apply(project):
    project = project.resolve()
    assert project.name == "project" and project.parent.name.startswith("mv75-art05-")
    assert project.parent.parent == Path("E:/godot/qa")
    file = project/"game/levels/mutsumi/spatial_chapter/visuals/world_atmosphere.gdshader"
    assert file.resolve().is_relative_to(project)
    source = file.read_text(encoding="utf8")
    for anchor, code in [("float halo =",SKY),("color += depth * (silver",WATER)]:
        assert source.count(anchor)==1
        source=source.replace(anchor,code+"\n\t"+anchor)
    file.write_text(source,encoding="utf8")
