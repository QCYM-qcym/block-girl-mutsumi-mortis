shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform vec4 enamel : source_color;
uniform vec4 rim : source_color = vec4(0.25, 0.32, 0.42, 1.0);
varying vec2 plate;
varying float outward;

void vertex() {
	// Host BoxMesh is 0.55 wide. Its UVs are atlas coordinates.
	plate = VERTEX.xy / 0.275;
	outward = -NORMAL.z;
}

void fragment() {
	vec2 q = abs(plate) - vec2(0.56);
	float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - 0.42;
	float aa = clamp(fwidth(d) * 0.55, 0.015, 0.10);
	if (outward < 0.5 || d > 0.0) {
		discard;
	}
	// Milk-glass centre and a slim rolled edge, fixed to the local face.
	vec3 glaze = mix(enamel.rgb, vec3(1.0), 0.17 + 0.06 * plate.y);
	float lip = 1.0 - smoothstep(0.0, 0.065 + aa, abs(d + 0.14));
	glaze = mix(glaze, vec3(1.0), lip * (0.48 + 0.24 * plate.y));
	vec3 edge = mix(rim.rgb, enamel.rgb, 0.12);
	ALBEDO = mix(glaze, edge, smoothstep(-0.073 - aa, -0.073 + aa, d));
}
