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
    vec3 stone = inner_world ? vec3(0.63,0.61,0.66) : vec3(0.79,0.77,0.69);
    vec3 wall = inner_world ? vec3(0.39,0.37,0.45) : vec3(0.43,0.51,0.49);
    vec3 trim = inner_world ? vec3(0.47,0.44,0.52) : vec3(0.53,0.59,0.55);
    float pores = grain * 0.012;
    ALBEDO = (top ? mix(stone,trim,inset*0.65) : mix(wall,stone,side_band*0.27)) + pores;
    ROUGHNESS = 0.9;
    ALPHA = 1.0; // Opaque stone skin on the original solid road; no geometry change.
}
