shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

// Original procedural scenery; no sampled screen, depth, texture or external art.
// phase is owned by the Node, so pause/reduced motion cannot leave shader motion.
uniform float phase = 0.0;
uniform float inner_world : hint_range(0.0, 1.0) = 0.0;
uniform vec4 shore_profile = vec4(0.08,0.09,0.29,0.25);
uniform float aspect_ratio = 1.777778;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Hash the integer lattice directly. Adjacent water cells must share
// identical corners even when the driver contracts multiply-adds.
float water_seed(vec2 cell) {
	uvec2 id = uvec2(ivec2(cell));
	uint h = id.x * 1597334677u + id.y * 3812015801u;
	h = (h ^ (h >> 16u)) * 2246822519u;
	return float(h ^ (h >> 13u)) * (1.0 / 4294967296.0);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(water_seed(i), water_seed(i + vec2(1.0, 0.0)), u.x),
		mix(water_seed(i + vec2(0.0, 1.0)), water_seed(i + vec2(1.0)), u.x), u.y);
}

// Bell towers, measured in viewport heights. Local y runs upwards from the
// mist. The paired lancets are cut out of the silhouette, never solid paths.
float bell_tower(vec2 v, float night) {
	float blur = 0.009;
	float x = abs(v.x);
	float shaft = 0.102 - v.y * 0.022;
	float profile = max(x - shaft, v.y - 0.68);
	profile = min(profile, max(x - 0.111, abs(v.y - 0.665) - 0.019));
	float slit = max(abs(abs(v.x) - 0.039) - 0.022, abs(v.y - 0.568) - 0.054);
	profile = max(profile, -slit);
	// A detached, slightly displaced lantern in Inner.
	vec2 lantern = v - vec2(0.034,0.062) * night;
	float u = abs(lantern.x);
	float crown = max(u - 0.091, abs(lantern.y - 0.774) - 0.094);
	float arch = max(length(vec2(abs(u - 0.039),max(lantern.y - 0.796,0.0))) - 0.026,
		0.707 - lantern.y);
	crown = max(crown, -arch);
	crown = min(crown, max(u - 0.11,abs(lantern.y - 0.869) - 0.015));
	float dome = length(vec2(u, (lantern.y - 0.875)*0.88)) - 0.086;
	crown = min(crown, max(dome,0.875 - lantern.y));
	crown = min(crown, max(u - 0.008, abs(lantern.y - 0.988) - 0.044));
	return 1.0 - smoothstep(-blur,blur,min(profile,crown));
}

// Irregular spires in a grove. One silhouette per cell, without a level top.
float grove(vec2 v, float seed) {
	float id = floor(v.x);
	float h = hash21(vec2(id, seed));
	float y = v.y / (0.39 + 0.59 * h);
	float x = abs(fract(v.x) - 0.5 + 0.12 * sin(id * 4.2) + 0.035 * sin(21.0*y + id));
	float width = (0.23 + 0.12*h) * (1.0 - smoothstep(0.19,1.0,y));
	return (1.0 - smoothstep(width-0.07,width+0.07,x)) * (1.0-smoothstep(0.89,1.0,y));
}

