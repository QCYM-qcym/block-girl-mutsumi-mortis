shader_type spatial;
render_mode blend_mix, depth_draw_never;
uniform vec4 stone_color : source_color = vec4(0.54,0.58,0.66,1.0);
uniform bool landing = false;
uniform bool occupied = false;
varying vec3 local_pos;
varying vec3 local_normal;

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	bool top = local_normal.y > 0.5;
	vec2 p = top ? local_pos.xz : (abs(local_normal.x) > 0.5 ? local_pos.zy : local_pos.xy);
	float aa = max(fwidth(p.x), fwidth(p.y));
	float edge = top ? max(abs(p.x), abs(p.y)) : p.y;
	float rim = smoothstep(0.462-aa, 0.492+aa, edge);
	float seam = 1.0-smoothstep(0.0, 0.022+aa, abs(edge-(top ? 0.427 : 0.331)));
	float grain = sin(15.0*p.x + sin(11.0*p.y))*sin(17.0*p.y);
	vec3 stone = stone_color.rgb;
	if (landing) {
		// Muted honey stone, with a dark reveal and a recessed collar.
		stone = OUTPUT_IS_SRGB ? vec3(0.79,0.69,0.43) : vec3(0.54,0.38,0.13);
		if (occupied && !top) {
			float band = 1.0-smoothstep(0.056-aa,0.071+aa,abs(p.y-0.23));
			stone = mix(stone, vec3(0.115,0.18,0.19),band);
		}
	}
	ALBEDO = stone*(1.0 + 0.012*grain + 0.09*rim - 0.20*seam);
	SPECULAR = 0.12;
	ROUGHNESS = 0.92;
	ALPHA = 1.0;
}
