shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

// Original procedural scenery; no sampled screen, depth, texture or external art.
// phase is owned by the Node, so pause/reduced motion cannot leave shader motion.
uniform float phase = 0.0;
uniform float inner_world : hint_range(0.0, 1.0) = 0.0;
uniform float aspect_ratio = 1.777778;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0)), u.x), u.y);
}

void fragment() {
	vec2 uv = UV;
	vec2 p = vec2(uv.x * aspect_ratio, uv.y);
	float night = inner_world;
	vec3 top = mix(vec3(0.155, 0.265, 0.285), vec3(0.075, 0.092, 0.170), night);
	vec3 horizon = mix(vec3(0.39, 0.53, 0.51), vec3(0.23, 0.245, 0.365), night);
	vec3 bottom = mix(vec3(0.18, 0.34, 0.35), vec3(0.115, 0.145, 0.25), night);
	vec3 color = mix(top, horizon, smoothstep(0.0, 0.76, uv.y));
	color = mix(color, bottom, smoothstep(0.77, 1.0, uv.y));

	// Moon and broad halo stay in the upper margin, away from the puzzle.
	vec2 moon = p - vec2(aspect_ratio * 0.81, 0.30);
	float radius = length(moon);
	float halo = exp(-radius * radius * 48.0) * mix(0.045, 0.10, night);
	color += vec3(0.48, 0.55, 0.62) * halo;
	float disc = 1.0 - smoothstep(0.027, 0.030, radius);
	color = mix(color, mix(vec3(0.63, 0.71, 0.65), vec3(0.66, 0.68, 0.76), night), disc * mix(0.30, 0.75, night));

	// Quiet ridgelines at three distances, restricted to the lower margin.
	float far_ridge = 0.76 + sin(p.x * 4.0 + 0.8) * 0.026 + sin(p.x * 10.5) * 0.014;
	float mid_ridge = 0.84 + sin(p.x * 5.2 + 2.0) * 0.028 + sin(p.x * 13.0) * 0.011;
	float near_ridge = 0.94 + sin(p.x * 3.0 + 1.0) * 0.032;
	color = mix(color, mix(vec3(0.25, 0.40, 0.40), vec3(0.18, 0.20, 0.31), night), smoothstep(far_ridge, far_ridge + 0.018, uv.y) * 0.52);
	color = mix(color, mix(vec3(0.19, 0.34, 0.35), vec3(0.13, 0.155, 0.26), night), smoothstep(mid_ridge, mid_ridge + 0.012, uv.y) * 0.66);
	color = mix(color, mix(vec3(0.14, 0.275, 0.29), vec3(0.085, 0.115, 0.205), night), smoothstep(near_ridge, near_ridge + 0.009, uv.y) * 0.7);

	// Two slow, broad mist bands; not volumetric fog over the subject.
	float mist_a = noise(vec2(p.x * 2.2 - phase * 0.006, uv.y * 5.0));
	float mist_b = noise(vec2(p.x * 3.1 + phase * 0.003, uv.y * 7.0 + 8.0));
	float mist = exp(-pow((uv.y - 0.77 - (mist_a - 0.5) * 0.065) * 18.0, 2.0));
	mist += exp(-pow((uv.y - 0.91 - (mist_b - 0.5) * 0.04) * 24.0, 2.0)) * 0.45;
	color = mix(color, mix(vec3(0.52, 0.66, 0.62), vec3(0.37, 0.39, 0.53), night), mist * 0.12);

	// Sparse deterministic dust, dimmed in the central play area.
	vec2 dust_uv = p * 28.0 + vec2(phase * 0.016, -phase * 0.023);
	vec2 cell = floor(dust_uv);
	float seed = hash21(cell);
	vec2 offset = vec2(hash21(cell + 19.0), hash21(cell + 47.0));
	float dot_radius = length(fract(dust_uv) - (0.18 + offset * 0.64));
	float dust = (1.0 - smoothstep(0.015, 0.055, dot_radius)) * step(0.968, seed);
	float margin = smoothstep(0.2, 0.52, abs(uv.x - 0.5)) + smoothstep(0.26, 0.45, abs(uv.y - 0.48));
	color += mix(vec3(0.41, 0.57, 0.48), vec3(0.46, 0.49, 0.67), night) * dust * clamp(margin, 0.1, 0.6);
	float vignette = smoothstep(0.25, 0.82, length((uv - 0.5) * vec2(0.8, 1.0)));
	color *= 1.0 - vignette * 0.15;
	// The existing HUD has dark controls at the bottom, without a panel.
	// Keep that quiet strip light enough in both worlds, without touching UI.
	float lower_haze = smoothstep(0.84, 0.94, uv.y);
	color = mix(color, mix(vec3(0.43, 0.55, 0.53), vec3(0.43, 0.46, 0.56), night), lower_haze * 0.86);
	// Subtle fixed grain avoids bands, without temporal noise.
	color += (hash21(floor(uv * vec2(1920.0, 1080.0))) - 0.5) / 700.0;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// The palette and all blends above are linear. Compatibility expects
	// display-space albedo here. Encode only the final unshaded backdrop.
	vec3 c = clamp(color, vec3(0.0), vec3(1.0));
	ALBEDO = mix(12.92 * c, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055,
			step(vec3(0.0031308), c));
#else
	ALBEDO = color;
#endif
}
