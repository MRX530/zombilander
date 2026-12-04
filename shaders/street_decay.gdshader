shader_type spatial;
render_mode cull_disabled, diffuse_burley;
void fragment() {
	float r = length(UV);
	float grit = fract(sin(dot(floor(UV*75.0),vec2(13.17,71.91)))*43758.5);
	float rim = smoothstep(0.55,0.76,r)*(1.0-smoothstep(0.78,0.98,r));
	float fade = 1.0-smoothstep(0.77,1.0,r);
	vec3 dark = COLOR.r<0.25 ? vec3(0.105,0.107,0.094) : vec3(0.19,0.19,0.17);
	if (COLOR.r>0.75) { dark = vec3(0.24,0.25,0.13); }
	ALBEDO = dark*mix(0.78,1.24,grit)+rim*vec3(0.075,0.065,0.047);
	ROUGHNESS = 0.96;
	SPECULAR = 0.12;
	ALPHA = fade*mix(0.76,0.98,grit);
}
