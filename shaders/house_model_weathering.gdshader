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
float fbm(vec2 p) { return noise2(p)*0.58+noise2(p*2.13+7.2)*0.27+noise2(p*4.61+19.8)*0.15; }
void fragment() {
 vec3 photo=texture(photograph,UV*1.12).rgb;
 float lum=dot(photo,vec3(0.299,0.587,0.114));
 float micro=clamp((lum-0.32)*0.46,-0.10,0.14);
 vec3 base=paint.rgb*(1.0+micro);
 float edge=min(3.0-abs(pos.x),4.0-abs(pos.z));
 float fine=noise2(pos.xz*5.3);
 float along=abs(normal_local.x)>0.5?pos.z:pos.x;
 float wall_noise=fbm(vec2(along*2.6,pos.y*2.9));
 float streak=fbm(vec2(along*4.2,pos.y*0.72));
 float normal_depth=0.32;
 if(mode>6.5) {
  // Weathered garden boundary, localized damp and patchy moss.
  float patina=fbm(pos.xz*3.0+vec2(pos.y*1.1,pos.y*3.1));
  float damp=1.0-smoothstep(-0.8,-0.06,pos.y+(patina-.5)*.22);
  float streak=fbm(vec2(along*3.8,pos.y*.8));
  float dark=clamp(damp*.70+smoothstep(.38,.77,streak)*.20+smoothstep(.62,.87,patina)*.16,0.0,.78);
  base=mix(base,vec3(.075,.085,.041),dark);
  base*=.86+patina*.24;
 } else if(mode>5.5) {
  float algae=fbm(vec2(pos.x*5.3+pos.z*4.1,pos.y*0.8));
  float ring=fbm(pos.xz*3.1+pos.y*1.1);
  base=mix(base,vec3(.11,.13,.075),smoothstep(.45,.84,algae)*.26+ring*.06);
   normal_depth=.045;
 } else if(mode>4.5) {
  // Oxide on thin iron grilles and clamps, not bright galvanized sheet.
  float oxide=fbm(vec2(along*19.0,pos.y*10.0));
  base=mix(base,vec3(.24,.115,.054),smoothstep(.32,.68,oxide)*.84);
  normal_depth=.13;
 } else if(mode>3.5) {
  float vertical=clamp(pos.y+0.5,0.0,1.0);
  float splatter=fbm(UV*vec2(17.0,11.0));
  base=mix(base,vec3(0.095,0.083,0.052),0.33+(1.0-vertical)*0.29+splatter*0.17);
  base*=mix(0.81,1.09,noise2(UV*28.0));
 } else if(mode>2.5) {
  float band=fbm(vec2(pos.z*3.1,pos.x*1.1));
  float granular=fbm(pos.xz*22.0);
  float corrosion=smoothstep(0.31,0.66,band*.66+granular*.34);
  float rim=1.0-smoothstep(.02,.30,abs(abs(pos.x)-4.35));
  base=mix(base,vec3(.24,.125,.066)*(0.77+granular*.47),clamp(corrosion*.94+rim*.15,0.0,.97));
  base*=mix(.83,1.10,granular);
 } else if(mode>1.5) {
  // Cast concrete roof with a broad photographic aggregate texture, local
  // mineral deposits and continuous runoff from the damaged parapet.
  vec2 roof_uv=pos.xz*vec2(.155,.128)+vec2(.44,.62);
  vec3 aggregate=texture(photograph,roof_uv).rgb;
  float macro=dot(aggregate,vec3(.299,.587,.114));
  float wave=fbm(pos.xz*1.42);
  float boundary=min(2.95-abs(pos.x),3.95-abs(pos.z));
  float border=1.0-smoothstep(.055,.65,boundary+(wave-.5)*.54);
  float tank_dist=length((pos.xz-vec2(-1.78,-2.62))*vec2(.83,1.0));
  float tank=1.0-smoothstep(.48,1.45,tank_dist+(wave-.5)*.38);
  vec2 low=pos.xz-vec2(1.75,-2.72);
  float pond=1.0-smoothstep(.28,1.48,length(low*vec2(.64,.80))+(wave-.5)*.80);
  float drain_track=(1.0-smoothstep(.065,.39,abs(pos.x-1.88+(wave-.5)*.44)))*(1.0-smoothstep(-1.5,.1,pos.z));
  float damp=max(border*.65,max(tank*.75,max(pond*.66,drain_track*.56)));
  float mineral=(smoothstep(.46,.61,wave)*.7+smoothstep(.50,.75,fbm(pos.xz*.55))*.3)*(1.0-damp);
  // Pale cement and dark weathered aggregate vary over metres rather than
  // making uniform high-frequency camouflage. No new geometry or decals.
  vec3 dry=mix(paint.rgb,aggregate*.96,.22);
  dry=mix(dry,vec3(.27,.245,.18),mineral*.20);
  float wet_texture=smoothstep(.055,.32,macro);
  vec3 wet=mix(vec3(.048,.057,.029),vec3(.16,.153,.10),wet_texture*.80);
  base=mix(dry,wet,damp);
  base*=.91+.17*noise2(pos.xz*.75+vec2(4.1,1.5));
  if(pos.y<2.55) base=mix(paint.rgb,vec3(.15,.13,.095),smoothstep(.4,.76,fbm(pos.xz*1.6))*.42);
  normal_depth=.19;
 } else {
  float ground=(1.0-smoothstep(.18,.90+(wall_noise-.5)*.44,pos.y))*.69;
  float sill=(1.0-smoothstep(.1,.66,abs(abs(along)-1.55)))*smoothstep(.38,.76,streak)*(1.0-smoothstep(.60,1.35,pos.y))*.46;
  float rain=smoothstep(.37,.70,streak)*smoothstep(1.50,2.65,pos.y)*.50*(1.0-abs(normal_local.y));
  float flake=fbm(vec2(along*7.5,pos.y*8.8));
  float broken=smoothstep(.59,.67,flake+ground*.14+rain*.08)*(1.0-abs(normal_local.y));
  float rim=smoothstep(.55,.60,flake+ground*.14+rain*.08)-smoothstep(.61,.67,flake+ground*.14+rain*.08);
  base=mix(base,vec3(.29,.25,.19)*(1.0+micro),broken*.57);
  base=mix(base,vec3(.40,.37,.28),rim*.21*(1.0-abs(normal_local.y)));
  base=mix(base,vec3(.094,.112,.068)*(1.0+micro),max(ground,max(sill,rain)));
  if(mode>.5) base=mix(base,vec3(.13,.115,.083),.19+ground*.49);
 }
 ALBEDO=base;
 NORMAL_MAP=texture(detail_normal,UV*1.4).rgb;
 NORMAL_MAP_DEPTH=normal_depth;
 ROUGHNESS=0.93;
 SPECULAR=0.16;
}
