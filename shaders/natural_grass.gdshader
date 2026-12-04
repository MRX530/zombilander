shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D blades : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying float root_weight;
void vertex() {
	root_weight = 1.0-UV.y;
	vec2 at = MODEL_MATRIX[3].xz;
	float wind = sin(TIME*1.35+dot(at,vec2(0.32,0.27)));
	VERTEX.x += root_weight*root_weight*0.035*wind;
	VERTEX.z += root_weight*root_weight*0.018*sin(TIME*1.07+at.y*0.28);
}
void fragment() {
	vec4 leaf = texture(blades,UV);
	NORMAL = normalize((VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz);
	ALBEDO = leaf.rgb*COLOR.rgb*mix(0.94,1.18,root_weight);
	ROUGHNESS = 0.94;
	SPECULAR = 0.09;
	AO = mix(0.87,1.0,smoothstep(0.0,0.55,root_weight));
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = 0.22;
}
