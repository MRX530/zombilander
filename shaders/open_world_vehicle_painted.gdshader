shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D base_atlas : source_color, filter_linear_mipmap;
uniform sampler2D wear_map : filter_linear_mipmap, repeat_enable;
uniform vec4 paint_tone : source_color = vec4(0.8,0.79,0.75,1.0);
uniform float wear_phase = 0.0;
uniform float abandonment : hint_range(0.0,1.0) = 0.0;
uniform bool wheel_surface = false;
varying vec3 local_pos;
void vertex() {
	local_pos = VERTEX;
}
void fragment() {
	vec3 paint = texture(base_atlas,UV).rgb;
	vec3 grain = texture(wear_map,local_pos.xz*0.52+local_pos.yy*0.31+vec2(wear_phase,wear_phase*0.37)).rgb;
	float lower_panel = 1.0-smoothstep(0.15,1.0,local_pos.y);
	float abrasion = smoothstep(0.70,0.88,grain.r)*smoothstep(0.64,0.84,grain.g);
	float grime = smoothstep(0.54,0.82,grain.r)*mix(0.18,0.85,lower_panel);
	float luma = dot(paint,vec3(0.299,0.587,0.114));
	vec3 base = mix(vec3(luma),paint,0.82)*paint_tone.rgb;
	base *= mix(0.91,1.04,grain.g);
	// Do not obscure dark windows, tires or other dark atlas areas with rust.
	base = mix(base,vec3(0.24,0.16,0.095),abrasion*0.24*smoothstep(0.06,0.32,luma));
	base *= mix(1.0,0.85,grime);
	float corrosion = smoothstep(0.36,0.73,texture(wear_map,local_pos.xz*0.27+local_pos.yy*0.42+vec2(wear_phase)).r);
	float exposed = smoothstep(0.12,0.40,luma);
	base = mix(base,vec3(0.27,0.13,0.065)*mix(0.75,1.3,grain.g),corrosion*exposed*abandonment*0.83);
	// A subtle drawn-looking rim, not a separate geometry pass.
	float edge = pow(1.0-abs(dot(normalize(NORMAL),normalize(VIEW))),3.0);
	// Separate glass-like dark blue atlas regions from worn painted metal.
	float glass = smoothstep(0.015,0.12,paint.b-paint.r)*(1.0-smoothstep(0.20,0.48,luma));
	if (wheel_surface) { glass = 0.0; }
	float paint_mask = smoothstep(0.14,0.42,luma)*(1.0-glass);
	float dust = grime*abandonment;
	base = mix(base,vec3(0.33,0.29,0.21),dust*0.18);
	base = mix(base,vec3(0.10,0.15,0.17)*mix(0.85,1.18,grain.g),glass*0.48);
	ALBEDO = base * mix(1.0,0.88,edge);
	ROUGHNESS = mix(mix(0.92,0.64,paint_mask),0.30,glass);
	METALLIC = paint_mask*0.20*(1.0-abandonment*0.5);
	SPECULAR = mix(0.20,0.42,glass);
}
