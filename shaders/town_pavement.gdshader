shader_type spatial;
render_mode diffuse_burley;
uniform vec4 tint : source_color = vec4(0.62,0.59,0.53,1.0);
uniform sampler2D concrete : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool tropical_pilot = false;
uniform sampler2D wear_map : filter_linear_mipmap, repeat_enable;
uniform bool private_court = false;
uniform sampler2D soil_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 court_min;
uniform vec2 court_max;
uniform vec4 contact_table=vec4(0.0);
uniform vec4 contact_chair=vec4(0.0);
uniform vec4 contact_bin=vec4(0.0);
uniform vec4 contact_bucket=vec4(0.0);
uniform vec4 contact_sheet=vec4(0.0);
uniform vec4 contact_wash=vec4(0.0);
float occlusion_stamp(vec2 p,vec4 stamp){
 vec2 r=max(stamp.zw,vec2(.001));
 return (1.0-smoothstep(.20,1.10,length((p-stamp.xy)/r)))*step(.01,stamp.z);
}
float grain(vec2 p) {
	vec2 i=floor(p), f=fract(p);
	f=f*f*(3.0-2.0*f);
	float a=fract(sin(dot(i,vec2(127.1,311.7)))*43758.5453);
	float b=fract(sin(dot(i+vec2(1,0),vec2(127.1,311.7)))*43758.5453);
	float c=fract(sin(dot(i+vec2(0,1),vec2(127.1,311.7)))*43758.5453);
	float d=fract(sin(dot(i+vec2(1,1),vec2(127.1,311.7)))*43758.5453);
	return mix(mix(a,b,f.x),mix(c,d,f.x),f.y);
}
void fragment() {
	vec2 p = UV;
	vec3 stone = texture(concrete,p/1.8).rgb;
	vec3 worn = texture(wear_map,p/6.0).rgb;
	vec2 block = p/(tropical_pilot ? vec2(1.44,1.75) : vec2(0.72,0.72));
	block.x += (tropical_pilot ? 0.0 : 0.5)*mod(floor(block.y),2.0);
	vec2 tile = fract(block);
	vec2 edge = min(tile,1.0-tile)*vec2(0.72,0.72);
	float aa = max(fwidth(edge.x)+fwidth(edge.y),0.005);
	float joint = 1.0-smoothstep(0.006,0.015+aa,min(edge.x,edge.y));
	float dirt = smoothstep(0.40,0.79,worn.r);
	float cracks = (1.0-worn.b)*smoothstep(0.45,0.69,worn.r);
	float tile_tone = fract(sin(dot(floor(block),vec2(13.17,7.31)))*43758.5);
	vec3 base = tint.rgb*mix(vec3(0.75),stone*1.40,0.38);
	base *= mix(0.92,1.06,tile_tone)*(1.0-0.19*dirt-0.17*cracks);
	// Broken slab corners and dirt in irregular fractures. No displaced collider.
	float chip = (1.0-smoothstep(0.0,0.16,length(tile-vec2(0.0,1.0))))*step(0.65,tile_tone);
	float split = abs(tile.x-0.35-tile.y*0.25-0.06*sin(tile.y*15.0));
	float fracture = (1.0-smoothstep(0.009,0.024+aa,split))*step(0.62,tile_tone);
	float growth = texture(wear_map,p/3.0+vec2(0.17,0.43)).g;
	if (tropical_pilot) { fracture *= 0.16; chip *= 0.18; }
	float moss = max(joint*0.85,fracture*0.70)*smoothstep(0.36,0.66,growth);
	float damp = smoothstep(0.46,0.76,worn.g*0.45+growth*0.55);
	base *= mix(vec3(1.0),vec3(0.66,0.76,0.55),damp*0.60);
	base = mix(base,vec3(0.18,0.23,0.12),moss*(tropical_pilot ? 0.22 : 0.88));
	ALBEDO = mix(base,base*0.60,max(joint*(tropical_pilot ? 0.18 : 0.33),max(chip*0.52,fracture*0.40)));
	if (private_court) {
		// Original patio surface, not another overlapping decal. Worn cement
		// transitions to dirt at the actual outer edges, joints retain moss.
		vec2 local=p-court_min;
		vec2 span=court_max-court_min;
		float edge_dist=min(min(local.x,span.x-local.x),min(local.y,span.y-local.y));
		float coarse=grain(local*2.1);
		float fine=grain(local*15.0);
		float margin=1.0-smoothstep(.04,.46,edge_dist+(coarse-.5)*.36);
		// Cast-in-place slab, few restrained expansion joints, no ceramic grid.
		vec2 grid=local/vec2(1.60,2.78);
		vec2 cell=fract(grid);
		float j=min(min(cell.x,1.0-cell.x),min(cell.y,1.0-cell.y));
		float seam=1.0-smoothstep(.002,.007+fwidth(j)*.45,j);
		float damp=smoothstep(.40,.78,grain(local*.84)+coarse*.13);
		// Wash-water and dirt are concentrated around the actual laundry
		// fixture and perimeter, rather than evenly spotted over the court.
		vec3 photo=texture(concrete,local*vec2(.36,.22)+vec2(.13,.31)).rgb;
		vec3 cement=mix(tint.rgb*.70,photo*.84,.45);
		cement*=.92+.11*grain(local*.63);
		float wash=1.0-smoothstep(.20,.91,length((local-vec2(1.37,2.03))*vec2(.85,1.0))+(coarse-.5)*.27);
		float track=(1.0-smoothstep(.10,.32,abs(local.x-1.65+(coarse-.5)*.25)))*(1.0-smoothstep(2.1,3.65,local.y))*smoothstep(1.25,1.85,local.y);
		float contact=max(margin*(.38+.24*coarse),max(wash*.49,track*.32));
		cement=mix(cement,vec3(.055,.058,.034),contact+damp*.13);
		cement=mix(cement,vec3(.075,.092,.041),margin*smoothstep(.40,.70,fine)*.37);
		// The original soil and crumbled aggregate blend into the eroded edge.
		float exposed=1.0-smoothstep(.035,.44,edge_dist+(coarse-.5)*.48);
		vec3 earth=texture(soil_texture,p*.52).rgb*vec3(.77,.80,.61);
		cement=mix(cement,earth,exposed*.86);
		cement=mix(cement,vec3(.075,.071,.055),seam*.22);
		float worn_crack=abs(local.x-1.05-local.y*.15-.085*sin(local.y*7.0));
		float fracture=(1.0-smoothstep(.005,.016+fwidth(worn_crack)*.45,worn_crack))*smoothstep(1.1,1.4,local.y)*(1.0-smoothstep(3.3,3.65,local.y));
		cement=mix(cement,vec3(.065,.064,.050),fracture*.34);
		float contact_ao=max(max(occlusion_stamp(p,contact_table),occlusion_stamp(p,contact_chair)),max(max(occlusion_stamp(p,contact_bin),occlusion_stamp(p,contact_bucket)),max(occlusion_stamp(p,contact_sheet),occlusion_stamp(p,contact_wash))));
		ALBEDO=cement*(1.0-.36*contact_ao);
		AO=1.0-.30*contact_ao;
	}
	ROUGHNESS = 0.96;
	SPECULAR = 0.12;
}
