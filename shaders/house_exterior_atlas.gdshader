shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D exterior_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D exterior_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D exterior_ao : filter_linear_mipmap, repeat_disable;
uniform vec4 material_tint : source_color = vec4(1.0);
uniform float neutralize=0.0;
void fragment() {
 float occ=texture(exterior_ao,UV2).r;
 vec3 tex=texture(exterior_albedo,UV2).rgb;
 float lum=dot(tex,vec3(.299,.587,.114));
 ALBEDO=mix(tex,vec3(lum)*vec3(1.12,1.08,.96),neutralize)*material_tint.rgb*mix(0.87,1.0,occ);
 AO=occ;
 AO_LIGHT_AFFECT=0.12;
 // Atlas tangent frame, independent of the source tiling UVs.
 vec3 m=texture(exterior_normal,UV2).rgb*2.0-1.0;
 vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
 vec2 tx=dFdx(UV2),ty=dFdy(UV2);
 vec3 t=dx*ty.y-dy*tx.y;
 vec3 b=dy*tx.x-dx*ty.x;
 float sign_uv=sign(tx.x*ty.y-tx.y*ty.x);
 if(length(t)>0.00001 && length(b)>0.00001) {
  t=normalize(t)*sign_uv;b=normalize(b)*sign_uv;
  NORMAL=normalize(NORMAL+m.x*t*0.38+m.y*b*0.38);
 }
 ROUGHNESS=0.93;
 SPECULAR=0.16;
}
