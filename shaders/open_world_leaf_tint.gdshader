shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D leaf_atlas : source_color, filter_linear_mipmap;
uniform vec4 leaf_tone : source_color = vec4(0.31,0.43,0.22,1.0);
void fragment() {
	vec4 tex = texture(leaf_atlas,UV);
	float shade = dot(tex.rgb,vec3(0.299,0.587,0.114));
	// Preserve leaf texture gradients and reduce the flat poster-like silhouette.
	vec3 chroma = tex.rgb/max(0.08,shade);
	ALBEDO = leaf_tone.rgb * mix(0.42,1.50,shade) * mix(vec3(1.0),chroma,0.18);
	NORMAL = normalize(mix(NORMAL,normalize((VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz),0.30));
	EMISSION = ALBEDO*0.018;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = 0.2;
	ROUGHNESS = 0.97;
	SPECULAR = 0.07;
}
