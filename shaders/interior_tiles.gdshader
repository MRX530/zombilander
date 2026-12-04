shader_type spatial;
render_mode diffuse_burley;
uniform vec4 tint : source_color = vec4(0.74,0.74,0.67,1.0);
uniform sampler2D stone : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world_pos;
void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = world_pos.xz;
	vec2 cell = p / 0.38;
	vec2 local = fract(cell);
	vec2 edge = min(local,1.0-local)*0.38;
	float aa = max(fwidth(edge.x)+fwidth(edge.y),0.003);
	float grout = 1.0-smoothstep(0.004,0.009+aa,min(edge.x,edge.y));
	float tone = fract(sin(dot(floor(cell),vec2(17.1,13.9)))*43758.5);
	vec3 wear = texture(stone,p/1.8).rgb;
	vec3 ceramic = tint.rgb*mix(vec3(0.80),wear*1.22,0.30)*mix(0.91,1.08,tone);
	ALBEDO = mix(ceramic,ceramic*0.72,grout*0.72);
	ROUGHNESS = mix(0.70,0.94,grout);
	SPECULAR = 0.22;
}
