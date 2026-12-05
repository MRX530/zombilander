shader_type spatial;
render_mode diffuse_burley;
uniform vec4 paint : source_color;
uniform sampler2D weathering : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 metric;
float h(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float n(vec2 p){vec2 i=floor(p);vec2 f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
void vertex(){metric=VERTEX;}
void fragment(){
 vec2 p=metric.xz;
 float photo=dot(texture(weathering,p*.48).rgb,vec3(.299,.587,.114));
 float sheet=h(vec2(floor(p.x/.62),floor(p.y/2.1)));
 float oxide=smoothstep(.48,.78,n(p*.83)*.65+n(p*3.7)*.35);
 float streak=smoothstep(.55,.83,n(vec2(p.x*8.,p.y*.55)));
 vec3 zinc=paint.rgb*(.77+photo*.28+sheet*.14);
 ALBEDO=mix(zinc,vec3(.29,.145,.077)*( .75+photo*.45),oxide*.72+streak*.13);
 METALLIC=.12;ROUGHNESS=.89;SPECULAR=.19;
}
