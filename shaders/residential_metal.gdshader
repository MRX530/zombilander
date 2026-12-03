shader_type spatial;
render_mode diffuse_burley;
uniform vec4 paint : source_color = vec4(0.65,0.68,0.64,1.0);
uniform sampler2D weathering : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
void fragment() {
	vec3 photo = texture(weathering, UV / 2.2).rgb;
	float worn = dot(photo,vec3(0.299,0.587,0.114));
	float patch = smoothstep(0.08,0.32,texture(weathering,UV / 4.6).r);
	vec3 zinc = paint.rgb * mix(0.66,1.10,worn);
	float corrosion = smoothstep(0.30,0.66,texture(weathering,UV/1.8).r);
	vec3 oxidized = vec3(0.32,0.16,0.085)*mix(0.65,1.30,worn);
	ALBEDO = mix(mix(zinc,zinc*vec3(0.78,0.59,0.47),patch*0.24),oxidized,corrosion*0.46);
	METALLIC = 0.18;
	ROUGHNESS = mix(0.92,0.69,worn);
	SPECULAR = 0.28;
}
