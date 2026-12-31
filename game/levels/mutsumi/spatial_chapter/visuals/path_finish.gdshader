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
    // Surface echoes the four ashlar panels of L04. Inner uses its smaller,
    // staggered courses. Fade the joints before they become subpixel noise.
    vec2 cells = (p + 0.5) * (inner_world ? vec2(3.0, 2.0) : vec2(2.0));
    if (inner_world) { cells.x += 0.5 * mod(floor(cells.y), 2.0); }
    vec2 seam = abs(fract(cells + 0.5) - 0.5);
    float joint = 1.0 - smoothstep(0.0, 0.013 + aa * 2.0, min(seam.x, seam.y));
    float detail = 1.0 - smoothstep(0.025, 0.058, aa);
    float rim = smoothstep(0.476-aa,0.497+aa,edge);
    float grain = sin(p.x*14.0+sin(p.y*11.0))*sin(p.y*17.0);
    // Separate measured lighting budgets. Leave room for the grazing lip.
    vec3 stone = OUTPUT_IS_SRGB
        ? (inner_world ? vec3(0.43,0.46,0.56) : vec3(0.755,0.746,0.718))
        : (inner_world ? vec3(0.13,0.14,0.20) : vec3(0.53,0.453,0.406));
    float variation = mod(dot(floor(cells),vec2(1.0,3.0)),4.0) - 1.5;
    vec3 tread = stone * (1.0 + detail * (grain * 0.009 + variation * (inner_world ? 0.055 : 0.009)));
    tread *= 1.0 - joint * detail * (inner_world ? 0.18 : 0.086);
    tread *= 1.0 - 0.17 * rim;
    // Narrow polished arris above a recessed shadow line, no second frame.
    tread *= 1.0 + 0.065 * (1.0 - smoothstep(0.0,0.012+aa,abs(edge-0.467)));
    float height = clamp(local_position.y+0.5,0.0,1.0);
    float cap = smoothstep(0.865-aa,0.89+aa,height);
    float reveal = 1.0-smoothstep(0.0,0.022+aa,abs(height-0.86));
    float corner = smoothstep(0.469-aa,0.495+aa,abs(p.x));
    vec3 wall = OUTPUT_IS_SRGB
        ? (inner_world ? vec3(0.405,0.45,0.565) : vec3(0.70,0.72,0.70))
        : (inner_world ? vec3(0.118,0.132,0.195) : vec3(0.41,0.37,0.345));
    vec3 facade = wall * mix(0.72,1.0,smoothstep(0.0,1.0,height));
    facade = mix(facade,mix(wall,stone,0.55),cap);
    facade *= 1.0 - reveal*0.23 - corner*0.105 + grain*detail*0.012;
    // Quiet dressed-stone courses continue the tread divisions down the wall.
    // Fade below pixel scale; no glyphs, emissive marks or silhouette changes.
    vec2 courses = vec2((p.x+0.5)*(inner_world ? 3.0 : 2.0), height*2.0);
    if (inner_world) { courses.x += 0.5*mod(floor(courses.y),2.0); }
    float seam_x = abs(fract(courses.x+0.5)-0.5);
    float vertical_joint = 1.0-smoothstep(0.0,0.014+aa*2.0,seam_x);
    float bed_joint = 1.0-smoothstep(0.0,0.012+aa,abs(height-0.5));
    float body = smoothstep(0.12,0.18,height)*(1.0-smoothstep(0.80,0.85,height));
    float block_tone = mod(dot(floor(courses),vec2(1.0,3.0)),3.0)-1.0;
    facade *= 1.0 + detail*body*(block_tone*0.014-max(vertical_joint,bed_joint)*0.11);
    // A restrained foot and a light shoulder read as stonework, not another frame.
    facade *= mix(0.91,1.0,smoothstep(0.03,0.14,height));
    facade *= 1.0+detail*0.035*(1.0-smoothstep(0.0,0.015+aa,abs(height-0.16)));
    ALBEDO = top ? tread : facade;
    SPECULAR = 0.12;
    ROUGHNESS = top ? mix(0.92,0.8,rim) : 0.94;
    ALPHA = 1.0;
}
