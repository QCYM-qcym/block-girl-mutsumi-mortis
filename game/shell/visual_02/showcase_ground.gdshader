shader_type spatial;
render_mode diffuse_burley, specular_disabled;
uniform vec4 ground_color : source_color;
uniform vec4 haze_color : source_color;
uniform vec2 contact_center;
varying vec3 world_position;
void vertex() {
 world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
 vec2 local = world_position.xz - contact_center;
 // Broad, static contact: does not depend on shadow-map resolution.
 float contact = exp(-dot(local / vec2(1.65, 1.15), local / vec2(1.65, 1.15)) * 1.6);
 // Quiet masonry seams confined behind the hero; keep UI foreground calm.
 vec2 tile = abs(fract(world_position.xz / 3.0 + 0.5) - 0.5);
 float seam = smoothstep(0.485, 0.499, max(tile.x, tile.y));
 float distant = smoothstep(0.5, 5.0, -world_position.z);
 float haze = smoothstep(5.0, 24.0, -world_position.z);
 vec3 stone = ground_color.rgb * (1.0 - contact * 0.16 - seam * distant * 0.035);
 ALBEDO = mix(stone, haze_color.rgb, haze * 0.65);
 ROUGHNESS = 1.0;
}
