shader_type spatial;
render_mode unshaded, shadows_disabled;

uniform vec4 enamel : source_color;
uniform vec4 rim : source_color = vec4(0.19, 0.23, 0.29, 1.0);
varying vec2 plate;
varying float outward;

void vertex() {
	// Host BoxMesh is 0.55 wide. Its UVs are atlas coordinates.
	plate = VERTEX.xy / 0.275;
	outward = -NORMAL.z;
}

void fragment() {
	vec2 q = abs(plate) - vec2(0.68);
	float d = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - 0.30;
	float aa = clamp(fwidth(d) * 0.55, 0.015, 0.10);
	if (outward < 0.5 || d > 0.0) {
		discard;
	}
	vec3 glaze = enamel.rgb * (0.94 + 0.09 * plate.y);
	float lip = 1.0 - smoothstep(0.015, 0.055 + aa, abs(d + 0.17));
	glaze = mix(glaze, vec3(1.0), lip * 0.50);
	ALBEDO = mix(glaze, rim.rgb, smoothstep(-0.095 - aa, -0.095 + aa, d));
}
