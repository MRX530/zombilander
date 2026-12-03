shader_type spatial;
render_mode diffuse_burley;
uniform vec4 paint : source_color = vec4(0.73,0.68,0.56,1.0);
uniform sampler2D plaster : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world_point;
varying vec3 world_normal;
void vertex() {
	world_point = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
	vec2 uv = abs(world_normal.x) > abs(world_normal.z) ? world_point.zy : world_point.xy;
	vec3 wear = texture(plaster,uv/1.7).rgb;
	float stain = dot(texture(plaster,uv/4.3).rgb,vec3(0.299,0.587,0.114));
	vec3 faded = mix(paint.rgb,paint.rgb*wear*1.3,0.40);
	ALBEDO = mix(faded,faded*vec3(0.72,0.70,0.59),smoothstep(0.19,0.50,1.0-stain)*0.22);
	ROUGHNESS = 0.96;
	SPECULAR = 0.12;
}
