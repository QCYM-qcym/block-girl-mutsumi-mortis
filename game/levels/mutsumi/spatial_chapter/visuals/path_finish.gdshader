shader_type spatial;
render_mode blend_mix, depth_draw_never;
uniform bool inner_world = false;
varying vec3 local_position;
varying vec3 local_normal;
void vertex() { local_position = VERTEX; local_normal = NORMAL; }
void fragment() {
    bool top = local_normal.y > 0.5;
    vec2 p = top ? local_position.xz : (abs(local_normal.x)>0.5 ? local_position.zy : local_position.xy);
    // Analytic, pixel-filtered tooling: no texture, silhouette or walk-plane change.
    float aa = max(fwidth(p.x), fwidth(p.y));
    float edge = max(abs(p.x), abs(p.y));
    float inset = smoothstep(0.429-aa,0.439+aa,edge)*(1.0-smoothstep(0.454-aa,0.464+aa,edge));
    float rim = smoothstep(0.476-aa,0.497+aa,edge);
    float grain = sin(p.x*27.0+sin(p.y*19.0))*sin(p.y*31.0);
    float grain_fade = 1.0-smoothstep(0.018,0.055,aa);
    vec3 stone = inner_world ? vec3(0.63,0.61,0.66) : vec3(0.79,0.77,0.69);
    vec3 wall = inner_world ? vec3(0.39,0.37,0.45) : vec3(0.43,0.51,0.49);
    vec3 trim = inner_world ? vec3(0.47,0.44,0.52) : vec3(0.53,0.59,0.55);
    // Quiet inset on the tread; the bright outer lip keeps the landing silhouette clear.
    // Linear albedo budget for the authored lights on both renderers.
    // The old near-white albedo clipped before its fine tooling could be seen.
    // Compatibility lights this shader in its sRGB output path; use its
    // measured pastel budget rather than darkening it by the linear factor.
    vec3 tread_stone = OUTPUT_IS_SRGB
        ? (inner_world ? vec3(0.58,0.58,0.66) : vec3(0.65,0.68,0.64))
        : stone * 0.38;
    vec3 tread = mix(tread_stone,tread_stone*0.64,inset*0.68);
    tread = mix(tread,tread_stone*1.12,rim*0.55);
    // A dressed cap, narrow shadow joint, and darker foot give the wall real visual weight.
    float height = clamp(local_position.y+0.5,0.0,1.0);
    float cap = smoothstep(0.315-aa,0.345+aa,local_position.y);
    float joint = 1.0-smoothstep(0.008+aa,0.024+aa,abs(local_position.y-0.31));
    float corner = smoothstep(0.465-aa,0.495+aa,abs(p.x));
    vec3 facade = wall*mix(0.72,1.05,smoothstep(0.0,1.0,height));
    facade = mix(facade,mix(wall,stone,0.42),cap);
    facade *= 1.0-joint*0.18;
    facade = mix(facade,wall*1.15,corner*0.28);
    ALBEDO = (top ? tread : facade) + grain*grain_fade*(top ? 0.006 : 0.009);
    SPECULAR = top ? 0.12 : 0.5;
    ROUGHNESS = top ? mix(0.92,0.8,rim) : 0.94;
    ALPHA = 1.0;
}
