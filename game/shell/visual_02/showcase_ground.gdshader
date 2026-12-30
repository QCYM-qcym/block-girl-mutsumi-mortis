shader_type spatial;
render_mode diffuse_burley, specular_disabled;

uniform vec4 ground_color : source_color;
uniform vec4 haze_color : source_color;
uniform vec2 contact_center;
varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Sky, ridges and aqueduct share height units in the orthographic window.
float ridge(float x) {
	return 0.024 * sin(x * 12.0) + 0.011 * sin(x * 31.0 + 1.5)
		+ 0.005 * sin(x * 62.0);
}

float aqueduct(vec2 p, float blur) {
	float x = abs(fract(p.x) - 0.5);
	float arch = length(vec2(x, min(p.y - 0.59, 0.0)));
	float spandrel = smoothstep(0.386 - blur, 0.386 + blur, arch);
	float deck = smoothstep(-blur, blur, p.y);
	float cap = 1.0 - smoothstep(0.05 - blur, 0.05 + blur, abs(p.y));
	return max(deck * spandrel, cap);
}

float campanile(vec2 p) {
	float x = abs(p.x);
	float body = max(x - 0.023, -p.y);
	float roof = max(x - 0.032 + abs(p.y) * 0.65, p.y);
	float trim = max(x - 0.029, abs(p.y - 0.042) - 0.004);
	float slit = length(vec2(x - 0.010, max(abs(p.y - 0.022) - 0.007, 0.0)));
	return (1.0 - smoothstep(-0.003, 0.003, min(body, min(roof, trim))))
		* smoothstep(0.003, 0.009, slit);
}

// Painted sky marks are static and restricted to the visible window strip.
float fleck(vec2 cell) {
	vec3 h = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	h += dot(h, h.yzx + 33.33);
	return fract((h.x + h.y) * h.z);
}

float limb(vec2 point, vec2 start, vec2 tip, float width) {
	vec2 axis = tip - start;
	float t = clamp(dot(point - start, axis) / dot(axis, axis), 0.0, 1.0);
	float d = length(point - start - axis * t);
	return 1.0 - smoothstep(0.0, 0.003, d - width * (1.0 - t));
}

float leaves(vec2 p) {
	vec2 tile = vec2(p.x + p.y * 0.53, p.y - p.x * 0.38) * vec2(68.0, 102.0);
	float seed = fleck(floor(tile));
	vec2 q = fract(tile) - 0.5;
	q += (vec2(seed, fract(seed * 9.13)) - 0.5) * 0.46;
	q.y += q.x * (seed - 0.5) * 1.6;
	return (1.0 - smoothstep(0.085, 0.405, length(q))) * smoothstep(0.18, 0.55, seed);
}

float star(vec2 q) {
	q = abs(q);
	return 1.0 - smoothstep(0.005, 0.009, max(q.x, q.y) + 3.4 * min(q.x, q.y));
}

