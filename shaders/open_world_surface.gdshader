shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// UV spans a periodic 128m domain, rather than repeating the same
// macro ground stain in every 32m chunk. Geometry and UV2 roads are unchanged.
uniform sampler2D soil_detail : filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_detail : filter_linear_mipmap, repeat_enable;
uniform vec4 asphalt_tint : source_color = vec4(0.28,0.30,0.31,1.0);
uniform vec4 gravel_tint : source_color = vec4(0.47,0.43,0.34,1.0);
uniform vec4 dry_earth : source_color = vec4(0.53,0.46,0.31,1.0);
uniform vec4 paint_tint : source_color = vec4(0.84,0.81,0.68,1.0);
uniform float wetness : hint_range(0.0,1.0) = 0.0;
uniform bool authored_surfaces = false;
uniform bool surface_relief = true;
uniform sampler2D grass_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_roughness : filter_linear_mipmap, repeat_enable;
uniform sampler2D ground_roughness : filter_linear_mipmap, repeat_enable;
uniform sampler2D asphalt_roughness : filter_linear_mipmap, repeat_enable;

void fragment() {
	vec2 p = UV * 32.0;
	vec2 d = abs(UV2);
	float distance_to_road = min(d.x,d.y);
	float aa = max(fwidth(distance_to_road),0.025);
	vec3 soil = texture(soil_detail,p/4.0).rgb;
	vec3 asphalt = texture(asphalt_detail,p/16.0).rgb;
	vec3 macro = texture(soil_detail,p/128.0).rgb;
	// Gradual, asymmetric patches. Keep the regional vertex palette, with
	// exposed earth and smaller strokes rather than a binary checkerboard.
	float dry = smoothstep(0.48,0.75,macro.r + (soil.r-0.55)*0.38);
	vec3 grass = COLOR.rgb * vec3(0.90,1.08,0.91) * mix(0.72,1.20,soil.g);
	vec3 land = mix(grass,dry_earth.rgb*mix(0.70,1.07,soil.r),dry*0.83);
	land *= mix(0.87,1.08,soil.b);
	float worn_edge = (soil.r-0.55)*0.40;
	float paved = 1.0-smoothstep(2.96+worn_edge-aa,3.04+worn_edge+aa,distance_to_road);
	float shoulder = (1.0-smoothstep(3.02,4.43+(macro.g-0.5)*0.65,distance_to_road))*0.73;
	vec3 gravel = gravel_tint.rgb*mix(0.63,1.14,soil.r);
	float crack = (1.0-asphalt.b)*smoothstep(0.38,0.70,macro.r);
	vec3 tarmac = asphalt_tint.rgb*mix(0.72,1.05,soil.g)*mix(0.86,1.10,macro.r);
	tarmac *= 1.0-crack*0.60-asphalt.g*0.09;
	// Dark wheel tracks and broken edge, but no road relocation.
	float track = 1.0-smoothstep(0.13,0.48,abs(distance_to_road-1.60));
	tarmac *= 1.0-track*0.09;
	float vertical_only = smoothstep(3.0,4.5,d.y);
	float horizontal_only = smoothstep(3.0,4.5,d.x);
	float v_dash = 1.0-smoothstep(2.5,2.65,mod(p.y,8.0));
	float h_dash = 1.0-smoothstep(2.5,2.65,mod(p.x,8.0));
	float center_v = (1.0-smoothstep(0.055,0.13+aa,d.x))*v_dash*vertical_only;
	float center_h = (1.0-smoothstep(0.055,0.13+aa,d.y))*h_dash*horizontal_only;
	float border_v = (1.0-smoothstep(0.045,0.10+aa,abs(d.x-2.65)))*vertical_only;
	float border_h = (1.0-smoothstep(0.045,0.10+aa,abs(d.y-2.65)))*horizontal_only;
	// Photographic detail in fixed world-sized, seamless tiles. Retain macro
	// biomes and road masks; use softer grading to match the illustrated props.
	float exposed = clamp(max(dry*0.95,shoulder),0.0,1.0);
	float patch = smoothstep(0.73,0.85,macro.r)*smoothstep(0.55,0.75,soil.r);
	float broken_shoulder = smoothstep(2.20,2.95,distance_to_road)*paved;
	float pothole = smoothstep(0.72,0.90,patch)*smoothstep(0.42,0.70,asphalt.g)*0.85;
	float damage = max(pothole,broken_shoulder*smoothstep(0.63,0.82,soil.r)*0.58);
	float dry_roughness = mix(0.98,0.87,paved);
	if (authored_surfaces) {
		vec3 grass_photo = texture(grass_albedo,p/4.0).rgb;
		vec3 earth_photo = texture(ground_albedo,p/4.0).rgb;
		vec3 asphalt_photo = texture(asphalt_albedo,p/4.0).rgb;
		float grass_value = dot(grass_photo,vec3(0.299,0.587,0.114));
		float earth_value = dot(earth_photo,vec3(0.299,0.587,0.114));
		float road_value = dot(asphalt_photo,vec3(0.299,0.587,0.114));
		vec3 grass_grade = mix(grass_photo,vec3(grass_value)*vec3(0.93,1.06,0.76),0.26);
		vec3 earth_grade = mix(earth_photo,vec3(earth_value)*vec3(1.16,1.02,0.78),0.25);
		vec3 road_grade = mix(asphalt_photo,vec3(road_value)*vec3(0.94,0.99,1.03),0.62);
		land = mix(land,mix(grass_grade,earth_grade,exposed)*mix(0.88,1.12,macro.r),0.84);
		gravel = mix(gravel,earth_grade*0.92,0.86);
		tarmac = mix(tarmac,road_grade*mix(0.90,1.12,macro.r),0.82);
		tarmac *= 1.0-crack*0.46;
		tarmac = mix(tarmac,earth_grade*0.80,damage);
		if (surface_relief) {
			vec3 gn = texture(grass_normal,p/4.0).rgb;
			vec3 en = texture(ground_normal,p/4.0).rgb;
			vec3 an = texture(asphalt_normal,p/4.0).rgb;
			NORMAL_MAP = mix(mix(gn,en,exposed),mix(an,en,damage),paved);
			NORMAL_MAP_DEPTH = 0.36;
			float gr = texture(grass_roughness,p/4.0).r;
			float er = texture(ground_roughness,p/4.0).r;
			float ar = texture(asphalt_roughness,p/4.0).r;
			dry_roughness = mix(0.88,mix(mix(gr,er,exposed),mix(ar,er,damage),paved),0.65);
		}
	}
	float markings = max(max(center_v,center_h),max(border_v,border_h));
	float wear = smoothstep(0.25,0.62,asphalt.r)*mix(0.45,0.91,soil.r)*(1.0-crack)*(1.0-damage);
	tarmac = mix(tarmac,paint_tint.rgb,markings*wear);
	ALBEDO = mix(mix(land,gravel,shoulder),tarmac,paved)*mix(1.0,0.77,wetness);
	ROUGHNESS = mix(dry_roughness,mix(0.86,0.49,paved),wetness);
	SPECULAR = 0.22;
}
