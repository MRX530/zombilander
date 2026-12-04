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
uniform bool tropical_pilot = false;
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
	float pilot_x = mod(p.x+32.0,128.0)-32.0;
	float pilot = tropical_pilot ? smoothstep(0.0,2.0,min(pilot_x+32.0,32.0-pilot_x))*smoothstep(0.0,2.0,min(p.y,32.0-p.y)) : 0.0;
	float distance_to_road = min(d.x,d.y);
	float aa = max(fwidth(distance_to_road),0.025);
	vec3 soil = texture(soil_detail,p/4.0).rgb;
	vec3 asphalt = texture(asphalt_detail,p/16.0).rgb;
	vec3 macro = texture(soil_detail,p/128.0).rgb;
	// Gradual, asymmetric patches. Keep the regional vertex palette, with
	// exposed earth and smaller strokes rather than a binary checkerboard.
	vec3 meso = texture(soil_detail,p/16.0+vec2(0.37,0.19)).rgb;
	vec3 drift = texture(soil_detail,p/32.0+vec2(0.11,0.63)).rgb;
	float cover = meso.r*0.53+drift.g*0.32+macro.r*0.15;
	// Broad soil gaps with ragged borders, not a uniform beige wash.
	float dry = smoothstep(0.18,0.89,1.0-COLOR.a+(soil.r-0.5)*0.13+(cover-0.5)*0.10);
	vec3 grass = COLOR.rgb * vec3(0.86,1.12,0.90) * mix(0.92,1.22,soil.g);
	vec3 land = mix(grass,dry_earth.rgb*mix(0.70,1.07,soil.r),dry*0.83);
	land *= mix(0.87,1.08,soil.b);
	float worn_edge = (soil.r-0.5)*0.48+(meso.g-0.5)*0.48;
	float paved = 1.0-smoothstep(2.96+worn_edge-aa,3.04+worn_edge+aa,distance_to_road);
	float shoulder = (1.0-smoothstep(3.02,4.43+(macro.g-0.5)*0.65+(drift.r-0.5)*0.85,distance_to_road))*0.73;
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
	float exposed = clamp(max(dry*0.95,shoulder*0.75),0.0,1.0);
	float patch = smoothstep(0.73,0.85,macro.r)*smoothstep(0.55,0.75,soil.r);
	float broken_shoulder = smoothstep(2.05,2.92,distance_to_road+(meso.r-0.5)*0.65)*paved;
	float pothole = smoothstep(0.72,0.90,patch)*smoothstep(0.42,0.70,asphalt.g)*0.85;
	float damage = max(pothole,broken_shoulder*smoothstep(0.51,0.76,soil.r*0.65+meso.g*0.35)*0.84);
	float dry_roughness = mix(0.98,0.87,paved);
	if (authored_surfaces) {
		// Two world-periodic scales and a rotated secondary sample prevent the
		// grass from reading as one repeating tile.
		vec3 grass_fine = texture(grass_albedo,p/1.0).rgb;
		vec3 grass_wide = texture(grass_albedo,vec2(-p.y,p.x)/4.0+vec2(0.37,0.61)).rgb;
		vec3 grass_photo = mix(grass_fine,grass_wide,0.25+0.22*smoothstep(0.35,0.65,meso.g));
		vec3 earth_photo = texture(ground_albedo,p/4.0).rgb;
		vec3 asphalt_photo = texture(asphalt_albedo,p/4.0).rgb;
		float grass_value = dot(grass_photo,vec3(0.299,0.587,0.114));
		float earth_value = dot(earth_photo,vec3(0.299,0.587,0.114));
		float road_value = dot(asphalt_photo,vec3(0.299,0.587,0.114));
		vec3 grass_grade = mix(grass_photo,vec3(grass_value)*vec3(0.98,1.00,0.78),0.38);
		vec3 earth_grade = mix(earth_photo,vec3(earth_value)*vec3(1.16,1.02,0.78),0.25);
		vec3 road_grade = mix(asphalt_photo,vec3(road_value)*vec3(0.94,0.99,1.03),0.62);
		// Irregular damp vegetation patches and exposed dry soil at a larger scale.
		float growth = smoothstep(0.15,0.85,COLOR.a);
		vec3 green_grade = grass_grade*mix(vec3(1.01,0.96,0.83),vec3(0.80,0.92,0.73),growth);
		green_grade *= mix(0.88,1.09,smoothstep(0.26,0.70,macro.g*0.4+meso.b*0.6));
		land = mix(land,mix(green_grade,earth_grade*0.76,exposed*0.78)*mix(0.94,1.10,drift.g),0.995);
		gravel = mix(gravel,earth_grade*0.92,0.86);
		tarmac = mix(tarmac,road_grade*mix(0.90,1.12,macro.r),0.82);
		tarmac *= 1.0-crack*0.46;
		tarmac = mix(tarmac,earth_grade*0.80,damage);
		if (surface_relief) {
			vec3 gn = texture(grass_normal,p/1.0).rgb;
			vec3 en = texture(ground_normal,p/4.0).rgb;
			vec3 an = texture(asphalt_normal,p/4.0).rgb;
			NORMAL_MAP = mix(mix(gn,en,exposed),mix(an,en,damage),paved);
			NORMAL_MAP_DEPTH = mix(0.65,0.36,paved);
			float gr = texture(grass_roughness,p/1.0).r;
			float er = texture(ground_roughness,p/4.0).r;
			float ar = texture(asphalt_roughness,p/4.0).r;
			dry_roughness = mix(0.88,mix(mix(gr,er,exposed),mix(ar,er,damage),paved),0.65);
		}
	}
	// A stable 8m repair grid. The road UV period is 128m; all frequencies
	// divide it, avoiding seams when terrain chunks or floating origin change.
	vec2 tile8 = floor(p/8.0);
	vec2 q = mod(p,8.0)-4.0;
	float seed = fract(sin(dot(tile8,vec2(19.13,53.77)))*43758.5);
	vec2 patch_pos = vec2((seed-0.5)*3.6, (fract(seed*7.31)-0.5)*3.6);
	vec2 repair_edge = abs(q-patch_pos)-vec2(1.10,0.56);
	float repair_dist = length(max(repair_edge,vec2(0.0)))+min(max(repair_edge.x,repair_edge.y),0.0)+(soil.r-0.5)*0.24;
	float repair = (1.0-smoothstep(-0.05,0.08,repair_dist))*step(0.42,seed)*paved;
	repair *= mix(1.0,0.24,pilot);
	float repair_rim = (1.0-smoothstep(0.022,0.075+aa,abs(repair_dist)))*step(0.42,seed)*paved;
	repair_rim *= 1.0-pilot*0.94;
	// Angular cracks cross the lane, branching into smaller fractures.
	float along = d.x<d.y ? p.y : p.x;
	float across = d.x<d.y ? UV2.x : UV2.y;
	float segment = floor(along/8.0);
	float variation = fract(sin(segment*37.73+(d.x<d.y ? 19.3 : 61.7))*43758.5);
	float anchor = 4.0+(variation-0.5)*2.5;
	float slope = (fract(variation*9.13)-0.5)*0.55;
	float jagged = abs(fract(across*1.75+variation)-0.5)*0.10 + abs(fract(across*4.2+variation*7.1)-0.5)*0.035;
	float wave = mix(across*slope+0.16*sin(across*3.1+variation*6.28)+0.07*sin(across*7.4),across*slope+jagged,pilot);
	float fissure_dist = abs(mod(along,8.0)+wave-anchor);
	float start_across = (fract(variation*5.17)-0.5)*3.2;
	float span = 0.85+fract(variation*11.23)*1.65;
	float extent = 1.0-smoothstep(span-0.2,span,abs(across-start_across));
	float active = step(0.20,variation)*extent;
	float fissure = (1.0-smoothstep(mix(0.010,0.003,pilot),mix(0.033,0.013,pilot)+aa*0.30,fissure_dist))*active*paved;
	float branch_dist = abs(mod(along,8.0)+across*0.45+wave*0.6-anchor-0.38);
	float branch = (1.0-smoothstep(mix(0.008,0.003,pilot),mix(0.021,0.010,pilot)+aa*0.25,branch_dist))*active*smoothstep(0.3,1.1,abs(across-start_across))*paved;
	float fractures = max(fissure,branch*0.76)*(1.0-repair*0.9);
	tarmac = mix(tarmac,tarmac*0.70,repair*0.75);
	tarmac *= 1.0-mix(0.37,0.25,pilot)*fractures-0.17*repair_rim;
	float markings = max(max(center_v,center_h),max(border_v,border_h));
	float wear = smoothstep(0.25,0.62,asphalt.r)*mix(0.45,0.91,soil.r)*(1.0-crack)*(1.0-damage)*(1.0-repair*0.94)*(1.0-fractures);
	tarmac = mix(tarmac,paint_tint.rgb,markings*wear*(1.0-damage*0.70));
	// Roots and moss follow cracks and ragged edges, not the entire lane.
	float moss = max(fractures*0.70,broken_shoulder*damage)*smoothstep(0.40,0.67,meso.g*0.65+soil.g*0.35);
	tarmac = mix(tarmac,vec3(0.18,0.23,0.11)*mix(0.75,1.24,soil.g),moss*0.82);
	// Damp ruts and irregular soil/grass incursions rather than a uniform wet coat.
	float pooled = smoothstep(0.48,0.72,meso.g*0.60+soil.r*0.40)*paved*wetness;
	float verge = shoulder*smoothstep(3.35,4.65,distance_to_road)*smoothstep(0.30,0.64,COLOR.a*0.70+soil.g*0.30);
	vec3 ground = mix(mix(land,gravel,shoulder),land,verge*0.84);
	// A compacted mineral shoulder, with no green halo at the paved edge.
	float gutter = (1.0-smoothstep(4.28,4.49,distance_to_road))*smoothstep(2.86,3.10,distance_to_road);
	if (tropical_pilot && authored_surfaces) {
		vec3 aggregate = texture(ground_albedo,p/2.0).rgb;
		float aggregate_value=dot(aggregate,vec3(0.299,0.587,0.114));
		ground=mix(ground,vec3(aggregate_value)*vec3(0.79,0.76,0.69)*mix(0.79,1.05,soil.r),gutter*pilot*0.94);
	}
	ALBEDO = mix(ground,tarmac,paved)*mix(1.0,0.77,wetness)*(1.0-pooled*0.16);
	ROUGHNESS = mix(mix(dry_roughness,mix(0.86,0.49,paved),wetness),0.29,pooled*0.62);
	SPECULAR = 0.22;
}