void fragment() {
	// Orthographic stage: frame the projections in units of viewport height.
	vec2 uv = SCREEN_UV;
	vec2 p = (uv - vec2(0.67, 0.0)) * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// The two authored green channels arrive as sRGB (0.196 and 0.792).
	float day = smoothstep(0.30, 0.60, ground_color.g);
#else
	float day = smoothstep(0.08, 0.32, ground_color.g);
#endif
	float x = (uv.x - 0.32) * VIEWPORT_SIZE.x / VIEWPORT_SIZE.y;
	float y = uv.y;
	vec3 sky = mix(vec3(0.043, 0.057, 0.123), vec3(0.096, 0.183, 0.195), day);
	vec3 glow = mix(vec3(0.225, 0.207, 0.356), vec3(0.56, 0.475, 0.301), day);
	vec3 deep = mix(vec3(0.013, 0.016, 0.040), vec3(0.029, 0.061, 0.067), day);
	vec2 sun_pos = vec2(x - 0.035, y - 0.158);
	float radius = length(sun_pos);
	float haze = smoothstep(0.04, 0.38, y);
	vec3 vista = sky * (0.74 + haze * 0.9);
	vista += glow * (0.44 * exp(-radius * 7.0) + 0.36 * exp(-radius * 24.0));
	if (y < 0.34 && x > -0.23 && x < 0.23) {
		float disc = 1.0 - smoothstep(0.021, 0.024, radius);
		if (day > 0.5) {
			vista += vec3(0.34, 0.16, 0.041) * disc;
			float shaft = x + 0.75 * y - 0.15;
			vista += glow * 0.23 * (1.0 - smoothstep(0.0, 0.072, abs(shaft)));
		} else {
			float moon = disc * smoothstep(0.018, 0.021, length(sun_pos - vec2(0.010, -0.007)));
			vec2 tile = vec2(x, y) * 25.0;
			float seed = fleck(floor(tile));
			vec2 dust = fract(tile) - vec2(0.22 + 0.56 * seed, fract(seed * 7.0));
			float stars = (1.0 - smoothstep(0.0, 0.066, length(dust))) * step(0.53, seed);
			stars += star(vec2(x + 0.042, y - 0.126)) + star(vec2(x - 0.097, y - 0.205));
			vista += vec3(0.47, 0.54, 0.72) * (moon + stars * 0.55 * smoothstep(0.025, 0.038, radius));
			float drift = y - 0.207 + x * 0.19 + 0.36 * ridge(x * 1.6);
			float cloud = 1.0 - smoothstep(0.0, 0.038, abs(drift));
			float strand = 1.0 - smoothstep(0.0, 0.009, abs(drift + 0.019));
			vista += glow * (0.53 * cloud + 0.32 * strand) * smoothstep(-0.19, 0.035, x);
		}
	}

	float hills = smoothstep(0.272, 0.29, y + ridge(x));
	vista = mix(vista, sky, hills * 0.51);
	float distant = aqueduct(vec2(x + 0.027, y - 0.311 + x * 0.067) / 0.066, 0.056);
	float tower = max(campanile(vec2(x + 0.061, y - 0.219)),
		campanile(vec2(x + 0.114, y - 0.25) * 0.8));
	vista = mix(vista, sky * 0.66, max(tower, distant) * 0.58);
	float mist = smoothstep(0.31, 0.44, y + ridge(x + 0.3));
	vista = mix(vista, sky + glow * 0.42, mist * 0.87);

	vec2 pier = vec2(x - 0.007, y - 0.438 - x * 0.105);
	float deck = pier.y;
	float bridge = aqueduct(pier / 0.145, 0.023);
	float post = abs(fract(pier.x / 0.145 + 0.5) - 0.5);
	float rail = 1.0 - smoothstep(0.001, 0.004, abs(deck + 0.028));
	float finial = 1.0 - smoothstep(0.025, 0.055, post);
	float baluster = 1.0 - smoothstep(0.07, 0.19, abs(fract(post * 6.0 + 0.5) - 0.5));
	float fence = max(rail, max(finial, baluster * 0.63) * smoothstep(-0.04, -0.028, deck));
	bridge = max(bridge, fence * (1.0 - smoothstep(-0.006, 0.0, deck)));
	vista = mix(vista, deep, bridge * 0.70);
	vista += glow * 0.29 * (1.0 - smoothstep(0.001, 0.005, abs(deck + 0.008)));
	vista = mix(vista, sky * 0.65, smoothstep(0.49, 0.72, y));

	// Near bough in silhouette, with a warm broken rim above the tower.
	if (day > 0.5 && y < 0.34 && x > -0.23 && x < 0.0) {
		vec2 q = vec2(x, y);
		float bough = limb(q, vec2(-0.212, 0.309), vec2(-0.123, 0.168), 0.009);
		bough = max(bough, limb(q, vec2(-0.133, 0.184), vec2(-0.043, 0.126), 0.006));
		bough = max(bough, limb(q, vec2(-0.149, 0.218), vec2(-0.144, 0.132), 0.005));
		float edge = min(length(q - vec2(-0.165, 0.175)) - 0.061,
			min(length(q - vec2(-0.101, 0.120)) - 0.046, length(q - vec2(-0.049, 0.119)) - 0.027));
		float scatter = leaves(q) + 0.74 * leaves(q * 1.31 + 0.5);
		float canopy = 1.0 - smoothstep(-0.032, 0.016, edge);
		float tips = scatter * (1.0 - smoothstep(0.0, 0.025, edge));
		vista = mix(vista, deep * vec3(0.83, 1.21, 0.87), max(bough, max(canopy * 0.82, min(tips, 1.0))));
		vista += vec3(0.24, 0.23, 0.075) * tips * smoothstep(-0.013, 0.017, edge);
	}

	// Recessed arches, paired stone mouldings and a shaded centre mullion.
	float pane = abs(mod(x + 0.245, 0.49) - 0.245);
	float arch = length(vec2(pane, min(y - 0.264, 0.0)));
	float aperture = 1.0 - smoothstep(0.196, 0.204, arch);
	float bevel = 1.0 - smoothstep(0.001, 0.005, abs(arch - 0.215));
	float mullion = smoothstep(0.003, 0.009, pane);
	float bar = smoothstep(0.002, 0.007, abs(y - 0.356));
	vec3 frame = deep + sky * (0.15 + bevel * 0.51);
	vec3 color = mix(frame, vista, aperture * (0.08 + 0.92 * bar * mullion));

	// Soft penumbra over the sill and the stone floor.
	float ray = abs(mod(x + y * 0.41 + 0.245, 0.49) - 0.245);
	float sun = smoothstep(0.001, 0.031, ray) * (1.0 - smoothstep(0.156, 0.213, ray));
	color += glow * exp(-radius * 5.0) * (0.09 + 0.29 * sun);
	float focus = smoothstep(0.08, 0.34, uv.x) * (1.0 - smoothstep(0.35, 0.54, uv.x));
	vec3 wash = sky * (0.68 + 0.59 * haze);
	wash += (1.0 - day) * glow * 0.25 * exp(-dot(p, p) * 5.0);
	color = mix(wash, color, 0.16 + 0.84 * focus);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Procedural sky and window light are linear. GLES3 shades in sRGB.
	// Convert before mixing the already source_color-managed stone.
	color = mix(12.92 * color, 1.055 * pow(color, vec3(1.0 / 2.4)) - 0.055,
		step(vec3(0.0031308), color));
#endif
	// The foreground is lit stone. Retain the actor's contact and cast shadows.
	vec2 local = (world_position.xz - contact_center) / vec2(1.65, 1.15);
	float contact = exp(-dot(local, local) * 1.6);
	float floor_mix = smoothstep(0.68, 0.90, uv.y);
	vec3 stone = mix(ground_color.rgb, haze_color.rgb, 0.18);
	stone *= (0.51 + 0.25 * sun) * (1.0 - contact * 0.24);
	color = mix(color, stone, floor_mix);
	float grain = fract(52.982 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711, 0.00584))));
	ALBEDO = color * (0.977 + grain * 0.046);
	ROUGHNESS = 1.0;
}
