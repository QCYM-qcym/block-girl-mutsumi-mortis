shader_type spatial;
render_mode blend_mix, depth_draw_never;
uniform vec4 stone_color : source_color = vec4(0.54,0.58,0.66,1.0);
varying vec3 local_pos;
void vertex(){local_pos=VERTEX;}
void fragment(){
 float grain=sin(local_pos.x*147.0+sin(local_pos.z*83.0))*sin(local_pos.y*101.0+local_pos.z*137.0);
 ALBEDO=stone_color.rgb+vec3(grain*0.012);
 ROUGHNESS=0.94;
 ALPHA=1.0;
}
