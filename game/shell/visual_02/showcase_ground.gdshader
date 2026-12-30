shader_type spatial;
render_mode diffuse_burley, specular_disabled;

uniform vec4 ground_color : source_color;
uniform vec4 haze_color : source_color;
uniform vec2 contact_center;
varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// Soft projection of a round-headed window with a radial fanlight.
float window_light(vec2 p) {
	float x = abs(p.x);
	float arch = length(vec2(x, min(p.y, 0.0)));
	float opening = 1.0 - smoothstep(0.165, 0.193, arch);
	float spoke = abs(x - abs(p.y));
	float fan = mix(spoke, abs(x - 0.092), smoothstep(-0.02, 0.02, p.y));
	float frame = min(min(x, fan), min(abs(p.y), abs(p.y - 0.255)));
	return opening * (0.14 + 0.86 * smoothstep(0.002, 0.022, frame));
}

// Repeated piers and a narrow coping line, softened with distance.
float arcade(vec2 p, float blur) {
	float x = abs(fract(p.x) - 0.5);
	float opening = length(vec2(x, min(p.y - 0.56, 0.0)));
	float wall = smoothstep(0.38 - blur, 0.38 + blur, opening);
	float cap = 1.0 - smoothstep(0.06 - blur, 0.06 + blur, abs(p.y));
	return max(wall * smoothstep(-blur, blur, p.y), cap);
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
	vec2 pane = vec2(p.x + 0.19 * uv.y, uv.y - 0.242);
	pane.x = mod(pane.x + 0.235, 0.47) - 0.235;
	float sun = window_light(pane);
	// Fade the projection across the controls and keep a cool band behind white hair.
	float mask = smoothstep(0.09, 0.39, uv.x) * (1.0 - smoothstep(0.39, 0.62, uv.x));
	sun *= mix(0.24, 0.82, mask);
	float mist = smoothstep(0.02, 0.68, uv.y);
	vec3 sky = mix(vec3(0.036, 0.044, 0.093), vec3(0.098, 0.176, 0.177), day);
	vec3 light = mix(vec3(0.051, 0.066, 0.112), vec3(0.188, 0.175, 0.112), day);
	vec3 color = sky * (0.67 + 0.66 * mist);
	float halo = exp(-dot(p * vec2(2.2, 3.0), p * vec2(2.2, 3.0)));
	color += (1.0 - day) * halo * vec3(0.042, 0.056, 0.084);
	color += light * sun * (1.0 - smoothstep(0.26, 0.63, uv.y));
	float far = arcade((p + vec2(0.02, -0.39)) / 0.102, 0.049);
	float near = arcade((p + vec2(0.16, -0.50)) / 0.165, 0.026);
	color *= 1.0 - (0.18 * far + 0.32 * near) * (1.0 - smoothstep(0.53, 0.76, uv.y));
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
