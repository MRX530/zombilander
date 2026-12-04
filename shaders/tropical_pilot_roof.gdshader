shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D weathering : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
void fragment(){
 vec3 photo=texture(weathering,UV/1.65).rgb;
 float value=dot(photo,vec3(0.299,0.587,0.114));
 float seam=texture(weathering,vec2(UV.x/2.8,UV.y/0.85)).r;
 float rust=smoothstep(0.46,0.74,texture(weathering,UV/0.94+vec2(0.25,0.43)).r);
 float sheet=0.93+0.12*fract(sin(floor(UV.y/1.12)*47.1)*43758.5);
 vec3 zinc=vec3(0.46,0.49,0.45)*mix(0.70,1.30,value)*sheet;
 vec3 ox=vec3(0.34,0.19,0.12)*mix(0.7,1.20,value);
 ALBEDO=mix(zinc,ox,rust*0.65)*mix(0.86,1.05,seam);
 METALLIC=0.17;
 ROUGHNESS=mix(0.68,0.94,rust);
 SPECULAR=0.20;
}
