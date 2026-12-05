shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D base_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec4 base_tint : source_color = vec4(1.0);
uniform float normal_strength = 1.0;
uniform float role = 0.0;
uniform float floor_y = -0.15;
varying vec3 local_point;
float rnd(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise2(vec2 p) {
 vec2 i=floor(p), f=fract(p); f=f*f*(3.0-2.0*f);
 return mix(mix(rnd(i),rnd(i+vec2(1,0)),f.x),mix(rnd(i+vec2(0,1)),rnd(i+vec2(1,1)),f.x),f.y);
}
void vertex(){ local_point=VERTEX; }
void fragment(){
 vec3 col=texture(base_tex,UV).rgb*base_tint.rgb;
 float height=max(0.0,local_point.y-floor_y);
 vec2 p=local_point.xz;
 float broad=noise2(p*0.62+vec2(4.0,9.0));
 float fine=noise2(p*4.7+vec2(3.0,7.0));
 float face=local_point.x+local_point.z*0.73;
 float streak=noise2(vec2(face*3.8,height*0.22));
 float vertical=noise2(vec2(face*0.8,height*1.5));
 float damp=(1.0-smoothstep(0.15,0.95,height))*smoothstep(0.22,0.78,streak);
 float runoff=smoothstep(0.55,0.91,streak)*smoothstep(0.15,0.85,vertical);
 float moss=smoothstep(0.55,0.88,broad*0.75+fine*0.25);
 if(role>0.5){
  col*=mix(0.60,1.04,broad);
  col=mix(col,col*vec3(0.64,0.72,0.48),moss*0.65);
 }else{
  col*=mix(0.78,1.0,vertical);
  col=mix(col,col*vec3(0.48,0.55,0.36),damp*0.72);
  col*=1.0-runoff*0.22;
 }
 ALBEDO=col;
 ROUGHNESS=0.94;
 METALLIC=0.0;
 NORMAL_MAP=texture(normal_tex,UV).rgb;
 NORMAL_MAP_DEPTH=normal_strength;
}
