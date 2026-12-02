shader_type spatial;
render_mode diffuse_burley;

// Two small tiled textures shared by every chunk; no world-space float drift.
// Chunk width is 32 m, an integer multiple of both tile periods.
uniform sampler2D soil_detail : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_detail : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 asphalt_tint : source_color = vec4(0.30,0.31,0.30,1.0);
uniform vec4 gravel_tint : source_color = vec4(0.50,0.46,0.38,1.0);
uniform float wetness : hint_range(0.0,1.0) = 0.0;
uniform vec4 paint_tint : source_color = vec4(0.80,0.77,0.62,1.0);

void fragment() {
	vec2 p = UV * 32.0;
	vec2 d = abs(UV2);
	float distance_to_road = min(d.x,d.y);
	float edge = max(fwidth(distance_to_road),0.035);
	float paved = 1.0-smoothstep(3.0-edge,3.0+edge,distance_to_road);
	float shoulder = 1.0-smoothstep(3.0,4.5,distance_to_road);
	vec3 soil = texture(soil_detail,p/4.0).rgb;
	vec3 asphalt = texture(asphalt_detail,p/4.0).rgb;
	float patch = texture(soil_detail,p/16.0).r;
	// Macro variation, dry soil at exposed slopes and broken roadside edges.
	vec3 land = COLOR.rgb * soil * mix(0.80,1.18,patch);
	vec3 gravel = gravel_tint.rgb * soil * mix(0.85,1.15,patch);
	vec3 tarmac = asphalt_tint.rgb * asphalt * mix(0.78,1.12,patch);
	// No extra texture reads: vary shoulder erosion with the existing soil sample.
	shoulder *= mix(0.78,1.0,smoothstep(0.30,0.75,soil.r));
	// Suppress longitudinal lane paint within intersections.
	float vertical_only = smoothstep(3.0,4.5,d.y);
	float horizontal_only = smoothstep(3.0,4.5,d.x);
	float v_dash = 1.0-smoothstep(2.5,2.65,mod(p.y,8.0));
	float h_dash = 1.0-smoothstep(2.5,2.65,mod(p.x,8.0));
	float center_v = (1.0-smoothstep(0.055,0.13+edge,d.x))*v_dash*vertical_only;
	float center_h = (1.0-smoothstep(0.055,0.13+edge,d.y))*h_dash*horizontal_only;
	float border_v = (1.0-smoothstep(0.045,0.10+edge,abs(d.x-2.65)))*vertical_only;
	float border_h = (1.0-smoothstep(0.045,0.10+edge,abs(d.y-2.65)))*horizontal_only;
	float markings = max(max(center_v,center_h),max(border_v,border_h));
	float wear = smoothstep(0.28,0.78,asphalt.r)*mix(0.60,1.0,patch);
	tarmac = mix(tarmac,paint_tint.rgb,markings*mix(0.30,0.85,wear));
	ALBEDO = mix(mix(land,gravel,shoulder),tarmac,paved) * mix(1.0,0.76,wetness);
	ROUGHNESS = mix(mix(0.96,0.83,paved),mix(0.86,0.45,paved),wetness);
}
