shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D photograph : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 paint : source_color = vec4(0.48,0.52,0.48,1.0);
uniform float mode = 0.0;
varying vec3 pos;
varying vec3 normal_local;
float hash21(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float noise2(vec2 p) {
 vec2 i=floor(p),f=fract(p); f=f*f*(3.0-2.0*f);
 return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);
}
void vertex() { pos=VERTEX; normal_local=NORMAL; }
void fragment() {
 vec3 photo=texture(photograph,UV*1.4).rgb;
 float lum=dot(photo,vec3(0.299,0.587,0.114));
 float micro=clamp((lum-0.32)*0.30,-0.06,0.09);
 vec3 base=paint.rgb*(1.0+micro);
 float edge=min(3.0-abs(pos.x),4.0-abs(pos.z));
 float broad=noise2(pos.xz*0.58+vec2(2.2,4.1));
 float fine=noise2(pos.xz*5.3);
 if (mode>1.5) {
  // Roof ages from the perimeter and tank, not a repeated high-contrast tile.
  float wet=(1.0-smoothstep(0.01,0.48,edge+(fine-0.5)*0.19))*0.55;
  float tank=(1.0-smoothstep(0.65,1.6,length(pos.xz-vec2(-1.78,-2.62))))*0.34;
  float pooling=smoothstep(0.56,0.91,broad)*0.21;
  float dirt=clamp(max(wet,max(tank,pooling)),0.0,0.62);
  base=mix(base,vec3(0.075,0.085,0.063)*(1.0+micro),dirt);
  base*=mix(0.93,1.06,fine);
 } else {
  // Capillary moisture at the foot, streaks from sills and roof edge.
  float along=abs(normal_local.x)>0.5?pos.z:pos.x;
  float streak=noise2(vec2(along*7.5,pos.y*0.7));
  float rough_edge=noise2(vec2(along*2.5, pos.y*2.9));
  float ground=(1.0-smoothstep(0.20,0.72+rough_edge*0.22,pos.y))*0.48;
  float under_sill=(1.0-smoothstep(0.0,0.70,abs(abs(along)-1.65)))*smoothstep(0.53,0.85,streak)*(1.0-smoothstep(0.65,1.2,pos.y))*0.44;
  float rain=smoothstep(0.69,0.92,streak)*smoothstep(1.8,2.60,pos.y)*0.22;
  base=mix(base,vec3(0.105,0.117,0.083)*(1.0+micro),max(ground,max(under_sill,rain)));
  if(mode>0.5) base=mix(base,vec3(0.18,0.18,0.15),0.24);
 }
 ALBEDO=base;
 NORMAL_MAP=texture(detail_normal,UV*1.4).rgb;
 NORMAL_MAP_DEPTH=0.075;
 ROUGHNESS=0.93;
 SPECULAR=0.16;
}