vec3 shore(vec3 sky, vec2 uv, float night, float clock_phase) {
	float left = 1.0 - step(0.5,uv.x);
	float side = min(uv.x,1.0-uv.x);
	float fade = 1.0 - smoothstep(0.09,0.285,side);
	float x = side * aspect_ratio;
	float tower_x = mix(shore_profile.y,shore_profile.x,left)*aspect_ratio;
	float height = mix(shore_profile.w,shore_profile.z,left);
	float bank = 0.715 + 0.022*left + 0.013*sin(14.0*x + left + 12.0*height);
	float water = smoothstep(bank-0.005,bank+0.006,uv.y);
	float depth = abs(uv.y-bank);
	// Broken reflections stay inside the haze and dissolve before the HUD.
	float ripple = sin(uv.y*398.0 + 2.0*sin(x*38.0+clock_phase*0.11));
	x += water * (0.005+depth*0.08) * ripple;
	float y = depth * mix(1.0,1.65,water);
	float hill = 0.065 + height*0.33 + 0.044*sin(x*11.0+left*3.0) + 0.013*sin(x*39.0);
	float distant = 1.0-smoothstep(hill-0.032,hill+0.014,y);
	float cluster = 0.055+0.016*sin(x*21.0+left);
	float trees = grove(vec2(x*39.0,(y-cluster)/0.115),3.0+left+height*40.0);
	float near_bank = 1.0-smoothstep(cluster-0.02,cluster+0.012,y);
	float tower = bell_tower(vec2(x-tower_x,y)/height,night);
	float echo = bell_tower(vec2(x-tower_x-0.084,y)/(height*0.64),night);
	vec3 ink = mix(vec3(0.085,0.235,0.235),vec3(0.047,0.056,0.15),night);
	vec3 air = mix(vec3(0.75,0.795,0.655),vec3(0.385,0.398,0.595),night);
	float veil = 0.5+0.5*sin(52.0*y + 13.0*x + clock_phase*0.072 + left);
	vec3 result = mix(sky,ink,0.18*distant);
	result = mix(result,ink,0.19*echo*smoothstep(0.235,0.31,height)+0.35*tower);
	result = mix(result,air,0.25*(1.0-smoothstep(0.02,0.25,y))*veil);
	result = mix(result,ink,0.43*max(trees,near_bank));
	float mist = 1.0-smoothstep(0.0,0.103,y);
	result = mix(result,air,mist*0.39);
	return mix(sky,result,fade*mix(1.0,0.37+0.13*ripple,water)*(1.0-smoothstep(0.77,0.88,uv.y)));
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

	float halo = exp(-radius * radius * 48.0) * mix(0.045, 0.10, night);
	color += vec3(0.48, 0.55, 0.62) * halo;
	float disc = 1.0 - smoothstep(0.027, 0.030, radius);
	color = mix(color, mix(vec3(0.63, 0.71, 0.65), vec3(0.66, 0.68, 0.76), night), disc * mix(0.30, 0.75, night));

	// Dawn light through marine fog. A shaded limb gives Inner a silver arc.
	float limb = 1.0 - smoothstep(0.023,0.026,length(moon+vec2(0.009,0.006)));
	color = mix(color, vec3(0.146,0.166,0.274), night*disc*limb*0.84);
	color += vec3(0.094,0.071,0.038) * (1.0-night) * exp(-radius*radius*11.0);

	// The foreground is a wash of open water. Reuse both mist fields so
	// there is no continuous rim, bank or false platform under the puzzle.
	if (uv.y > 0.58) {
		float a = noise(vec2(p.x * 2.2 - phase * 0.006, uv.y * 5.0));
		float b = noise(vec2(p.x * 3.1 + phase * 0.003, uv.y * 7.0 + 8.0));
		float lake = smoothstep(0.695, 0.875, uv.y + (a - 0.5) * 0.047);
		vec3 deep = mix(vec3(0.148,0.312,0.322),vec3(0.078,0.098,0.19),night);
		color = mix(color,deep,lake*(0.51+0.26*b));
		float fog = (uv.y - 0.755 - (a-0.5)*0.042)*14.0;
		color = mix(color,mix(vec3(0.60,0.71,0.66),vec3(0.39,0.42,0.56),night),
			0.115*exp(-fog*fog));
	}

	if (uv.y > 0.255 && uv.y < 0.88 && abs(uv.x-0.5) > 0.215) {
		color = shore(color,uv,night,phase);
	}

	// Broken horizontal glints. Use a single stretched noise field only
	// below the mist. The soft column tracks the disc across aspect ratios.
	if (uv.y > 0.70 && uv.y < 0.95) {
		float depth = smoothstep(0.70,0.80,uv.y)*(1.0-smoothstep(0.855,0.95,uv.y));
		float side = smoothstep(0.12,0.44,abs(uv.x-0.5));
		float spread = 0.038 + (uv.y-0.70)*0.42;
		float dx = moon.x / spread;
		float column = 1.0/(1.0+dx*dx);
		float row = uv.y*114.0 + phase*0.052;
		float wave = noise(vec2(p.x*16.0 + 0.52*sin(row*0.86 + phase*0.19),row));
		float flash = smoothstep(0.60,0.93,wave);
		vec3 silver = mix(vec3(0.96,0.86,0.63),vec3(0.60,0.72,1.0),night);

		// Broad reflected sky and a few soft crests in the existing glint field.
		float bend = noise(vec2(p.x*4.7+wave*0.08, row*0.15+2.6));
		float detail = noise(vec2(p.x*23.7+bend*2.8, row*1.91+wave*1.5));
		float crest = smoothstep(0.69,0.92,detail)*smoothstep(0.27,0.74,bend);
		float pool = smoothstep(0.08,0.39,abs(uv.x-0.5));
		color += depth*pool*(silver*((0.047+0.093*column)*crest+0.036*column)
			+ (bend-0.54)*0.050);

		color += depth * (silver * (0.019+0.128*flash)*column
			+ (wave-0.5)*(0.008+0.043*side));
	}

	// Sparse deterministic dust, dimmed in the central play area.
	vec2 dust_uv = p * 28.0 + vec2(phase * 0.016, -phase * 0.023);
	vec2 cell = floor(dust_uv);
	float seed = hash21(cell);
	vec2 offset = vec2(hash21(cell + 19.0), hash21(cell + 47.0));
	float dot_radius = length(fract(dust_uv) - (0.18 + offset * 0.64));
	float dust = (1.0 - smoothstep(0.015, 0.055, dot_radius)) * step(0.968, seed);
	// Give only a few existing shore motes a larger, softly lit envelope.
	// The same moving cell drives core and halo, including frozen frames.
	if (seed > 0.944 && uv.y > 0.59 && abs(uv.x-0.5) > 0.23) {
		float banks = smoothstep(0.23,0.39,abs(uv.x-0.5)) * smoothstep(0.59,0.72,uv.y)
			* (1.0-smoothstep(0.84,0.94,uv.y));
		float glow = 1.0-smoothstep(0.0,0.17,dot_radius);
		float point = 1.0-smoothstep(0.018,0.073,dot_radius);
		color += mix(vec3(1.0,0.83,0.48),vec3(0.64,0.80,1.0),night)
			* banks * (0.05*glow+0.18*point) * (0.79+0.21*sin(phase*0.56+seed*158.0));
	}
	float margin = smoothstep(0.2, 0.52, abs(uv.x - 0.5)) + smoothstep(0.26, 0.45, abs(uv.y - 0.48));
	color += mix(vec3(0.41, 0.57, 0.48), vec3(0.46, 0.49, 0.67), night) * dust * clamp(margin, 0.1, 0.6);
	float vignette = smoothstep(0.25, 0.82, length((uv - 0.5) * vec2(0.8, 1.0)));
	color *= 1.0 - vignette * 0.15;
	// The existing HUD has dark controls at the bottom, without a panel.
	// Keep that quiet strip light enough in both worlds, without touching UI.
	float lower_haze = smoothstep(0.845, 0.965, uv.y);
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
