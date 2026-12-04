shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D blades : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying float root_weight;
varying vec2 atlas_uv;
varying float fade_rank;
varying float fade_distance;
void vertex() {
	root_weight = 1.0-UV.y;
	vec2 at = MODEL_MATRIX[3].xz;
	float species = floor(INSTANCE_CUSTOM.x*3.0);
	float variant = mod(UV2.x+floor(INSTANCE_CUSTOM.y*4.0),4.0);
	atlas_uv = (vec2(variant,species)*256.0+vec2(8.0)+UV*240.0)/1024.0;
	float wind = sin(TIME*1.15+dot(at,vec2(0.32,0.27)));
	VERTEX.x += root_weight*root_weight*0.026*wind;
	VERTEX.z += root_weight*root_weight*0.014*sin(TIME*1.07+at.y*0.28);
	fade_rank = UV2.y;
	fade_distance = length((MODEL_MATRIX*vec4(VERTEX,1.0)).xz-CAMERA_POSITION_WORLD.xz);
}
void fragment() {
	vec4 leaf = texture(blades,atlas_uv);
	NORMAL = normalize((VIEW_MATRIX*vec4(0.0,1.0,0.0,0.0)).xyz);
	ALBEDO = leaf.rgb*COLOR.rgb*mix(0.93,1.20,root_weight);
	ROUGHNESS = 0.96;
	SPECULAR = 0.07;
	AO = mix(0.86,1.0,smoothstep(0.0,0.55,root_weight));
	// The outer cards fade before the off-screen chunk LOD boundary.
	float fade = 1.0-smoothstep(35.0,62.0,fade_distance);
	ALPHA = leaf.a*smoothstep(fade_rank-0.10,fade_rank+0.10,fade);
	ALPHA_SCISSOR_THRESHOLD = 0.20;
}
