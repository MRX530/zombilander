shader_type spatial;
render_mode diffuse_burley;
uniform vec4 paint : source_color = vec4(0.57,0.60,0.52,1.0);
uniform sampler2D plaster : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brick : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 at;
varying vec3 norm;
varying float wall_height;
void vertex(){
 at=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
 norm=normalize(MODEL_NORMAL_MATRIX*NORMAL);
 wall_height=(VERTEX.y+0.5)*length(MODEL_MATRIX[1].xyz);
}
void fragment(){
 vec2 uv=abs(norm.x)>abs(norm.z)?at.zy:at.xy;
 vec3 stucco=texture(plaster,uv/1.6).rgb;
 vec3 macro=texture(plaster,uv/4.7+vec2(0.2,0.7)).rgb;
 float grain=dot(stucco,vec3(0.299,0.587,0.114));
 float stain=dot(macro,vec3(0.299,0.587,0.114));
 float streak=texture(plaster,vec2(uv.x/0.8,uv.y/4.5)).r;
 float damp=(1.0-smoothstep(0.15,1.05,wall_height))*smoothstep(0.21,0.62,1.0-stain);
 float peel=smoothstep(0.28,0.53,1.0-grain)*smoothstep(0.31,0.56,1.0-stain);
 float exposed=peel*(1.0-smoothstep(0.25,1.2,wall_height));
 vec3 base=paint.rgb*mix(0.70,1.23,grain);
 base=mix(base,stucco*vec3(0.72,0.67,0.59),peel*0.7);
 vec3 masonry=texture(brick,uv/1.5).rgb*vec3(0.79,0.74,0.69);
 base=mix(base,masonry,exposed*0.88);
 base*=mix(vec3(1.0),vec3(0.45,0.52,0.39),damp);
 base*=1.0-smoothstep(0.20,0.60,1.0-streak)*0.26;
 ALBEDO=base;
 ROUGHNESS=0.96;
 SPECULAR=0.10;
}
