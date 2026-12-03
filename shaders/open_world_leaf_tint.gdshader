shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D leaf_atlas : source_color, filter_linear_mipmap;
uniform vec4 leaf_tone : source_color = vec4(0.31,0.43,0.22,1.0);
void fragment() {
	vec4 tex = texture(leaf_atlas,UV);
	float shade = max(max(tex.r,tex.g),tex.b);
	ALBEDO = leaf_tone.rgb * mix(0.64,1.36,shade);
	EMISSION = ALBEDO*0.035;
	ALPHA = tex.a;
	ALPHA_SCISSOR_THRESHOLD = 0.2;
	ROUGHNESS = 0.97;
	SPECULAR = 0.07;
}
