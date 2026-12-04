shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D leaf_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D bark_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D palm_bark : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D palm_fronds : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 local_pos;
varying float surface_kind;
varying vec3 leaf_normal;
void vertex() {
	local_pos = VERTEX;
	surface_kind = UV2.x;
	leaf_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec3 base = COLOR.rgb;
	float opacity = 1.0;
	if (surface_kind > 0.5 && surface_kind < 1.5) {
		vec4 leaf = texture(leaf_atlas,UV);
		float shade = dot(leaf.rgb,vec3(0.299,0.587,0.114));
		float underside = smoothstep(0.38,0.90,local_pos.y);
		// Darker sheltered leaves and a brighter, irregular crown envelope.
		base = leaf.rgb*mix(0.78,1.13,clamp(base.g*1.45,0.0,1.0))*mix(0.77,1.06,underside);
		base = mix(base,vec3(dot(base,vec3(0.299,0.587,0.114))),0.06);
		NORMAL = normalize((VIEW_MATRIX*vec4(leaf_normal,0.0)).xyz);
		opacity = leaf.a;
	} else if(surface_kind>4.5) {
		float rib=1.0-smoothstep(0.008,0.025,abs(UV.x-0.5));
		float veins=pow(max(0.0,sin((UV.y+abs(UV.x-0.5)*0.32)*160.0)),8.0);
		float surface=texture(bark_atlas,UV*vec2(0.33,0.72)).g;
		base=base*mix(0.76,1.18,surface)*(1.0+veins*0.18)+rib*vec3(0.052,0.067,0.022);
		base=mix(base,vec3(0.29,0.23,0.105),smoothstep(0.90,1.0,UV.y)*0.35);
		NORMAL=normalize((VIEW_MATRIX*vec4(leaf_normal,0.0)).xyz);
	} else if(surface_kind>3.5) {
		vec4 frond = texture(palm_fronds,UV);
		base = frond.rgb*0.94;
		opacity = frond.a;
		NORMAL = normalize((VIEW_MATRIX*vec4(leaf_normal,0.0)).xyz);
	} else if(surface_kind<0.5 || surface_kind>2.5) {
		vec2 bark_uv = vec2(atan(local_pos.z,local_pos.x)/6.283185,local_pos.y*3.5);
		vec3 bark = surface_kind>2.5 ? texture(palm_bark,vec2(bark_uv.x,bark_uv.y*1.15)).rgb : texture(bark_atlas,bark_uv).rgb;
		float value = dot(bark,vec3(0.299,0.587,0.114));
		float grain = sin(local_pos.y*55.0+sin(bark_uv.x*27.0)*0.85);
		base = bark*mix(0.70,0.95,grain*0.5+0.5);
	} else {
		base *= 0.82;
		NORMAL = normalize((VIEW_MATRIX*vec4(normalize(mix(leaf_normal,vec3(0,1,0),0.55)),0.0)).xyz);
	}
	ALBEDO = base;
	// A small diffuse floor on thin leaves, not on trunks.
	EMISSION = (surface_kind>0.5 && surface_kind<2.5 || surface_kind>3.5) ? base*0.025 : vec3(0.0);
	ALPHA = opacity;
	ALPHA_SCISSOR_THRESHOLD = 0.25;
	ROUGHNESS = 0.94;
	SPECULAR = 0.12;
}
