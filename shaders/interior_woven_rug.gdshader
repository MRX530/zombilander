shader_type spatial;
render_mode diffuse_burley;
void fragment() {
	vec2 p = UV;
	float edge = min(min(p.x,1.0-p.x),min(p.y,1.0-p.y));
	float border = smoothstep(0.025,0.035,edge)*(1.0-smoothstep(0.095,0.105,edge));
	float stripe = smoothstep(0.40,0.46,abs(fract(p.y*7.0)-0.5));
	float weave = sin(p.x*900.0)*sin(p.y*650.0);
	float fade = 0.90+0.10*sin(p.x*37.0+cos(p.y*22.0));
	vec3 cloth = mix(vec3(0.27,0.21,0.16),vec3(0.32,0.35,0.29),stripe*0.60);
	ALBEDO = mix(cloth,vec3(0.49,0.39,0.25),border*0.83)*fade*(1.0+weave*0.045);
	ROUGHNESS = 1.0;
	SPECULAR = 0.08;
}
