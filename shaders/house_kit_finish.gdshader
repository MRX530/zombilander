shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D photograph : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 paint : source_color;
uniform bool cement = false;
varying vec3 metric_pos;
varying vec3 local_normal;
float hash21(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise2(vec2 p){vec2 i=floor(p);vec2 f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);}
void vertex(){metric_pos=VERTEX;local_normal=NORMAL;}
void fragment(){
 vec3 p=metric_pos;
 float vertical=1.0-abs(local_normal.y);
 float u=abs(local_normal.x)>.5?p.z:p.x;
 vec2 metric=vertical>.5?vec2(u,p.y):p.xz;
 vec3 sample_color=texture(photograph,metric*.72).rgb;
 float grain=clamp(dot(sample_color,vec3(.299,.587,.114))-.35,-.3,.4);
 float weather=noise2(metric*1.9)*.65+noise2(metric*5.7)*.35;
 float damp=(1.0-smoothstep(.06,.82+(weather-.5)*.38,p.y))*vertical;
 float runoff=smoothstep(.54,.85,noise2(vec2(u*3.8,p.y*.55)))*smoothstep(1.55,2.5,p.y)*vertical;
 float roof_damp=smoothstep(.48,.83,noise2(p.xz*.85))*(1.0-vertical);
 vec3 color=paint.rgb*(.88+grain*.26+weather*.17);
 color=mix(color,color*vec3(.45,.54,.40),damp*.66+runoff*.22);
 if(cement)color=mix(color,color*vec3(.48,.54,.45),roof_damp*.47);
 float flake=noise2(metric*3.1)*.75+noise2(metric*15.0)*.25;
 float worn=smoothstep(.67,.81,flake)*vertical;
 color=mix(color,vec3(.27,.245,.205)*(.78+grain*.55),worn*.42);
 float streak=smoothstep(.56,.76,noise2(vec2(u*7.5,p.y*.65)))*vertical;
 color*=1.0-streak*.23;
 ALBEDO=color;NORMAL_MAP=texture(detail_normal,metric*.72).rgb;NORMAL_MAP_DEPTH=.28;ROUGHNESS=.93;SPECULAR=.17;
}
