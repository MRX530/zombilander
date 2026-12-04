shader_type spatial;
render_mode diffuse_burley;
uniform sampler2D concrete : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 wp;
varying vec3 wn;
void vertex(){wp=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;wn=normalize(MODEL_NORMAL_MATRIX*NORMAL);}
void fragment(){
 vec2 uv=abs(wn.y)>0.6?wp.xz:(abs(wn.x)>abs(wn.z)?wp.zy:wp.xy);
 vec3 cement=texture(concrete,uv/1.65).rgb;
 float value=dot(cement,vec3(0.299,0.587,0.114));
 float damp=smoothstep(0.30,0.65,1.0-texture(concrete,uv/4.3+vec2(0.18,0.31)).r);
 float streak=texture(concrete,vec2(uv.x/0.75,uv.y/2.8)).g;
 vec3 color=vec3(0.44,0.42,0.36)*mix(0.48,1.24,value);
 color=mix(color,vec3(0.28,0.30,0.25),damp*0.62)*mix(0.84,1.05,streak);
 ALBEDO=color;
 ROUGHNESS=0.97;
 SPECULAR=0.11;
}
