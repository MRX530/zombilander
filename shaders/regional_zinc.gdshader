shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D weathering : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform vec4 tone : source_color=vec4(.52,.56,.55,1.);
uniform float decay : hint_range(0.,1.)=.6;
float noise2(vec2 p){
 vec2 i=floor(p);vec2 f=fract(p);f=f*f*(3.-2.*f);
 return mix(mix(fract(sin(dot(i,vec2(127.1,311.7)))*43758.5453),fract(sin(dot(i+vec2(1.,0.),vec2(127.1,311.7)))*43758.5453),f.x),mix(fract(sin(dot(i+vec2(0.,1.),vec2(127.1,311.7)))*43758.5453),fract(sin(dot(i+vec2(1.,1.),vec2(127.1,311.7)))*43758.5453),f.x),f.y);
}
void fragment(){
 vec3 photo=texture(weathering,UV*.83).rgb;
 float grain=dot(photo,vec3(.299,.587,.114));
 float patches=noise2(UV*1.3)*.63+noise2(UV*4.7)*.25+grain*.12;
 float rust=smoothstep(.52,.79,patches+decay*.20);
 vec3 zinc=tone.rgb*mix(.56,1.25,grain);
 vec3 corrosion=mix(vec3(.19,.10,.055),vec3(.49,.26,.12),noise2(UV*8.));
 ALBEDO=mix(zinc,corrosion,rust*.88);
 METALLIC=mix(.48,.02,rust);
 ROUGHNESS=mix(.63,.96,rust);
 SPECULAR=.22;
}
