shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Small, coherent wind displacement: roots remain fixed.
void vertex() {
	float weight = clamp(VERTEX.y/0.34,0.0,1.0);
	vec2 at = MODEL_MATRIX[3].xz;
	float wind = sin(TIME*1.45+dot(at,vec2(0.42,0.29)));
	VERTEX.x += weight*weight*0.035*wind;
	VERTEX.z += weight*weight*0.021*sin(TIME*1.15+at.y*0.38);
}
void fragment() {
	// Grass blades receive top light even on their rear side. Prevent the
	// black, knife-like silhouettes from thin double-sided geometry.
	NORMAL = normalize(mix(NORMAL,normalize((VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz),0.94));
	ALBEDO = COLOR.rgb * 1.12;
	ROUGHNESS = 0.95;
	SPECULAR = 0.10;
}
