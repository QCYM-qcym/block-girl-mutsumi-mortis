shader_type spatial;
render_mode blend_mix, depth_draw_never;
uniform bool inner_world = false;
varying vec3 local_position;
varying vec3 local_normal;
void vertex() { local_position = VERTEX; local_normal = NORMAL; }
void fragment() {
    bool top = local_normal.y > 0.5;
    vec2 p = top ? local_position.xz : (abs(local_normal.x)>0.5 ? local_position.zy : local_position.xy);
    float edge = max(abs(p.x), abs(p.y));
    float inset = smoothstep(0.435,0.445,edge)*(1.0-smoothstep(0.46,0.47,edge));
    float grain = sin(p.x*91.0 + sin(p.y*47.0))*sin(p.y*83.0);
    float side_band = (1.0-smoothstep(0.012,0.025,abs(p.y-0.31)));
    ALBEDO = inner_world ? vec3(0.25,0.28,0.39) : vec3(0.27,0.42,0.40);
    ROUGHNESS = 0.9;
    ALPHA = top ? (0.018+0.012*grain+0.10*inset) : (0.025+0.01*grain+0.07*side_band);
}
