shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform float wind_clock = 0.0;
uniform float wind_strength = 0.45;
uniform bool canopy = false;
void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float phase = dot(origin.xz, vec2(0.39,0.23));
	float weight = canopy ? 0.045 : pow(clamp(VERTEX.y/0.55,0.0,1.0),1.7)*0.23;
	float sway = sin(wind_clock*1.65+phase)+0.38*sin(wind_clock*3.2+phase*1.7);
	VERTEX.x += weight*wind_strength*sway;
	VERTEX.z += weight*wind_strength*sin(wind_clock*1.2+phase+0.8)*0.65;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.97;
}
