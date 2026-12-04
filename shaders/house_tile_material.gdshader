shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec4 tint : source_color=vec4(.6,.4,.28,1.0);
uniform sampler2D photo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float style=0.0;
uniform sampler2D facade_unique : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D facade_relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D clay_scan : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D clay_arm : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D clay_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 contact_planter = vec4(0.0);
uniform vec4 contact_wash = vec4(0.0);
uniform vec4 contact_boundary = vec4(0.0);
uniform vec4 contact_chair = vec4(0.0);
varying vec3 p;
varying vec3 n;
float h(vec2 x){return fract(sin(dot(x,vec2(127.1,311.7)))*43758.5453);}
float noise2(vec2 x){vec2 i=floor(x),f=fract(x);f=f*f*(3.0-2.0*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
float contact_mask(vec2 sample_pos,vec4 c){
 if(c.z<=0.001 || c.w<=0.001) return 0.0;
 vec2 delta=abs(sample_pos-c.xy)/c.zw;
 return 1.0-smoothstep(.70,1.45,length(delta));
}
void vertex(){p=VERTEX;n=NORMAL;}
void fragment(){
 vec3 tex=texture(photo,UV*.73).rgb;
 float lum=dot(tex,vec3(.299,.587,.114));
 float low=noise2(p.xz*.95);
 vec3 base=tint.rgb*(.86+.22*lum);
 if(style<.5){
  // Keep the palette of fired clay. The actual overlapping profiles
  // create tile joints, not a baked brick pattern across every tile.
  vec3 scanned=texture(clay_scan,UV2).rgb;
  base=scanned*vec3(.93,.74,.60)*COLOR.rgb*(.91+.10*low);
  vec3 arm=texture(clay_arm,UV2).rgb;
  AO=mix(1.0,arm.r,.24);
  NORMAL_MAP=texture(clay_normal,UV2).rgb;
  NORMAL_MAP_DEPTH=.13;
  float lip=1.0-smoothstep(.012,.10,UV.y);
  base*=1.0-.21*lip;
  float edge=1.0-smoothstep(.06,.68,min(3.22-abs(p.x),4.22-abs(p.z)));
  float patina=smoothstep(.46,.80,noise2(p.xz*.78)+.22*edge)*.24;
  float moss=smoothstep(.58,.80,noise2(p.xz*2.5)+edge*.18)*smoothstep(.36,.63,low);
  base=mix(base,vec3(.09,.105,.055),moss*.18);
  base=mix(base,vec3(.075,.055,.036),patina);
  float eaves=1.0-smoothstep(.025,.50,min(3.22-abs(p.x),4.22-abs(p.z)));
  float weather_run=noise2(vec2(p.x*1.6,p.z*.46)+vec2(8.7,1.4));
  float patch_a=1.0-smoothstep(.38,1.35,length((p.xz-vec2(2.36,-2.73))*vec2(1.0,.66)));
  float patch_b=1.0-smoothstep(.24,.92,length((p.xz-vec2(-2.44,2.92))*vec2(1.0,.82)));
  float deposit=smoothstep(.39,.78,noise2(p.xz*3.3)+.23*weather_run)*max(patch_a,patch_b*.68);
  base=mix(base,vec3(.086,.095,.051),deposit*.39);
  base*=1.0-eaves*.14*smoothstep(.34,.79,weather_run);
 }else if(style<1.5){
  // Each physical facade has its own unique texture region. The atlas was
  // constructed from the existing scanned materials and measured openings.
  float side=abs(n.x)>.5?(n.x>0.0?2.0:3.0):(n.z>0.0?0.0:1.0);
  float width=side<1.5?6.0:8.0;
  float u=(side<1.5?p.x:p.z)/width+.5;
  float v=1.0-p.y/2.628;
  vec2 within=vec2(clamp(u,0.0,1.0),clamp(v,0.0,1.0));
  vec2 local_uv=(vec2(4.5)+within*vec2(1015.0,503.0))/vec2(1024.0,512.0);
  vec2 atlas_uv=(vec2(mod(side,2.0),floor(side*.5))+local_uv)*.5;
  base=texture(facade_unique,atlas_uv).rgb;
  NORMAL_MAP=texture(facade_relief,atlas_uv).rgb;
  NORMAL_MAP_DEPTH=.42;
 }else if(style<2.5){
  float margin=min(min(p.x-3.23,6.08-p.x),min(p.z+3.66,3.56-p.z));
  float edge=1.0-smoothstep(.03,.43,margin+(low-.5)*.32);
  base=mix(base,vec3(.095,.095,.054),edge*.47);
  float joint=abs(p.z-.10+.04*sin(p.x*9.0));
  float coarse=noise2(p.xz*2.0);
  float wet=smoothstep(.40,.83,coarse)*(.45+.55*noise2(p.xz*.75));
  base=mix(base,vec3(.12,.118,.085),wet*.24);
  float aggregate=smoothstep(.63,.84,noise2(p.xz*48.0));
  base*=.94+.12*aggregate;
  base=mix(base,vec3(.105,.102,.075),(1.0-smoothstep(.006,.025+fwidth(joint),joint))*.24);
  base*=.90+.17*low;
  // Material-local dirt and AO at measured fixture footprints. This does
  // not change the sun, shadows, environment, or any other lot.
  float contact=max(max(contact_mask(p.xz,contact_planter),contact_mask(p.xz,contact_wash)),max(contact_mask(p.xz,contact_boundary),contact_mask(p.xz,contact_chair)));
  base*=1.0-contact*.23;
  AO=1.0-contact*.35;
  float drain_stain=(1.0-smoothstep(.14,.60,length((p.xz-vec2(3.40,-3.58))*vec2(.74,1.1))))*smoothstep(.34,.65,coarse);
  base=mix(base,vec3(.092,.09,.067),drain_stain*.32);
 }else{
  // Aged cement fixtures: granular exposed aggregate and cap weathering.
  float grime=smoothstep(.48,.82,noise2(p.xz*3.5+vec2(p.y*2.3)));
  base*= (.85+.37*lum)*COLOR.rgb;
  base=mix(base,vec3(.12,.115,.075),grime*.24);
 }
 ALBEDO=base;ROUGHNESS=.95;SPECULAR=.13;
}
