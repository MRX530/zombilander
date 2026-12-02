shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform float sway_strength = 0.10;
void vertex() {
	float phase = dot(MODEL_MATRIX[3].xz, vec2(0.37,0.21));
	float weight = clamp(VERTEX.y/0.55,0.0,1.0);
	VERTEX.x += weight*weight*sway_strength*sin(TIME*1.7+phase);
	VERTEX.z += weight*weight*sway_strength*0.6*sin(TIME*1.2+phase+1.7);
}
void fragment() {
	ALBEDO = COLOR.rgb * 0.88;
	ROUGHNESS = 0.98;
	SPECULAR = 0.08;
}
