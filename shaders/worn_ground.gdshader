shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D earth : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
void fragment() {
	vec3 soil = texture(earth,UV2).rgb;
	float edge = length(UV)+(soil.g-0.5)*0.30+0.07*sin(UV.x*11.0+UV.y*7.0);
	ALBEDO = soil*vec3(0.86,0.82,0.72);
	ALPHA = (1.0-smoothstep(0.20,0.98,edge))*0.86;
	ROUGHNESS = 0.98;
	SPECULAR = 0.09;
}
