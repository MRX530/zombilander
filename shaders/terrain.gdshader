shader_type spatial;
render_mode diffuse_burley;

uniform vec4 dark_tint : source_color = vec4(0.18, 0.21, 0.14, 1.0);
uniform vec4 light_tint : source_color = vec4(0.39, 0.41, 0.25, 1.0);
uniform float detail_scale = 1.0;
varying vec3 world_pos;

float hash2(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f*f*(3.0-2.0*f);
	return mix(mix(hash2(i),hash2(i+vec2(1.0,0.0)),u.x),
		mix(hash2(i+vec2(0.0,1.0)),hash2(i+vec2(1.0,1.0)),u.x),u.y);
}
void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
}
void fragment() {
	vec2 p = world_pos.xz*detail_scale;
	float broad = noise2(p*0.19);
	float fine = noise2(p*2.3);
	float grit = hash2(floor(p*26.0));
	float stain = noise2(p*0.65+vec2(17.0,9.0));
	float mix_value = clamp(broad*0.48+fine*0.25+grit*0.12+stain*0.15,0.0,1.0);
	ALBEDO = mix(dark_tint.rgb,light_tint.rgb,mix_value)*mix(0.80,1.0,smoothstep(0.1,0.8,stain));
	ROUGHNESS = mix(0.78,0.99,stain);
}
